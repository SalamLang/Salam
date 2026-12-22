/* authsession: a sign-in page in a Custom Tab and the redirect back to the app (AuthSession.kt). See docs/design/DEVICE_APIS.md. */
static jclass authsession_cls;
static jmethodID authsession_supported_mid;
static jmethodID authsession_start_mid;
static jmethodID authsession_status_mid;
static jmethodID authsession_result_mid;
static jmethodID authsession_error_mid;
static jmethodID authsession_cancel_mid;

#define AUTHSESSION_STR "Ljava/lang/String;"

static JNIEnv *authsession_env(int *attached)
{
    JNIEnv *env = salam_jni_env(attached);
    if (env == NULL) {
        return NULL;
    }
    if (authsession_cls == NULL) {
        jclass cls = salam_jni_class(env, "ir.salamlang.host.AuthSession");
        if (cls != NULL) {
            authsession_supported_mid = (*env)->GetStaticMethodID(env, cls, "supported", "()Z");
            authsession_start_mid =
                (*env)->GetStaticMethodID(env, cls, "start", "(" AUTHSESSION_STR AUTHSESSION_STR "Z)Z");
            authsession_status_mid = (*env)->GetStaticMethodID(env, cls, "status", "()I");
            authsession_result_mid = (*env)->GetStaticMethodID(env, cls, "result", "()" AUTHSESSION_STR);
            authsession_error_mid = (*env)->GetStaticMethodID(env, cls, "error", "()" AUTHSESSION_STR);
            authsession_cancel_mid = (*env)->GetStaticMethodID(env, cls, "cancel", "()V");
            if ((*env)->ExceptionCheck(env)) {
                (*env)->ExceptionClear(env);
            } else {
                authsession_cls = cls;
            }
        }
    }
    if (authsession_cls == NULL) {
        salam_jni_done(*attached);
        return NULL;
    }
    return env;
}

static int authsession_failed(JNIEnv *env)
{
    if ((*env)->ExceptionCheck(env)) {
        (*env)->ExceptionClear(env);
        return 1;
    }
    return 0;
}

int salam_host_authsession_supported(void)
{
    int attached;
    JNIEnv *env = authsession_env(&attached);
    if (env == NULL) {
        return 0;
    }
    jboolean r = (*env)->CallStaticBooleanMethod(env, authsession_cls, authsession_supported_mid);
    if (authsession_failed(env)) {
        r = JNI_FALSE;
    }
    salam_jni_done(attached);
    return r ? 1 : 0;
}

int salam_host_authsession_start(const char *url, const char *callback, int ephemeral)
{
    int attached;
    jboolean r = JNI_FALSE;
    JNIEnv *env = authsession_env(&attached);
    if (env == NULL) {
        return 0;
    }
    jstring ju = salam_jni_str(env, url != NULL ? url : "");
    jstring jc = ju != NULL ? salam_jni_str(env, callback != NULL ? callback : "") : NULL;
    if (jc != NULL) {
        r = (*env)->CallStaticBooleanMethod(env, authsession_cls, authsession_start_mid, ju, jc,
                                            ephemeral ? JNI_TRUE : JNI_FALSE);
    }
    if (authsession_failed(env)) {
        r = JNI_FALSE;
    }
    if (jc != NULL) {
        (*env)->DeleteLocalRef(env, jc);
    }
    if (ju != NULL) {
        (*env)->DeleteLocalRef(env, ju);
    }
    salam_jni_done(attached);
    return r ? 1 : 0;
}

int salam_host_authsession_status(void)
{
    int attached;
    JNIEnv *env = authsession_env(&attached);
    if (env == NULL) {
        return 0;
    }
    jint r = (*env)->CallStaticIntMethod(env, authsession_cls, authsession_status_mid);
    if (authsession_failed(env)) {
        r = 0;
    }
    salam_jni_done(attached);
    return (int)r;
}

/* The two texts below are static buffers, valid until the next call of the same function. */
static const char *authsession_text(jmethodID mid, char **copy)
{
    int attached;
    free(*copy);
    *copy = NULL;
    JNIEnv *env = authsession_env(&attached);
    if (env == NULL) {
        return "";
    }
    jstring s = (jstring)(*env)->CallStaticObjectMethod(env, authsession_cls, mid);
    if (!authsession_failed(env) && s != NULL) {
        *copy = salam_jni_utf8(env, s);
        (*env)->DeleteLocalRef(env, s);
    }
    salam_jni_done(attached);
    return *copy != NULL ? *copy : "";
}

const char *salam_host_authsession_result(void)
{
    static char *copy;
    return authsession_text(authsession_result_mid, &copy);
}

const char *salam_host_authsession_error(void)
{
    static char *copy;
    return authsession_text(authsession_error_mid, &copy);
}

void salam_host_authsession_cancel(void)
{
    int attached;
    JNIEnv *env = authsession_env(&attached);
    if (env == NULL) {
        return;
    }
    (*env)->CallStaticVoidMethod(env, authsession_cls, authsession_cancel_mid);
    authsession_failed(env);
    salam_jni_done(attached);
}
