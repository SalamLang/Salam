/* keystore: signing keys kept by Android (Keystore.kt). A private key never reaches this side. See docs/design/DEVICE_APIS.md. */
static jclass keystore_cls;
static jmethodID keystore_supported_mid;
static jmethodID keystore_level_mid;
static jmethodID keystore_can_confirm_mid;
static jmethodID keystore_create_mid;
static jmethodID keystore_create_state_mid;
static jmethodID keystore_sign_mid;
static jmethodID keystore_sign_state_mid;
static jmethodID keystore_signature_mid;
static jmethodID keystore_info_mid;
static jmethodID keystore_list_mid;
static jmethodID keystore_delete_mid;

#define KEYSTORE_STR "Ljava/lang/String;"

static JNIEnv *keystore_env(int *attached)
{
    JNIEnv *env = salam_jni_env(attached);
    if (env == NULL) {
        return NULL;
    }
    if (keystore_cls == NULL) {
        jclass cls = salam_jni_class(env, "ir.salamlang.host.Keystore");
        if (cls != NULL) {
            keystore_supported_mid = (*env)->GetStaticMethodID(env, cls, "supported", "()Z");
            keystore_level_mid = (*env)->GetStaticMethodID(env, cls, "level", "()I");
            keystore_can_confirm_mid = (*env)->GetStaticMethodID(env, cls, "canConfirm", "()Z");
            keystore_create_mid = (*env)->GetStaticMethodID(env, cls, "create", "(" KEYSTORE_STR "ZZ)Z");
            keystore_create_state_mid = (*env)->GetStaticMethodID(env, cls, "createState", "()I");
            keystore_sign_mid = (*env)->GetStaticMethodID(env, cls, "sign", "(" KEYSTORE_STR KEYSTORE_STR KEYSTORE_STR ")Z");
            keystore_sign_state_mid = (*env)->GetStaticMethodID(env, cls, "signState", "()I");
            keystore_signature_mid = (*env)->GetStaticMethodID(env, cls, "signature", "()" KEYSTORE_STR);
            keystore_info_mid = (*env)->GetStaticMethodID(env, cls, "info", "(" KEYSTORE_STR ")" KEYSTORE_STR);
            keystore_list_mid = (*env)->GetStaticMethodID(env, cls, "list", "()" KEYSTORE_STR);
            keystore_delete_mid = (*env)->GetStaticMethodID(env, cls, "delete", "(" KEYSTORE_STR ")Z");
            if ((*env)->ExceptionCheck(env)) {
                (*env)->ExceptionClear(env);
            } else {
                keystore_cls = cls;
            }
        }
    }
    if (keystore_cls == NULL) {
        salam_jni_done(*attached);
        return NULL;
    }
    return env;
}

static int keystore_failed(JNIEnv *env)
{
    if ((*env)->ExceptionCheck(env)) {
        (*env)->ExceptionClear(env);
        return 1;
    }
    return 0;
}

static int keystore_int(jmethodID *mid)
{
    int attached;
    JNIEnv *env = keystore_env(&attached);
    if (env == NULL) {
        return 0;
    }
    jint r = (*env)->CallStaticIntMethod(env, keystore_cls, *mid);
    if (keystore_failed(env)) {
        r = 0;
    }
    salam_jni_done(attached);
    return (int)r;
}

static int keystore_bool(jmethodID *mid)
{
    int attached;
    JNIEnv *env = keystore_env(&attached);
    if (env == NULL) {
        return 0;
    }
    jboolean r = (*env)->CallStaticBooleanMethod(env, keystore_cls, *mid);
    if (keystore_failed(env)) {
        r = JNI_FALSE;
    }
    salam_jni_done(attached);
    return r ? 1 : 0;
}

