/* audio: see docs/design/DEVICE_APIS.md. Audio.kt runs AudioRecord and AudioTrack. */
#include "../common/salam_audio_core.h"

static jclass audio_cls;
static jmethodID audio_capture_start_mid;
static jmethodID audio_capture_stop_mid;
static jmethodID audio_play_start_mid;
static jmethodID audio_play_stop_mid;
static jmethodID audio_route_mid;
static jmethodID audio_current_route_mid;

static JNIEnv *audio_env(int *attached)
{
    JNIEnv *env = salam_jni_env(attached);
    if (env == NULL) {
        return NULL;
    }
    if (audio_cls == NULL) {
        jclass cls = salam_jni_class(env, "ir.salamlang.host.Audio");
        if (cls == NULL) {
            salam_jni_done(*attached);
            return NULL;
        }
        audio_capture_start_mid = (*env)->GetStaticMethodID(env, cls, "captureStart", "(III)I");
        audio_capture_stop_mid = (*env)->GetStaticMethodID(env, cls, "captureStop", "()V");
        audio_play_start_mid = (*env)->GetStaticMethodID(env, cls, "playStart", "(III)I");
        audio_play_stop_mid = (*env)->GetStaticMethodID(env, cls, "playStop", "()V");
        audio_route_mid = (*env)->GetStaticMethodID(env, cls, "route", "(I)Z");
        audio_current_route_mid = (*env)->GetStaticMethodID(env, cls, "currentRoute", "()I");
        if ((*env)->ExceptionCheck(env)) {
            (*env)->ExceptionClear(env);
            salam_jni_done(*attached);
            return NULL;
        }
        audio_cls = cls;
    }
    return env;
}

static int audio_call_int(jmethodID mid, int nargs, int a, int b, int c)
{
    int attached;
    JNIEnv *env = audio_env(&attached);
    if (env == NULL) {
        return 0;
    }
    int r = 0;
    if (mid == NULL) {
        r = 0;
    } else if (nargs == 0) {
        r = (*env)->CallStaticIntMethod(env, audio_cls, mid);
    } else if (nargs == 1) {
        r = (*env)->CallStaticBooleanMethod(env, audio_cls, mid, (jint)a) ? 1 : 0;
    } else {
        r = (*env)->CallStaticIntMethod(env, audio_cls, mid, (jint)a, (jint)b, (jint)c);
    }
    if ((*env)->ExceptionCheck(env)) {
        (*env)->ExceptionClear(env);
        r = 0;
    }
    salam_jni_done(attached);
    return r;
}

static void audio_call_void(jmethodID mid)
{
    int attached;
    JNIEnv *env = audio_env(&attached);
    if (env == NULL) {
        return;
    }
    if (mid != NULL) {
        (*env)->CallStaticVoidMethod(env, audio_cls, mid);
        if ((*env)->ExceptionCheck(env)) {
            (*env)->ExceptionClear(env);
        }
    }
    salam_jni_done(attached);
}

static int audio_result(int r)
{
    if (r == 1) {
        return AUDIO_READY;
    }
    return r == -1 ? AUDIO_DENIED : AUDIO_FAILED;
}

static int audio_os_capture_start(int rate, int channels, int voice)
{
    return audio_result(audio_call_int(audio_capture_start_mid, 3, rate, channels, voice));
}

static void audio_os_capture_stop(void)
{
    audio_call_void(audio_capture_stop_mid);
}

static int audio_os_play_start(int rate, int channels, int voice)
{
    return audio_result(audio_call_int(audio_play_start_mid, 3, rate, channels, voice));
}

static void audio_os_play_stop(void)
{
    audio_call_void(audio_play_stop_mid);
}

static int audio_os_route(int route)
{
    return audio_call_int(audio_route_mid, 1, route, 0, 0);
}

static int audio_os_current_route(void)
{
    return audio_call_int(audio_current_route_mid, 0, 0, 0, 0);
}

JNIEXPORT void JNICALL Java_ir_salamlang_host_Audio_nativeCaptured(JNIEnv *env, jclass cls, jshortArray data, jint n)
{
    (void)cls;
    jshort tmp[2048];
    jsize len = (*env)->GetArrayLength(env, data);
    if (n > len) {
        n = len;
    }
    for (jint off = 0; off < n;) {
        jint k = n - off;
        if (k > 2048) {
            k = 2048;
        }
        (*env)->GetShortArrayRegion(env, data, off, k, tmp);
        audio_captured((const int16_t *)tmp, k);
        off += k;
    }
}

JNIEXPORT jint JNICALL Java_ir_salamlang_host_Audio_nativePull(JNIEnv *env, jclass cls, jshortArray data, jint n)
{
    (void)cls;
    jshort tmp[2048];
    jint got = 0;
    jsize len = (*env)->GetArrayLength(env, data);
    if (n > len) {
        n = len;
    }
    for (jint off = 0; off < n;) {
        jint k = n - off;
        if (k > 2048) {
            k = 2048;
        }
        got += audio_pull((int16_t *)tmp, k);
        (*env)->SetShortArrayRegion(env, data, off, k, tmp);
        off += k;
    }
    return got;
}

JNIEXPORT void JNICALL Java_ir_salamlang_host_Audio_nativeState(JNIEnv *env, jclass cls, jint playback, jint state)
{
    (void)env;
    (void)cls;
    audio_set_state(playback, state);
}

JNIEXPORT void JNICALL Java_ir_salamlang_host_Audio_nativeRoute(JNIEnv *env, jclass cls)
{
    (void)env;
    (void)cls;
    audio_route_changed();
}

JNIEXPORT void JNICALL Java_ir_salamlang_host_Audio_nativeInterrupted(JNIEnv *env, jclass cls, jint on)
{
    (void)env;
    (void)cls;
    audio_set_interrupted(on);
}
