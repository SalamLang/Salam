/* midi: ports through MidiManager (see docs/design/DEVICE_APIS.md). Kotlin
 * side: Midi.kt. Received bytes wait here as "id \x1f seconds \x1f hex" records,
 * and one SALAM_EV_DEVICE is posted until the app reads them. */

#include <jni.h>
#include <pthread.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#include "salam_host_jni.h"

#define MIDI_EVENT 200
#define MIDI_QUEUE_MAX (4 * 1024 * 1024)

struct midi_port {
    char *id;
    struct midi_port *next;
};

static pthread_mutex_t midi_mu = PTHREAD_MUTEX_INITIALIZER;
static char *midi_records;
static char *midi_handed;
static char *midi_queue;
static size_t midi_used;
static size_t midi_room;
static char *midi_taken;
static struct midi_port *midi_opened;
static int midi_flags;
static int midi_posted;
static int midi_session;
static int midi_running;
static jclass midi_cls;
static jmethodID midi_supported_mid;
static jmethodID midi_start_mid;
static jmethodID midi_stop_mid;
static jmethodID midi_open_mid;
static jmethodID midi_close_mid;
static jmethodID midi_send_mid;

static jclass midi_class(JNIEnv *env)
{
    pthread_mutex_lock(&midi_mu);
    if (midi_cls == NULL) {
        jclass c = salam_jni_class(env, "ir.salamlang.host.Midi");
        if (c != NULL) {
            midi_supported_mid = (*env)->GetStaticMethodID(env, c, "supported", "()Z");
            midi_start_mid = (*env)->GetStaticMethodID(env, c, "start", "(I)Z");
            midi_stop_mid = (*env)->GetStaticMethodID(env, c, "stop", "()Z");
            midi_open_mid = (*env)->GetStaticMethodID(env, c, "open", "(Ljava/lang/String;)Z");
            midi_close_mid = (*env)->GetStaticMethodID(env, c, "close", "(Ljava/lang/String;)Z");
            midi_send_mid = (*env)->GetStaticMethodID(env, c, "send", "(Ljava/lang/String;[B)Z");
            if ((*env)->ExceptionCheck(env)) {
                (*env)->ExceptionClear(env);
                (*env)->DeleteGlobalRef(env, c);
                c = NULL;
            }
        }
        midi_cls = c;
    }
    jclass out = midi_cls;
    pthread_mutex_unlock(&midi_mu);
    return out;
}

static int midi_result(JNIEnv *env, jboolean r)
{
    if ((*env)->ExceptionCheck(env)) {
        (*env)->ExceptionClear(env);
        return 0;
    }
    return r ? 1 : 0;
}

static int midi_is_open_locked(const char *id)
{
    for (struct midi_port *p = midi_opened; p != NULL; p = p->next) {
        if (strcmp(p->id, id) == 0) {
            return 1;
        }
    }
    return 0;
}

static void midi_forget_locked(const char *id)
{
    struct midi_port **at = &midi_opened;
    while (*at != NULL) {
        struct midi_port *p = *at;
        if (id == NULL || strcmp(p->id, id) == 0) {
            *at = p->next;
            free(p->id);
            free(p);
        } else {
            at = &p->next;
        }
    }
}

static void midi_post_locked(int flag, int *post)
{
    midi_flags |= flag;
    if (!midi_posted) {
        midi_posted = 1;
        *post = 1;
    }
}

static int midi_reset(int running)
{
    pthread_mutex_lock(&midi_mu);
    free(midi_records);
    midi_records = NULL;
    midi_forget_locked(NULL);
    midi_used = 0;
    midi_flags = 0;
    midi_posted = 0;
    midi_running = running;
    int session = ++midi_session;
    pthread_mutex_unlock(&midi_mu);
    return session;
}

int salam_host_midi_supported(void)
{
    int attached;
    JNIEnv *env = salam_jni_env(&attached);
    if (env == NULL) {
        return 0;
    }
    jclass c = midi_class(env);
    int r = c != NULL ? midi_result(env, (*env)->CallStaticBooleanMethod(env, c, midi_supported_mid)) : 0;
    salam_jni_done(attached);
    return r;
}

int salam_host_midi_start(void)
{
    int attached;
    JNIEnv *env = salam_jni_env(&attached);
    if (env == NULL) {
        return 0;
    }
    int r = 0;
    jclass c = midi_class(env);
    if (c != NULL) {
        int session = midi_reset(1);
        r = midi_result(env, (*env)->CallStaticBooleanMethod(env, c, midi_start_mid, (jint)session));
        if (!r) {
            midi_reset(0);
        }
    }
    salam_jni_done(attached);
    return r;
}

