/*
 * device.sound host calls shared by Android and iOS.
 *
 * The platform feature file includes this header and defines the audio_os_*
 * functions declared below. The OS audio threads hand captured samples to
 * audio_captured() and take playback samples from audio_pull(); both rings
 * are guarded by one mutex. Salam drains the capture ring on the UI thread
 * when it gets the AUDIO_EV_SAMPLES device event, which is posted at most once
 * until the ring has been read.
 */
#ifndef SALAM_AUDIO_CORE_H
#define SALAM_AUDIO_CORE_H

#include <pthread.h>
#include <stdint.h>
#include <stdlib.h>
#include <string.h>

#include "salam_host_common.h"

enum {
    AUDIO_IDLE = 0,
    AUDIO_WAITING = 1,
    AUDIO_READY = 2,
    AUDIO_DENIED = 3,
    AUDIO_FAILED = 4
};

enum {
    AUDIO_EV_SAMPLES = 120,
    AUDIO_EV_STATE = 121,
    AUDIO_EV_ROUTE = 122,
    AUDIO_EV_INTERRUPT = 123
};

typedef struct {
    int16_t *data;
    int cap;
    int head;
    int count;
} audio_ring;

static int audio_os_capture_start(int rate, int channels, int voice);
static void audio_os_capture_stop(void);
static int audio_os_play_start(int rate, int channels, int voice);
static void audio_os_play_stop(void);
static int audio_os_route(int route);
static int audio_os_current_route(void);

static pthread_mutex_t audio_lock = PTHREAD_MUTEX_INITIALIZER;
static audio_ring audio_in;
static audio_ring audio_out;
static int audio_in_posted;
static int audio_in_state;
static int audio_out_state;
static int audio_out_primed;
static int audio_route_serial;
static int audio_interrupted;
static int audio_interrupt_serial;
static int audio_dropped;
static int audio_underruns;

static int audio_ring_reset(audio_ring *r, int cap)
{
    if (cap != r->cap) {
        int16_t *p = (int16_t *)realloc(r->data, (size_t)cap * sizeof(int16_t));
        if (p == NULL) {
            return 0;
        }
        r->data = p;
        r->cap = cap;
    }
    r->head = 0;
    r->count = 0;
    return 1;
}

static void audio_ring_drop(audio_ring *r, int n)
{
    if (n > r->count) {
        n = r->count;
    }
    if (n <= 0) {
        return;
    }
    r->head = (r->head + n) % r->cap;
    r->count -= n;
}

static int audio_ring_put(audio_ring *r, const int16_t *in, int n)
{
    int room = r->cap - r->count;
    if (n > room) {
        n = room;
    }
    if (n <= 0) {
        return 0;
    }
    int tail = (r->head + r->count) % r->cap;
    int first = r->cap - tail;
    if (first > n) {
        first = n;
    }
    memcpy(r->data + tail, in, (size_t)first * sizeof(int16_t));
    memcpy(r->data, in + first, (size_t)(n - first) * sizeof(int16_t));
    r->count += n;
    return n;
}

static int audio_ring_take(audio_ring *r, int16_t *out, int n)
{
    if (n > r->count) {
        n = r->count;
    }
    if (n <= 0) {
        return 0;
    }
    int first = r->cap - r->head;
    if (first > n) {
        first = n;
    }
    memcpy(out, r->data + r->head, (size_t)first * sizeof(int16_t));
    memcpy(out + first, r->data, (size_t)(n - first) * sizeof(int16_t));
    r->head = (r->head + n) % r->cap;
    r->count -= n;
    return n;
}

static void audio_post(int kind)
{
    salam_host_post(SALAM_EV_DEVICE, kind, 0, 0, 0, 0, NULL);
}

/* Called on the OS capture thread. When the ring is full the oldest samples go. */
static void audio_captured(const int16_t *in, int n)
{
    int post = 0;
    pthread_mutex_lock(&audio_lock);
    if (audio_in_state == AUDIO_READY && audio_in.cap > 0 && n > 0) {
        if (n > audio_in.cap) {
            audio_dropped += n - audio_in.cap;
            in += n - audio_in.cap;
            n = audio_in.cap;
        }
        int room = audio_in.cap - audio_in.count;
        if (n > room) {
            audio_ring_drop(&audio_in, n - room);
            audio_dropped += n - room;
        }
        audio_ring_put(&audio_in, in, n);
        if (!audio_in_posted) {
            audio_in_posted = 1;
            post = 1;
        }
    }
    pthread_mutex_unlock(&audio_lock);
    if (post) {
        audio_post(AUDIO_EV_SAMPLES);
    }
}

/* Called on the OS playback thread: fills all n samples, silence where the ring ran dry. */
static int audio_pull(int16_t *out, int n)
{
    int got = 0;
    pthread_mutex_lock(&audio_lock);
    if (audio_out.cap > 0) {
        got = audio_ring_take(&audio_out, out, n);
    }
    if (got > 0) {
        audio_out_primed = 1;
    }
    if (got < n && audio_out_primed) {
        audio_out_primed = 0;
        audio_underruns++;
    }
    pthread_mutex_unlock(&audio_lock);
    if (got < n) {
        memset(out + got, 0, (size_t)(n - got) * sizeof(int16_t));
    }
    return got;
}

