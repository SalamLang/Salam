/* media: the page's video and audio elements through MediaPlayer (Media.kt). See docs/design/DEVICE_APIS.md. */
#include "../common/media_frames.h"

static jclass media_cls;
static jmethodID media_open_mid;
static jmethodID media_close_mid;
static jmethodID media_play_mid;
static jmethodID media_seek_mid;
static jmethodID media_set_mid;

static JNIEnv *media_env(int *attached)
{
    JNIEnv *env = salam_jni_env(attached);
    if (env == NULL) {
        return NULL;
    }
    if (media_cls == NULL) {
        media_cls = salam_jni_class(env, "ir.salamlang.host.Media");
        if (media_cls != NULL) {
            media_open_mid = (*env)->GetStaticMethodID(env, media_cls, "open", "(ILjava/lang/String;Z)V");
            media_close_mid = (*env)->GetStaticMethodID(env, media_cls, "close", "(I)V");
            media_play_mid = (*env)->GetStaticMethodID(env, media_cls, "play", "(I" "Z)V");
            media_seek_mid = (*env)->GetStaticMethodID(env, media_cls, "seek", "(ID)V");
            media_set_mid = (*env)->GetStaticMethodID(env, media_cls, "set", "(IDZ)V");
            if ((*env)->ExceptionCheck(env)) {
                (*env)->ExceptionClear(env);
            }
        }
    }
    if (media_cls == NULL || media_open_mid == NULL || media_close_mid == NULL || media_play_mid == NULL ||
        media_seek_mid == NULL || media_set_mid == NULL) {
        salam_jni_done(*attached);
        return NULL;
    }
    return env;
}

static int media_called(JNIEnv *env, int attached)
{
    int ok = 1;
    if ((*env)->ExceptionCheck(env)) {
        (*env)->ExceptionClear(env);
        ok = 0;
    }
    salam_jni_done(attached);
    return ok;
}

int salam_host_media_open(const char *src, int video)
{
    int attached;
    int id;
    jstring s;
    JNIEnv *env = media_env(&attached);
    if (env == NULL) {
        return 0;
    }
    s = salam_jni_str(env, src);
    id = s != NULL ? media_new() : 0;
    if (id > 0) {
        (*env)->CallStaticVoidMethod(env, media_cls, media_open_mid, (jint)id, s, (jboolean)(video != 0));
    }
    if (s != NULL) {
        (*env)->DeleteLocalRef(env, s);
    }
    if (!media_called(env, attached)) {
        media_drop(id);
        return 0;
    }
    return id;
}

int salam_host_media_close(int id)
{
    int attached;
    JNIEnv *env = media_env(&attached);
    if (env != NULL) {
        (*env)->CallStaticVoidMethod(env, media_cls, media_close_mid, (jint)id);
        media_called(env, attached);
    }
    media_drop(id);
    return 1;
}

int salam_host_media_play(int id, int on)
{
    int attached;
    JNIEnv *env = media_env(&attached);
    if (env == NULL) {
        return 0;
    }
    (*env)->CallStaticVoidMethod(env, media_cls, media_play_mid, (jint)id, (jboolean)(on != 0));
    return media_called(env, attached);
}

int salam_host_media_seek(int id, double seconds)
{
    int attached;
    JNIEnv *env = media_env(&attached);
    if (env == NULL) {
        return 0;
    }
    (*env)->CallStaticVoidMethod(env, media_cls, media_seek_mid, (jint)id, (jdouble)seconds);
    return media_called(env, attached);
}

int salam_host_media_set(int id, double volume, int loop)
{
    int attached;
    JNIEnv *env = media_env(&attached);
    if (env == NULL) {
        return 0;
    }
    (*env)->CallStaticVoidMethod(env, media_cls, media_set_mid, (jint)id, (jdouble)volume, (jboolean)(loop != 0));
    return media_called(env, attached);
}

int salam_host_media_info(int id, double *out)
{
    return media_info(id, out);
}

int salam_host_media_read(int id, unsigned char *out, int cap, double *info)
{
    return media_read(id, out, cap, info);
}

JNIEXPORT void JNICALL Java_ir_salamlang_host_Media_nativeLoaded(JNIEnv *env, jclass cls, jint id, jdouble duration, jint w, jint h)
{
    (void)env;
    (void)cls;
    if (media_loaded(id, duration, w, h)) {
        salam_host_device_changed(MEDIA_EV_STATE);
    }
}

JNIEXPORT void JNICALL Java_ir_salamlang_host_Media_nativeNews(JNIEnv *env, jclass cls, jint id, jint what, jdouble time)
{
    (void)env;
    (void)cls;
    if (media_news(id, what, time)) {
        salam_host_device_changed(MEDIA_EV_STATE);
    }
}

JNIEXPORT void JNICALL Java_ir_salamlang_host_Media_nativePicture(JNIEnv *env, jclass cls, jint id, jobject pixels, jint w, jint h)
{
    const unsigned char *p = (const unsigned char *)(*env)->GetDirectBufferAddress(env, pixels);
    (void)cls;
    if (p == NULL || w <= 0 || h <= 0 || (jlong)w * h * 4 > (*env)->GetDirectBufferCapacity(env, pixels)) {
        return;
    }
    if (media_show(id, w, h, MEDIA_RGBA, 0, p, (size_t)w * 4, NULL, 0)) {
        salam_host_device_changed(MEDIA_EV_FRAME);
    }
}