int salam_host_midi_stop(void)
{
    int attached;
    JNIEnv *env = salam_jni_env(&attached);
    midi_reset(0);
    if (env == NULL) {
        return 0;
    }
    jclass c = midi_class(env);
    int r = c != NULL ? midi_result(env, (*env)->CallStaticBooleanMethod(env, c, midi_stop_mid)) : 0;
    salam_jni_done(attached);
    return r;
}

int salam_host_midi_poll(void)
{
    pthread_mutex_lock(&midi_mu);
    int flags = midi_flags;
    midi_flags = 0;
    midi_posted = 0;
    pthread_mutex_unlock(&midi_mu);
    return flags;
}

/* Valid until the next call. */
const char *salam_host_midi_ports(void)
{
    pthread_mutex_lock(&midi_mu);
    free(midi_handed);
    midi_handed = midi_records != NULL ? strdup(midi_records) : NULL;
    const char *out = midi_handed != NULL ? midi_handed : "";
    pthread_mutex_unlock(&midi_mu);
    return out;
}

/* Valid until the next call. */
const char *salam_host_midi_take(void)
{
    pthread_mutex_lock(&midi_mu);
    free(midi_taken);
    midi_taken = midi_used > 0 ? midi_queue : NULL;
    if (midi_taken != NULL) {
        midi_queue = NULL;
        midi_used = 0;
        midi_room = 0;
    }
    const char *out = midi_taken != NULL ? midi_taken : "";
    pthread_mutex_unlock(&midi_mu);
    return out;
}

static int midi_call(jmethodID *mid, const char *id)
{
    int attached;
    JNIEnv *env = salam_jni_env(&attached);
    if (env == NULL) {
        return 0;
    }
    int r = 0;
    jclass c = midi_class(env);
    jstring js = c != NULL ? salam_jni_str(env, id) : NULL;
    if (js != NULL) {
        r = midi_result(env, (*env)->CallStaticBooleanMethod(env, c, *mid, js));
        (*env)->DeleteLocalRef(env, js);
    }
    salam_jni_done(attached);
    return r;
}

static int midi_listed_locked(const char *id)
{
    size_t n = strlen(id);
    const char *p = midi_records;
    while (n > 0 && p != NULL && *p != 0) {
        if (strncmp(p, id, n) == 0 && p[n] == '\x1f') {
            return 1;
        }
        p = strchr(p, '\x1e');
        p = p != NULL ? p + 1 : NULL;
    }
    return 0;
}

int salam_host_midi_open(const char *id)
{
    if (id == NULL) {
        return 0;
    }
    pthread_mutex_lock(&midi_mu);
    int known = midi_running && midi_listed_locked(id);
    int already = known && midi_is_open_locked(id);
    if (known && !already) {
        struct midi_port *p = calloc(1, sizeof(*p));
        char *name = strdup(id);
        if (p == NULL || name == NULL) {
            free(p);
            free(name);
            known = 0;
        } else {
            p->id = name;
            p->next = midi_opened;
            midi_opened = p;
        }
    }
    pthread_mutex_unlock(&midi_mu);
    if (!known || already) {
        return known;
    }
    if (!midi_call(&midi_open_mid, id)) {
        pthread_mutex_lock(&midi_mu);
        midi_forget_locked(id);
        pthread_mutex_unlock(&midi_mu);
        return 0;
    }
    return 1;
}

int salam_host_midi_close(const char *id)
{
    if (id == NULL) {
        return 0;
    }
    pthread_mutex_lock(&midi_mu);
    midi_forget_locked(id);
    pthread_mutex_unlock(&midi_mu);
    return midi_call(&midi_close_mid, id);
}

int salam_host_midi_is_open(const char *id)
{
    pthread_mutex_lock(&midi_mu);
    int r = id != NULL && midi_is_open_locked(id);
    pthread_mutex_unlock(&midi_mu);
    return r;
}

