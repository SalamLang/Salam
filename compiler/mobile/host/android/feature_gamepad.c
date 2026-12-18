/* gamepad: controllers through InputDevice (see docs/design/DEVICE_APIS.md).
 * Kotlin side: Gamepads.kt. The list and the newest values are kept here, and
 * nativeFlush posts one SALAM_EV_DEVICE unless the last one was not read yet. */

#include <jni.h>
#include <pthread.h>
#include <stdlib.h>
#include <string.h>

#include "salam_host_jni.h"

#define GAMEPAD_EVENT 190
#define GAMEPAD_SLOTS 16
#define GAMEPAD_STRIDE 117

static pthread_mutex_t gamepad_mu = PTHREAD_MUTEX_INITIALIZER;
static char *gamepad_records;
static char *gamepad_handed;
static char gamepad_keys[GAMEPAD_SLOTS][16];
static double gamepad_values[GAMEPAD_SLOTS][GAMEPAD_STRIDE];
static int gamepad_flags;
static int gamepad_posted;
static int gamepad_running;
static jclass gamepad_cls;
static jmethodID gamepad_start_mid;
static jmethodID gamepad_stop_mid;
static jmethodID gamepad_rumble_mid;

static jclass gamepad_class(JNIEnv *env)
{
    pthread_mutex_lock(&gamepad_mu);
    if (gamepad_cls == NULL) {
        jclass c = salam_jni_class(env, "ir.salamlang.host.Gamepads");
        if (c != NULL) {
            gamepad_start_mid = (*env)->GetStaticMethodID(env, c, "start", "()Z");
            gamepad_stop_mid = (*env)->GetStaticMethodID(env, c, "stop", "()Z");
            gamepad_rumble_mid = (*env)->GetStaticMethodID(env, c, "rumble", "(Ljava/lang/String;DDI)Z");
            if ((*env)->ExceptionCheck(env)) {
                (*env)->ExceptionClear(env);
                (*env)->DeleteGlobalRef(env, c);
                c = NULL;
            }
        }
        gamepad_cls = c;
    }
    jclass out = gamepad_cls;
    pthread_mutex_unlock(&gamepad_mu);
    return out;
}

static void gamepad_reset(int running)
{
    pthread_mutex_lock(&gamepad_mu);
    free(gamepad_records);
    gamepad_records = NULL;
    memset(gamepad_keys, 0, sizeof(gamepad_keys));
    gamepad_flags = 0;
    gamepad_posted = 0;
    gamepad_running = running;
    pthread_mutex_unlock(&gamepad_mu);
}

static int gamepad_switch(int enable)
{
    int attached;
    JNIEnv *env = salam_jni_env(&attached);
    if (env == NULL) {
        return 0;
    }
    int r = 0;
    jclass c = gamepad_class(env);
    if (c != NULL) {
        gamepad_reset(enable);
        r = (*env)->CallStaticBooleanMethod(env, c, enable ? gamepad_start_mid : gamepad_stop_mid) ? 1 : 0;
        if ((*env)->ExceptionCheck(env)) {
            (*env)->ExceptionClear(env);
            r = 0;
        }
        if (!r) {
            gamepad_reset(0);
        }
    }
    salam_jni_done(attached);
    return r;
}

int salam_host_gamepad_start(void)
{
    return gamepad_switch(1);
}

int salam_host_gamepad_stop(void)
{
    return gamepad_switch(0);
}

int salam_host_gamepad_poll(void)
{
    pthread_mutex_lock(&gamepad_mu);
    int flags = gamepad_flags;
    gamepad_flags = 0;
    gamepad_posted = 0;
    pthread_mutex_unlock(&gamepad_mu);
    return flags;
}

/* Valid until the next call. */
const char *salam_host_gamepad_list(void)
{
    pthread_mutex_lock(&gamepad_mu);
    free(gamepad_handed);
    gamepad_handed = gamepad_records != NULL ? strdup(gamepad_records) : NULL;
    const char *out = gamepad_handed != NULL ? gamepad_handed : "";
    pthread_mutex_unlock(&gamepad_mu);
    return out;
}

