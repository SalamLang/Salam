/*
 * Newest-frame store for the camera hosts (Android feature_camera.c and
 * iOS feature_camera.m). Frames are kept as compact NV12: a Y plane of
 * width * height bytes, then interleaved U and V at half resolution.
 *
 * Three slots: the capture thread fills `back` and swaps it with `ready`;
 * the Salam thread swaps `ready` into `front` and reads `front`. Neither
 * side waits on the other while copying, and older frames are dropped.
 */
#ifndef SALAM_CAMERA_FRAMES_H
#define SALAM_CAMERA_FRAMES_H

#include <pthread.h>
#include <stdlib.h>
#include <string.h>

#define CAMERA_EV_FRAME 110
#define CAMERA_EV_STATE 111

typedef struct {
    unsigned char *data;
    size_t cap;
    int width;
    int height;
    int rotation;
    double seq;
    double timestamp;
} camera_slot;

static pthread_mutex_t camera_mu = PTHREAD_MUTEX_INITIALIZER;
static camera_slot camera_slots[3];
static camera_slot *camera_back = &camera_slots[0];
static camera_slot *camera_ready = &camera_slots[1];
static camera_slot *camera_front = &camera_slots[2];
static int camera_fresh;
static int camera_posted;
static int camera_live;
static double camera_count;
static int camera_state_now;

static size_t camera_nv12_size(int w, int h)
{
    return (size_t)w * (size_t)h + (size_t)((w + 1) / 2) * 2 * (size_t)((h + 1) / 2);
}

/* Capture thread: room for one NV12 frame in the back slot, or NULL. */
static unsigned char *camera_begin(int w, int h)
{
    size_t need;
    if (w <= 0 || h <= 0 || w > 8192 || h > 8192) {
        return NULL;
    }
    need = camera_nv12_size(w, h);
    if (camera_back->cap < need) {
        unsigned char *p = (unsigned char *)realloc(camera_back->data, need);
        if (p == NULL) {
            return NULL;
        }
        camera_back->data = p;
        camera_back->cap = need;
    }
    camera_back->width = w;
    camera_back->height = h;
    return camera_back->data;
}

/* Capture thread: publish the back slot. Returns 1 when the caller should post an event. */
static int camera_commit(int rotation, double timestamp)
{
    int post;
    camera_slot *t;
    camera_back->rotation = rotation;
    camera_back->timestamp = timestamp;
    pthread_mutex_lock(&camera_mu);
    if (!camera_live) {
        pthread_mutex_unlock(&camera_mu);
        return 0;
    }
    camera_count += 1;
    camera_back->seq = camera_count;
    t = camera_ready;
    camera_ready = camera_back;
    camera_back = t;
    camera_fresh = 1;
    post = !camera_posted;
    camera_posted = 1;
    pthread_mutex_unlock(&camera_mu);
    return post;
}

static void camera_set_live(int live)
{
    pthread_mutex_lock(&camera_mu);
    camera_live = live;
    pthread_mutex_unlock(&camera_mu);
}

static void camera_forget(void)
{
    pthread_mutex_lock(&camera_mu);
    camera_live = 0;
    camera_slots[0].seq = 0;
    camera_slots[1].seq = 0;
    camera_slots[2].seq = 0;
    camera_fresh = 0;
    camera_posted = 0;
    pthread_mutex_unlock(&camera_mu);
}

static void camera_set_state(int s)
{
    pthread_mutex_lock(&camera_mu);
    camera_state_now = s;
    pthread_mutex_unlock(&camera_mu);
}

static int camera_get_state(void)
{
    int s;
    pthread_mutex_lock(&camera_mu);
    s = camera_state_now;
    pthread_mutex_unlock(&camera_mu);
    return s;
}

static double camera_newest(void)
{
    double s;
    pthread_mutex_lock(&camera_mu);
    s = camera_fresh ? camera_ready->seq : camera_front->seq;
    pthread_mutex_unlock(&camera_mu);
    return s;
}

static unsigned char camera_clamp(int t)
{
    if (t < 0) {
        return 0;
    }
    t >>= 16;
    return (unsigned char)(t > 255 ? 255 : t);
}

/* Full range BT.601 in 16.16 fixed point; std/device/camera NV12ToRGBA does the same. */
static void camera_nv12_rgba(const unsigned char *src, int w, int h, unsigned char *out)
{
    const unsigned char *uv = src + (size_t)w * (size_t)h;
    size_t row = (size_t)((w + 1) / 2) * 2;
    int i, j;
    for (j = 0; j < h; j++) {
        const unsigned char *yr = src + (size_t)j * (size_t)w;
        const unsigned char *cr = uv + (size_t)(j / 2) * row;
        unsigned char *o = out + (size_t)j * (size_t)w * 4;
        for (i = 0; i < w; i++) {
            int y = (yr[i] << 16) + 32768;
            int u = cr[(i / 2) * 2] - 128;
            int v = cr[(i / 2) * 2 + 1] - 128;
            o[0] = camera_clamp(y + 91881 * v);
            o[1] = camera_clamp(y - 22554 * u - 46802 * v);
            o[2] = camera_clamp(y + 116130 * u);
            o[3] = 255;
            o += 4;
        }
    }
}

/*
 * Salam thread: take the newest frame and write it to out as RGBA
 * (format 0) or NV12 (format 1). info gets seq, width, height, rotation
 * and timestamp (ns). Returns the bytes written, 0 when there is no
 * frame, or minus the size needed when cap is too small.
 */
static int camera_read(unsigned char *out, int cap, int format, double *info)
{
    camera_slot *f;
    size_t need;
    pthread_mutex_lock(&camera_mu);
    if (camera_fresh) {
        camera_slot *t = camera_front;
        camera_front = camera_ready;
        camera_ready = t;
        camera_fresh = 0;
    }
    camera_posted = 0;
    pthread_mutex_unlock(&camera_mu);
    f = camera_front;
    if (f->seq == 0 || f->data == NULL) {
        return 0;
    }
    if (info != NULL) {
        info[0] = f->seq;
        info[1] = f->width;
        info[2] = f->height;
        info[3] = f->rotation;
        info[4] = f->timestamp;
    }
    need = format == 1 ? camera_nv12_size(f->width, f->height) : (size_t)f->width * (size_t)f->height * 4;
    if (need > 0x7fffffff) {
        return 0;
    }
    if (out == NULL || cap < 0 || (size_t)cap < need) {
        return -(int)need;
    }
    if (format == 1) {
        memcpy(out, f->data, need);
    } else {
        camera_nv12_rgba(f->data, f->width, f->height, out);
    }
    return (int)need;
}

#endif