static void audio_set_state(int playback, int state)
{
    pthread_mutex_lock(&audio_lock);
    if (playback) {
        audio_out_state = state;
    } else {
        audio_in_state = state;
    }
    pthread_mutex_unlock(&audio_lock);
    audio_post(AUDIO_EV_STATE);
}

static void audio_route_changed(void)
{
    pthread_mutex_lock(&audio_lock);
    audio_route_serial++;
    pthread_mutex_unlock(&audio_lock);
    audio_post(AUDIO_EV_ROUTE);
}

static void audio_set_interrupted(int on)
{
    pthread_mutex_lock(&audio_lock);
    if (audio_interrupted == on) {
        pthread_mutex_unlock(&audio_lock);
        return;
    }
    audio_interrupted = on;
    audio_interrupt_serial++;
    pthread_mutex_unlock(&audio_lock);
    audio_post(AUDIO_EV_INTERRUPT);
}

static int audio_args_ok(int rate, int channels)
{
    return rate >= 8000 && rate <= 48000 && channels >= 1 && channels <= 2;
}

int salam_host_audio_capture_start(int rate, int channels, int voice)
{
    if (!audio_args_ok(rate, channels)) {
        return 0;
    }
    audio_os_capture_stop();
    pthread_mutex_lock(&audio_lock);
    int ok = audio_ring_reset(&audio_in, rate * channels * 2);
    audio_in_posted = 0;
    audio_dropped = 0;
    audio_in_state = ok ? AUDIO_READY : AUDIO_FAILED;
    pthread_mutex_unlock(&audio_lock);
    if (!ok) {
        return 0;
    }
    int r = audio_os_capture_start(rate, channels, voice);
    if (r != AUDIO_READY) {
        pthread_mutex_lock(&audio_lock);
        audio_in_state = r;
        pthread_mutex_unlock(&audio_lock);
    }
    return r == AUDIO_READY || r == AUDIO_WAITING;
}

int salam_host_audio_capture_stop(void)
{
    audio_os_capture_stop();
    pthread_mutex_lock(&audio_lock);
    audio_in_state = AUDIO_IDLE;
    audio_in.head = 0;
    audio_in.count = 0;
    audio_in_posted = 0;
    pthread_mutex_unlock(&audio_lock);
    return 1;
}

int salam_host_audio_capture_read(int16_t *out, int max)
{
    int n = 0;
    if (out == NULL || max <= 0) {
        return 0;
    }
    pthread_mutex_lock(&audio_lock);
    if (audio_in.cap > 0) {
        n = audio_ring_take(&audio_in, out, max);
    }
    audio_in_posted = 0;
    pthread_mutex_unlock(&audio_lock);
    return n;
}

int salam_host_audio_play_start(int rate, int channels, int voice)
{
    if (!audio_args_ok(rate, channels)) {
        return 0;
    }
    audio_os_play_stop();
    pthread_mutex_lock(&audio_lock);
    int ok = audio_ring_reset(&audio_out, rate * channels * 10);
    audio_out_primed = 0;
    audio_underruns = 0;
    audio_out_state = ok ? AUDIO_READY : AUDIO_FAILED;
    pthread_mutex_unlock(&audio_lock);
    if (!ok) {
        return 0;
    }
    int r = audio_os_play_start(rate, channels, voice);
    if (r != AUDIO_READY) {
        pthread_mutex_lock(&audio_lock);
        audio_out_state = r;
        pthread_mutex_unlock(&audio_lock);
    }
    return r == AUDIO_READY;
}

int salam_host_audio_play_write(const int16_t *in, int n)
{
    int took = 0;
    if (in == NULL || n <= 0) {
        return 0;
    }
    pthread_mutex_lock(&audio_lock);
    if (audio_out_state == AUDIO_READY && audio_out.cap > 0) {
        took = audio_ring_put(&audio_out, in, n);
    }
    pthread_mutex_unlock(&audio_lock);
    return took;
}

int salam_host_audio_play_stop(void)
{
    audio_os_play_stop();
    pthread_mutex_lock(&audio_lock);
    audio_out_state = AUDIO_IDLE;
    audio_out.head = 0;
    audio_out.count = 0;
    audio_out_primed = 0;
    pthread_mutex_unlock(&audio_lock);
    return 1;
}

int salam_host_audio_route(int route)
{
    if (route < 0 || route > 4) {
        return 0;
    }
    return audio_os_route(route);
}

int salam_host_audio_info(int what)
{
    if (what == 2) {
        return audio_os_current_route();
    }
    int v = 0;
    pthread_mutex_lock(&audio_lock);
    switch (what) {
    case 0:
        v = audio_in_state;
        break;
    case 1:
        v = audio_out_state;
        break;
    case 3:
        v = audio_route_serial;
        break;
    case 4:
        v = audio_interrupted;
        break;
    case 5:
        v = audio_out.count;
        break;
    case 6:
        v = audio_dropped;
        break;
    case 7:
        v = audio_underruns;
        break;
    case 8:
        v = audio_interrupt_serial;
        break;
    case 9:
        v = audio_in.count;
        break;
    default:
        break;
    }
    pthread_mutex_unlock(&audio_lock);
    return v;
}

#endif
