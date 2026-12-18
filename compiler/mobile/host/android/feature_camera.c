/* camera: live frames through Camera2 (Camera.kt). See docs/design/DEVICE_APIS.md. */
#include "../common/camera_frames.h"

static jclass camera_cls;
static jmethodID camera_supported_mid;
static jmethodID camera_list_mid;
static jmethodID camera_open_mid;
static jmethodID camera_close_mid;
static jmethodID camera_torch_mid;

static JNIEnv *camera_env(int *attached)
{
    JNIEnv *env = salam_jni_env(attached);
    if (env == NULL) {
        return NULL;
    }
    if (camera_cls == NULL) {
        camera_cls = salam_jni_class(env, "ir.salamlang.host.Camera");
        if (camera_cls != NULL) {
            camera_supported_mid = (*env)->GetStaticMethodID(env, camera_cls, "supported", "()Z");
            camera_list_mid = (*env)->GetStaticMethodID(env, camera_cls, "list", "()Ljava/lang/String;");
            camera_open_mid = (*env)->GetStaticMethodID(env, camera_cls, "open", "(IIII)Z");
            camera_close_mid = (*env)->GetStaticMethodID(env, camera_cls, "close", "()V");
            camera_torch_mid = (*env)->GetStaticMethodID(env, camera_cls, "torch", "(Z)Z");
            if ((*env)->ExceptionCheck(env)) {
                (*env)->ExceptionClear(env);
            }
        }
    }
    if (camera_cls == NULL) {
        salam_jni_done(*attached);
        return NULL;
    }
    return env;
}

static int camera_call_bool(jmethodID mid, int a, int b, int c, int d, int with_args)
{
    int attached;
    jboolean r = JNI_FALSE;
    JNIEnv *env = camera_env(&attached);
    if (env == NULL || mid == NULL) {
        if (env != NULL) {
            salam_jni_done(attached);
        }
        return 0;
    }
    if (with_args == 4) {
        r = (*env)->CallStaticBooleanMethod(env, camera_cls, mid, (jint)a, (jint)b, (jint)c, (jint)d);
    } else if (with_args == 1) {
        r = (*env)->CallStaticBooleanMethod(env, camera_cls, mid, (jboolean)(a != 0));
    } else {
        r = (*env)->CallStaticBooleanMethod(env, camera_cls, mid);
    }
    if ((*env)->ExceptionCheck(env)) {
        (*env)->ExceptionClear(env);
        r = JNI_FALSE;
    }
    salam_jni_done(attached);
    return r ? 1 : 0;
}

int salam_host_camera_supported(void)
{
    return camera_call_bool(camera_supported_mid, 0, 0, 0, 0, 0);
}

/* Static buffer, valid until the next call. */
const char *salam_host_camera_list(void)
{
    static char *copy;
    int attached;
    JNIEnv *env = camera_env(&attached);
    free(copy);
    copy = NULL;
    if (env == NULL) {
        return "";
    }
    if (camera_list_mid != NULL) {
        jstring s = (jstring)(*env)->CallStaticObjectMethod(env, camera_cls, camera_list_mid);
        if ((*env)->ExceptionCheck(env)) {
            (*env)->ExceptionClear(env);
            s = NULL;
        }
        if (s != NULL) {
            copy = salam_jni_utf8(env, s);
            (*env)->DeleteLocalRef(env, s);
        }
    }
    salam_jni_done(attached);
    return copy != NULL ? copy : "";
}

int salam_host_camera_open(int facing, int width, int height, int fps)
{
    int ok;
    /* Camera.open reports STARTING, which lets frames in, once the old session is closed. */
    camera_forget();
    camera_set_state(1);
    ok = camera_call_bool(camera_open_mid, facing, width, height, fps, 4);
    if (!ok) {
        camera_set_live(0);
        if (camera_get_state() == 1) {
            camera_set_state(4);
        }
    }
    return ok;
}

int salam_host_camera_close(void)
{
    int attached;
    JNIEnv *env = camera_env(&attached);
    if (env != NULL) {
        if (camera_close_mid != NULL) {
            (*env)->CallStaticVoidMethod(env, camera_cls, camera_close_mid);
            if ((*env)->ExceptionCheck(env)) {
                (*env)->ExceptionClear(env);
            }
        }
        salam_jni_done(attached);
    }
    camera_forget();
    camera_set_state(0);
    return 1;
}

int salam_host_camera_state(void)
{
    return camera_get_state();
}

int salam_host_camera_torch(int on)
{
    return camera_call_bool(camera_torch_mid, on, 0, 0, 0, 1);
}

double salam_host_camera_seq(void)
{
    return camera_newest();
}

int salam_host_camera_read(unsigned char *out, int cap, int format, double *info)
{
    return camera_read(out, cap, format, info);
}

JNIEXPORT void JNICALL Java_ir_salamlang_host_Camera_nativeState(JNIEnv *env, jclass cls, jint state)
{
    (void)env;
    (void)cls;
    camera_set_live(state == 1 || state == 2);
    camera_set_state(state);
    salam_host_device_changed(CAMERA_EV_STATE);
}

/* Copies one YUV_420_888 image (any row and pixel stride) into compact NV12. */
JNIEXPORT void JNICALL Java_ir_salamlang_host_Camera_nativeFrame(JNIEnv *env, jclass cls, jobject yb, jobject ub, jobject vb,
    jint y_row, jint uv_row, jint uv_pixel, jint w, jint h, jint rotation, jlong timestamp)
{
    const unsigned char *y = (const unsigned char *)(*env)->GetDirectBufferAddress(env, yb);
    const unsigned char *u = (const unsigned char *)(*env)->GetDirectBufferAddress(env, ub);
    const unsigned char *v = (const unsigned char *)(*env)->GetDirectBufferAddress(env, vb);
    jlong ycap = (*env)->GetDirectBufferCapacity(env, yb);
    jlong ucap = (*env)->GetDirectBufferCapacity(env, ub);
    jlong vcap = (*env)->GetDirectBufferCapacity(env, vb);
    unsigned char *dst;
    unsigned char *uv;
    int cw = (w + 1) / 2;
    int ch = (h + 1) / 2;
    int i, j;
    (void)cls;
    if (y == NULL || u == NULL || v == NULL || y_row < w || uv_pixel < 1 || uv_row < 1) {
        return;
    }
    if ((jlong)(h - 1) * y_row + w > ycap) {
        return;
    }
    if ((jlong)(ch - 1) * uv_row + (jlong)(cw - 1) * uv_pixel >= ucap ||
        (jlong)(ch - 1) * uv_row + (jlong)(cw - 1) * uv_pixel >= vcap) {
        return;
    }
    dst = camera_begin(w, h);
    if (dst == NULL) {
        return;
    }
    for (j = 0; j < h; j++) {
        memcpy(dst + (size_t)j * (size_t)w, y + (size_t)j * (size_t)y_row, (size_t)w);
    }
    uv = dst + (size_t)w * (size_t)h;
    for (j = 0; j < ch; j++) {
        const unsigned char *ur = u + (size_t)j * (size_t)uv_row;
        const unsigned char *vr = v + (size_t)j * (size_t)uv_row;
        unsigned char *o = uv + (size_t)j * (size_t)cw * 2;
        for (i = 0; i < cw; i++) {
            o[2 * i] = ur[(size_t)i * (size_t)uv_pixel];
            o[2 * i + 1] = vr[(size_t)i * (size_t)uv_pixel];
        }
    }
    if (camera_commit(rotation, (double)timestamp)) {
        salam_host_device_changed(CAMERA_EV_FRAME);
    }
}
