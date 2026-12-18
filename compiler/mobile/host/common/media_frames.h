/*
 * Players of the page's video and audio elements, shared by feature_media.c
 * (Android) and feature_media.m (iOS). A player number is never used again, so
 * a late callback of a closed player finds nothing. The player thread writes
 * the newest picture and the Salam thread copies it out, both under the lock.
 */
#ifndef SALAM_MEDIA_FRAMES_H
#define SALAM_MEDIA_FRAMES_H

#include <pthread.h>
#include <stdlib.h>
#include <string.h>

#define MEDIA_EV_STATE 180
#define MEDIA_EV_FRAME 181
#define MEDIA_MAX 16

enum { MEDIA_LOADING = 1, MEDIA_READY = 2, MEDIA_FAILED = 3 };
enum { MEDIA_RGBA = 0, MEDIA_NV12 = 1 };
enum { MEDIA_PAUSE, MEDIA_PLAY, MEDIA_SEEKED, MEDIA_ENDED, MEDIA_ERROR };

typedef struct {
    int id;
    int state;
    int playing;
    int ends;
    int seeks;
    int width;
    int height;
    double duration;
    double time;
    double seq;
    int posted;
    unsigned char *data;
    size_t cap;
    int data_width;
    int data_height;
    int data_format;
    int data_rotation;
} media_player;

static pthread_mutex_t media_mu = PTHREAD_MUTEX_INITIALIZER;
static media_player media_players[MEDIA_MAX];
static int media_last_id;

/* Call with media_mu held. */
static media_player *media_find(int id)
{
    int i;
    for (i = 0; i < MEDIA_MAX; i++) {
        if (id > 0 && media_players[i].id == id) {
            return &media_players[i];
        }
    }
    return NULL;
}

/* A new player, or 0 when all of them are in use. */
static int media_new(void)
{
    int i;
    int id = 0;
    pthread_mutex_lock(&media_mu);
    for (i = 0; i < MEDIA_MAX && id == 0; i++) {
        if (media_players[i].id == 0) {
            id = ++media_last_id;
            media_players[i].id = id;
            media_players[i].state = MEDIA_LOADING;
        }
    }
    pthread_mutex_unlock(&media_mu);
    return id;
}

static void media_drop(int id)
{
    media_player *p;
    pthread_mutex_lock(&media_mu);
    p = media_find(id);
    if (p != NULL) {
        free(p->data);
        memset(p, 0, sizeof *p);
    }
    pthread_mutex_unlock(&media_mu);
}

/* Both return 1 when the player is still open, so the caller posts an event. */
static int media_loaded(int id, double duration, int width, int height)
{
    media_player *p;
    int ok = 0;
    pthread_mutex_lock(&media_mu);
    p = media_find(id);
    if (p != NULL && p->state != MEDIA_FAILED) {
        p->state = MEDIA_READY;
        p->duration = duration;
        p->width = width;
        p->height = height;
        ok = 1;
    }
    pthread_mutex_unlock(&media_mu);
    return ok;
}

static int media_news(int id, int what, double time)
{
    media_player *p;
    int ok = 0;
    pthread_mutex_lock(&media_mu);
    p = media_find(id);
    if (p != NULL) {
        ok = 1;
        if (time >= 0) {
            p->time = time;
        }
        switch (what) {
        case MEDIA_PAUSE:
            p->playing = 0;
            break;
        case MEDIA_PLAY:
            p->playing = 1;
            break;
        case MEDIA_SEEKED:
            p->seeks += 1;
            break;
        case MEDIA_ENDED:
            p->ends += 1;
            p->playing = 0;
            break;
        case MEDIA_ERROR:
            p->state = MEDIA_FAILED;
            p->playing = 0;
            break;
        default:
            break;
        }
    }
    pthread_mutex_unlock(&media_mu);
    return ok;
}

static size_t media_size(int w, int h, int format)
{
    if (format == MEDIA_NV12) {
        return (size_t)w * (size_t)h + (size_t)((w + 1) / 2) * 2 * (size_t)((h + 1) / 2);
    }
    return (size_t)w * (size_t)h * 4;
}

/*
 * Keeps a picture of w by h with its row sizes (uv only for NV12); rotation is
 * the clockwise turn that makes it upright. Returns 1 when an event should be posted.
 */
static int media_show(int id, int w, int h, int format, int rotation, const unsigned char *rows, size_t stride, const unsigned char *uv,
    size_t uv_stride)
{
    media_player *p;
    size_t need;
    size_t line = format == MEDIA_NV12 ? (size_t)w : (size_t)w * 4;
    int post = 0;
    int j;
    if (w <= 0 || h <= 0 || w > 8192 || h > 8192 || rows == NULL) {
        return 0;
    }
    need = media_size(w, h, format);
    pthread_mutex_lock(&media_mu);
    p = media_find(id);
    if (p != NULL && p->cap < need) {
        unsigned char *data = (unsigned char *)realloc(p->data, need);
        if (data != NULL) {
            p->data = data;
            p->cap = need;
        }
    }
    if (p != NULL && p->cap >= need) {
        for (j = 0; j < h; j++) {
            memcpy(p->data + (size_t)j * line, rows + (size_t)j * stride, line);
        }
        if (format == MEDIA_NV12) {
            size_t pair = (size_t)((w + 1) / 2) * 2;
            for (j = 0; j < (h + 1) / 2; j++) {
                memcpy(p->data + line * (size_t)h + (size_t)j * pair, uv + (size_t)j * uv_stride, pair);
            }
        }
        p->data_width = w;
        p->data_height = h;
        p->data_format = format;
        p->data_rotation = rotation;
        p->seq += 1;
        post = !p->posted;
        p->posted = 1;
    }
    pthread_mutex_unlock(&media_mu);
    return post;
}

/* out: state, playing, ends, seeks, duration, time, width, height, picture number. */
static int media_info(int id, double *out)
{
    media_player *p;
    int ok = 0;
    pthread_mutex_lock(&media_mu);
    p = media_find(id);
    if (p != NULL && out != NULL) {
        out[0] = p->state;
        out[1] = p->playing;
        out[2] = p->ends;
        out[3] = p->seeks;
        out[4] = p->duration;
        out[5] = p->time;
        out[6] = p->width;
        out[7] = p->height;
        out[8] = p->seq;
        ok = 1;
    }
    pthread_mutex_unlock(&media_mu);
    return ok;
}

/*
 * Salam thread: copies the newest picture. info gets its width, height,
 * format and rotation. Returns the bytes written, 0 when there is no picture, or minus the
 * size needed when cap is too small.
 */
static int media_read(int id, unsigned char *out, int cap, double *info)
{
    media_player *p;
    int r = 0;
    pthread_mutex_lock(&media_mu);
    p = media_find(id);
    if (p != NULL && p->seq > 0 && info != NULL) {
        size_t need = media_size(p->data_width, p->data_height, p->data_format);
        info[0] = p->data_width;
        info[1] = p->data_height;
        info[2] = p->data_format;
        info[3] = p->data_rotation;
        if (out != NULL && cap >= 0 && (size_t)cap >= need) {
            memcpy(out, p->data, need);
            p->posted = 0;
            r = (int)need;
        } else {
            r = -(int)need;
        }
    }
    pthread_mutex_unlock(&media_mu);
    return r;
}

#endif