static int gamepad_slot(const char *key)
{
    for (int i = 0; key[0] != 0 && i < GAMEPAD_SLOTS; i++) {
        if (strcmp(gamepad_keys[i], key) == 0) {
            return i;
        }
    }
    return -1;
}

int salam_host_gamepad_read(const char *key, double *out)
{
    pthread_mutex_lock(&gamepad_mu);
    int i = key != NULL ? gamepad_slot(key) : -1;
    if (i >= 0) {
        memcpy(out, gamepad_values[i], sizeof(gamepad_values[i]));
    }
    pthread_mutex_unlock(&gamepad_mu);
    return i >= 0;
}

int salam_host_gamepad_rumble(const char *key, double strong, double weak, int ms)
{
    int attached;
    JNIEnv *env = salam_jni_env(&attached);
    if (env == NULL) {
        return 0;
    }
    int r = 0;
    jclass c = gamepad_class(env);
    jstring js = c != NULL ? salam_jni_str(env, key) : NULL;
    if (js != NULL) {
        r = (*env)->CallStaticBooleanMethod(env, c, gamepad_rumble_mid, js, strong, weak, (jint)ms) ? 1 : 0;
        if ((*env)->ExceptionCheck(env)) {
            (*env)->ExceptionClear(env);
            r = 0;
        }
        (*env)->DeleteLocalRef(env, js);
    }
    salam_jni_done(attached);
    return r;
}

static int gamepad_listed(const char *records, const char *key)
{
    size_t n = strlen(key);
    const char *p = records;
    while (p != NULL && *p != 0) {
        if (strncmp(p, key, n) == 0 && p[n] == '\x1f') {
            return 1;
        }
        p = strchr(p, '\x1e');
        p = p != NULL ? p + 1 : NULL;
    }
    return 0;
}

JNIEXPORT void JNICALL Java_ir_salamlang_host_Gamepads_nativeList(JNIEnv *env, jclass cls, jstring records)
{
    (void)cls;
    char *text = salam_jni_utf8(env, records);
    if (text == NULL) {
        return;
    }
    pthread_mutex_lock(&gamepad_mu);
    if (gamepad_running) {
        free(gamepad_records);
        gamepad_records = text;
        text = NULL;
        for (int i = 0; i < GAMEPAD_SLOTS; i++) {
            if (gamepad_keys[i][0] != 0 && !gamepad_listed(gamepad_records, gamepad_keys[i])) {
                gamepad_keys[i][0] = 0;
            }
        }
        gamepad_flags = 3;
    }
    pthread_mutex_unlock(&gamepad_mu);
    free(text);
}

JNIEXPORT void JNICALL Java_ir_salamlang_host_Gamepads_nativeValues(JNIEnv *env, jclass cls, jstring key,
                                                                    jdoubleArray values)
{
    (void)cls;
    char *name = salam_jni_utf8(env, key);
    if (name == NULL || strlen(name) >= sizeof(gamepad_keys[0]) ||
        (*env)->GetArrayLength(env, values) != GAMEPAD_STRIDE) {
        free(name);
        return;
    }
    double got[GAMEPAD_STRIDE];
    (*env)->GetDoubleArrayRegion(env, values, 0, GAMEPAD_STRIDE, got);
    pthread_mutex_lock(&gamepad_mu);
    if (gamepad_running) {
        int i = gamepad_slot(name);
        for (int k = 0; i < 0 && k < GAMEPAD_SLOTS; k++) {
            if (gamepad_keys[k][0] == 0) {
                strcpy(gamepad_keys[k], name);
                i = k;
            }
        }
        if (i >= 0) {
            memcpy(gamepad_values[i], got, sizeof(got));
            gamepad_flags |= 1;
        }
    }
    pthread_mutex_unlock(&gamepad_mu);
    free(name);
}

JNIEXPORT void JNICALL Java_ir_salamlang_host_Gamepads_nativeFlush(JNIEnv *env, jclass cls)
{
    (void)env;
    (void)cls;
    pthread_mutex_lock(&gamepad_mu);
    int post = gamepad_running && gamepad_flags != 0 && !gamepad_posted;
    if (post) {
        gamepad_posted = 1;
    }
    pthread_mutex_unlock(&gamepad_mu);
    if (post) {
        salam_host_device_changed(GAMEPAD_EVENT);
    }
}