int salam_host_midi_send(const char *id, const unsigned char *bytes, int count)
{
    if (bytes == NULL || count <= 0 || !salam_host_midi_is_open(id)) {
        return 0;
    }
    int attached;
    JNIEnv *env = salam_jni_env(&attached);
    if (env == NULL) {
        return 0;
    }
    int r = 0;
    jclass c = midi_class(env);
    jstring js = c != NULL ? salam_jni_str(env, id) : NULL;
    jbyteArray data = js != NULL ? (*env)->NewByteArray(env, count) : NULL;
    if (data != NULL) {
        (*env)->SetByteArrayRegion(env, data, 0, count, (const jbyte *)bytes);
        r = midi_result(env, (*env)->CallStaticBooleanMethod(env, c, midi_send_mid, js, data));
        (*env)->DeleteLocalRef(env, data);
    } else if ((*env)->ExceptionCheck(env)) {
        (*env)->ExceptionClear(env);
    }
    if (js != NULL) {
        (*env)->DeleteLocalRef(env, js);
    }
    salam_jni_done(attached);
    return r;
}

JNIEXPORT void JNICALL Java_ir_salamlang_host_Midi_nativePorts(JNIEnv *env, jclass cls, jint session, jstring records)
{
    (void)cls;
    char *text = salam_jni_utf8(env, records);
    if (text == NULL) {
        return;
    }
    int post = 0;
    pthread_mutex_lock(&midi_mu);
    if (midi_running && session == midi_session) {
        free(midi_records);
        midi_records = text;
        text = NULL;
        midi_post_locked(2, &post);
    }
    pthread_mutex_unlock(&midi_mu);
    free(text);
    if (post) {
        salam_host_device_changed(MIDI_EVENT);
    }
}

static int midi_room_locked(size_t more)
{
    size_t need = midi_used + more;
    if (need > MIDI_QUEUE_MAX) {
        return 0;
    }
    if (need > midi_room) {
        size_t room = midi_room > 0 ? midi_room : 1024;
        while (room < need) {
            room *= 2;
        }
        char *grown = realloc(midi_queue, room);
        if (grown == NULL) {
            return 0;
        }
        midi_queue = grown;
        midi_room = room;
    }
    return 1;
}

JNIEXPORT void JNICALL Java_ir_salamlang_host_Midi_nativeData(JNIEnv *env, jclass cls, jint session, jstring id,
                                                              jbyteArray bytes, jint offset, jint count, jdouble time)
{
    static const char digits[] = "0123456789abcdef";
    (void)cls;
    if (count <= 0 || offset < 0 || offset > (*env)->GetArrayLength(env, bytes) - count) {
        return;
    }
    char *name = salam_jni_utf8(env, id);
    unsigned char *raw = malloc((size_t)count);
    if (name == NULL || raw == NULL) {
        free(name);
        free(raw);
        return;
    }
    (*env)->GetByteArrayRegion(env, bytes, offset, count, (jbyte *)raw);
    char stamp[40];
    int n = snprintf(stamp, sizeof(stamp), "\x1f%.6f\x1f", time);
    size_t len = strlen(name);
    int post = 0;
    pthread_mutex_lock(&midi_mu);
    if (n > 0 && n < (int)sizeof(stamp) && midi_running && session == midi_session && midi_is_open_locked(name) &&
        midi_room_locked(len + (size_t)n + (size_t)count * 2 + 2)) {
        char *p = midi_queue + midi_used;
        if (midi_used > 0) {
            *p++ = '\x1e';
        }
        memcpy(p, name, len);
        p += len;
        memcpy(p, stamp, (size_t)n);
        p += n;
        for (int i = 0; i < count; i++) {
            *p++ = digits[raw[i] >> 4];
            *p++ = digits[raw[i] & 15];
        }
        *p = 0;
        midi_used = (size_t)(p - midi_queue);
        midi_post_locked(1, &post);
    }
    pthread_mutex_unlock(&midi_mu);
    free(name);
    free(raw);
    if (post) {
        salam_host_device_changed(MIDI_EVENT);
    }
}

JNIEXPORT void JNICALL Java_ir_salamlang_host_Midi_nativeClosed(JNIEnv *env, jclass cls, jint session, jstring id)
{
    (void)cls;
    char *name = salam_jni_utf8(env, id);
    if (name == NULL) {
        return;
    }
    int post = 0;
    pthread_mutex_lock(&midi_mu);
    if (midi_running && session == midi_session) {
        midi_forget_locked(name);
        midi_post_locked(2, &post);
    }
    pthread_mutex_unlock(&midi_mu);
    free(name);
    if (post) {
        salam_host_device_changed(MIDI_EVENT);
    }
}