/* Keeps the text in *copy, valid until the next call with the same copy. */
static const char *keystore_text(jmethodID *mid, const char *name, char **copy)
{
    int attached;
    JNIEnv *env = keystore_env(&attached);
    free(*copy);
    *copy = NULL;
    if (env == NULL) {
        return "";
    }
    jstring arg = name != NULL ? salam_jni_str(env, name) : NULL;
    jstring s = NULL;
    if (name == NULL) {
        s = (jstring)(*env)->CallStaticObjectMethod(env, keystore_cls, *mid);
    } else if (arg != NULL) {
        s = (jstring)(*env)->CallStaticObjectMethod(env, keystore_cls, *mid, arg);
    }
    if (!keystore_failed(env) && s != NULL) {
        *copy = salam_jni_utf8(env, s);
        (*env)->DeleteLocalRef(env, s);
    }
    (*env)->DeleteLocalRef(env, arg);
    salam_jni_done(attached);
    return *copy != NULL ? *copy : "";
}

int salam_host_keystore_supported(void)
{
    return keystore_bool(&keystore_supported_mid);
}

int salam_host_keystore_level(void)
{
    return keystore_int(&keystore_level_mid);
}

int salam_host_keystore_can_confirm(void)
{
    return keystore_bool(&keystore_can_confirm_mid);
}

int salam_host_keystore_create(const char *name, int software, int confirm)
{
    int attached;
    jboolean r = JNI_FALSE;
    JNIEnv *env = keystore_env(&attached);
    if (env == NULL) {
        return 0;
    }
    jstring jn = salam_jni_str(env, name);
    if (jn != NULL) {
        r = (*env)->CallStaticBooleanMethod(env, keystore_cls, keystore_create_mid, jn, software ? JNI_TRUE : JNI_FALSE,
                                            confirm ? JNI_TRUE : JNI_FALSE);
    }
    if (keystore_failed(env)) {
        r = JNI_FALSE;
    }
    (*env)->DeleteLocalRef(env, jn);
    salam_jni_done(attached);
    return r ? 1 : 0;
}

int salam_host_keystore_create_state(void)
{
    return keystore_int(&keystore_create_state_mid);
}

int salam_host_keystore_sign(const char *name, const char *message, const char *reason)
{
    int attached;
    jboolean r = JNI_FALSE;
    JNIEnv *env = keystore_env(&attached);
    if (env == NULL) {
        return 0;
    }
    jstring jn = salam_jni_str(env, name);
    jstring jm = jn != NULL ? salam_jni_str(env, message) : NULL;
    jstring jr = jm != NULL ? salam_jni_str(env, reason) : NULL;
    if (jr != NULL) {
        r = (*env)->CallStaticBooleanMethod(env, keystore_cls, keystore_sign_mid, jn, jm, jr);
    }
    if (keystore_failed(env)) {
        r = JNI_FALSE;
    }
    (*env)->DeleteLocalRef(env, jn);
    (*env)->DeleteLocalRef(env, jm);
    (*env)->DeleteLocalRef(env, jr);
    salam_jni_done(attached);
    return r ? 1 : 0;
}

int salam_host_keystore_sign_state(void)
{
    return keystore_int(&keystore_sign_state_mid);
}

/* The texts below are static buffers, valid until the next call of the same function. */
const char *salam_host_keystore_signature(void)
{
    static char *copy;
    return keystore_text(&keystore_signature_mid, NULL, &copy);
}

const char *salam_host_keystore_info(const char *name)
{
    static char *copy;
    return keystore_text(&keystore_info_mid, name != NULL ? name : "", &copy);
}

const char *salam_host_keystore_list(void)
{
    static char *copy;
    return keystore_text(&keystore_list_mid, NULL, &copy);
}

int salam_host_keystore_delete(const char *name)
{
    int attached;
    jboolean r = JNI_FALSE;
    JNIEnv *env = keystore_env(&attached);
    if (env == NULL) {
        return 0;
    }
    jstring jn = salam_jni_str(env, name);
    if (jn != NULL) {
        r = (*env)->CallStaticBooleanMethod(env, keystore_cls, keystore_delete_mid, jn);
    }
    if (keystore_failed(env)) {
        r = JNI_FALSE;
    }
    (*env)->DeleteLocalRef(env, jn);
    salam_jni_done(attached);
    return r ? 1 : 0;
}
