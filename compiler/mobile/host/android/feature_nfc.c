/* nfc: NDEF tags through reader mode (Nfc.kt). Messages cross as hex. See docs/design/DEVICE_APIS.md. */
static jclass nfc_cls;
static jmethodID nfc_status_mid;
static jmethodID nfc_settings_mid;
static jmethodID nfc_start_mid;
static jmethodID nfc_stop_mid;
static jmethodID nfc_state_mid;
static jmethodID nfc_tag_mid;
static jmethodID nfc_write_mid;
static jmethodID nfc_write_state_mid;
static jmethodID nfc_start_raw_mid;
static jmethodID nfc_transceive_mid;
static jmethodID nfc_response_mid;

static JNIEnv *nfc_env(int *attached)
{
    JNIEnv *env = salam_jni_env(attached);
    if (env == NULL) {
        return NULL;
    }
    if (nfc_cls == NULL) {
        jclass cls = salam_jni_class(env, "ir.salamlang.host.Nfc");
        if (cls != NULL) {
            nfc_status_mid = (*env)->GetStaticMethodID(env, cls, "status", "()I");
            nfc_settings_mid = (*env)->GetStaticMethodID(env, cls, "settings", "()Z");
            nfc_start_mid = (*env)->GetStaticMethodID(env, cls, "start", "()Z");
            nfc_stop_mid = (*env)->GetStaticMethodID(env, cls, "stop", "()Z");
            nfc_state_mid = (*env)->GetStaticMethodID(env, cls, "state", "()I");
            nfc_tag_mid = (*env)->GetStaticMethodID(env, cls, "tag", "()Ljava/lang/String;");
            nfc_write_mid = (*env)->GetStaticMethodID(env, cls, "write", "(Ljava/lang/String;)Z");
            nfc_write_state_mid = (*env)->GetStaticMethodID(env, cls, "writeState", "()I");
            nfc_start_raw_mid = (*env)->GetStaticMethodID(env, cls, "startRaw", "()Z");
            nfc_transceive_mid = (*env)->GetStaticMethodID(env, cls, "transceive", "(Ljava/lang/String;)Z");
            nfc_response_mid = (*env)->GetStaticMethodID(env, cls, "response", "()Ljava/lang/String;");
            if ((*env)->ExceptionCheck(env)) {
                (*env)->ExceptionClear(env);
            } else {
                nfc_cls = cls;
            }
        }
    }
    if (nfc_cls == NULL) {
        salam_jni_done(*attached);
        return NULL;
    }
    return env;
}

static int nfc_failed(JNIEnv *env)
{
    if ((*env)->ExceptionCheck(env)) {
        (*env)->ExceptionClear(env);
        return 1;
    }
    return 0;
}

static int nfc_int(jmethodID *mid)
{
    int attached;
    JNIEnv *env = nfc_env(&attached);
    if (env == NULL) {
        return 0;
    }
    jint r = (*env)->CallStaticIntMethod(env, nfc_cls, *mid);
    if (nfc_failed(env)) {
        r = 0;
    }
    salam_jni_done(attached);
    return (int)r;
}

static int nfc_bool(jmethodID *mid)
{
    int attached;
    JNIEnv *env = nfc_env(&attached);
    if (env == NULL) {
        return 0;
    }
    jboolean r = (*env)->CallStaticBooleanMethod(env, nfc_cls, *mid);
    if (nfc_failed(env)) {
        r = JNI_FALSE;
    }
    salam_jni_done(attached);
    return r ? 1 : 0;
}

int salam_host_nfc_status(void)
{
    return nfc_int(&nfc_status_mid);
}

int salam_host_nfc_settings(void)
{
    return nfc_bool(&nfc_settings_mid);
}

int salam_host_nfc_start(const char *message)
{
    (void)message;
    return nfc_bool(&nfc_start_mid);
}

int salam_host_nfc_stop(void)
{
    return nfc_bool(&nfc_stop_mid);
}

int salam_host_nfc_state(void)
{
    return nfc_int(&nfc_state_mid);
}

int salam_host_nfc_write_state(void)
{
    return nfc_int(&nfc_write_state_mid);
}

/* Static buffer, valid until the next call. */
const char *salam_host_nfc_tag(void)
{
    static char *copy;
    int attached;
    JNIEnv *env = nfc_env(&attached);
    free(copy);
    copy = NULL;
    if (env == NULL) {
        return "";
    }
    jstring s = (jstring)(*env)->CallStaticObjectMethod(env, nfc_cls, nfc_tag_mid);
    if (!nfc_failed(env) && s != NULL) {
        copy = salam_jni_utf8(env, s);
        (*env)->DeleteLocalRef(env, s);
    }
    salam_jni_done(attached);
    return copy != NULL ? copy : "";
}

int salam_host_nfc_write(const char *hex)
{
    int attached;
    jboolean r = JNI_FALSE;
    JNIEnv *env = nfc_env(&attached);
    if (env == NULL) {
        return 0;
    }
    jstring jh = salam_jni_str(env, hex);
    if (jh != NULL) {
        r = (*env)->CallStaticBooleanMethod(env, nfc_cls, nfc_write_mid, jh);
    }
    if (nfc_failed(env)) {
        r = JNI_FALSE;
    }
    (*env)->DeleteLocalRef(env, jh);
    salam_jni_done(attached);
    return r ? 1 : 0;
}

int salam_host_nfc_start_raw(const char *message)
{
    (void)message;
    return nfc_bool(&nfc_start_raw_mid);
}

/* Static buffer, valid until the next call. */
const char *salam_host_nfc_response(void)
{
    static char *copy;
    int attached;
    JNIEnv *env = nfc_env(&attached);
    free(copy);
    copy = NULL;
    if (env == NULL) {
        return "";
    }
    jstring s = (jstring)(*env)->CallStaticObjectMethod(env, nfc_cls, nfc_response_mid);
    if (!nfc_failed(env) && s != NULL) {
        copy = salam_jni_utf8(env, s);
        (*env)->DeleteLocalRef(env, s);
    }
    salam_jni_done(attached);
    return copy != NULL ? copy : "";
}

int salam_host_nfc_transceive(const char *hex)
{
    int attached;
    jboolean r = JNI_FALSE;
    JNIEnv *env = nfc_env(&attached);
    if (env == NULL) {
        return 0;
    }
    jstring jh = salam_jni_str(env, hex);
    if (jh != NULL) {
        r = (*env)->CallStaticBooleanMethod(env, nfc_cls, nfc_transceive_mid, jh);
    }
    if (nfc_failed(env)) {
        r = JNI_FALSE;
    }
    (*env)->DeleteLocalRef(env, jh);
    salam_jni_done(attached);
    return r ? 1 : 0;
}
