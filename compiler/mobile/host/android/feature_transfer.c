/* transfer: background downloads kept by the system DownloadManager (Transfer.kt). See docs/design/DEVICE_APIS.md. */
static jclass transfer_cls;
static jmethodID transfer_supported_mid;
static jmethodID transfer_can_pause_mid;
static jmethodID transfer_download_mid;
static jmethodID transfer_upload_mid;
static jmethodID transfer_pause_mid;
static jmethodID transfer_resume_mid;
static jmethodID transfer_cancel_mid;
static jmethodID transfer_forget_mid;
static jmethodID transfer_get_mid;
static jmethodID transfer_list_mid;

#define TRANSFER_STR "Ljava/lang/String;"

static JNIEnv *transfer_env(int *attached)
{
    JNIEnv *env = salam_jni_env(attached);
    if (env == NULL) {
        return NULL;
    }
    if (transfer_cls == NULL) {
        jclass cls = salam_jni_class(env, "ir.salamlang.host.Transfer");
        if (cls != NULL) {
            transfer_supported_mid = (*env)->GetStaticMethodID(env, cls, "supported", "()Z");
            transfer_can_pause_mid = (*env)->GetStaticMethodID(env, cls, "canPause", "()Z");
            transfer_download_mid = (*env)->GetStaticMethodID(
                env, cls, "download", "(" TRANSFER_STR TRANSFER_STR TRANSFER_STR TRANSFER_STR "ZZ)" TRANSFER_STR);
            transfer_upload_mid = (*env)->GetStaticMethodID(
                env, cls, "upload", "(" TRANSFER_STR TRANSFER_STR TRANSFER_STR TRANSFER_STR TRANSFER_STR "ZZZ)" TRANSFER_STR);
            transfer_pause_mid = (*env)->GetStaticMethodID(env, cls, "pause", "(" TRANSFER_STR ")Z");
            transfer_resume_mid = (*env)->GetStaticMethodID(env, cls, "resume", "(" TRANSFER_STR ")Z");
            transfer_cancel_mid = (*env)->GetStaticMethodID(env, cls, "cancel", "(" TRANSFER_STR ")Z");
            transfer_forget_mid = (*env)->GetStaticMethodID(env, cls, "forget", "(" TRANSFER_STR ")Z");
            transfer_get_mid = (*env)->GetStaticMethodID(env, cls, "get", "(" TRANSFER_STR ")" TRANSFER_STR);
            transfer_list_mid = (*env)->GetStaticMethodID(env, cls, "list", "()" TRANSFER_STR);
            if ((*env)->ExceptionCheck(env)) {
                (*env)->ExceptionClear(env);
            } else {
                transfer_cls = cls;
            }
        }
    }
    if (transfer_cls == NULL) {
        salam_jni_done(*attached);
        return NULL;
    }
    return env;
}

static int transfer_failed(JNIEnv *env)
{
    if ((*env)->ExceptionCheck(env)) {
        (*env)->ExceptionClear(env);
        return 1;
    }
    return 0;
}

static int transfer_bool(jmethodID *mid)
{
    int attached;
    JNIEnv *env = transfer_env(&attached);
    if (env == NULL) {
        return 0;
    }
    jboolean r = (*env)->CallStaticBooleanMethod(env, transfer_cls, *mid);
    if (transfer_failed(env)) {
        r = JNI_FALSE;
    }
    salam_jni_done(attached);
    return r ? 1 : 0;
}

static int transfer_bool_id(jmethodID *mid, const char *id)
{
    int attached;
    jboolean r = JNI_FALSE;
    JNIEnv *env = transfer_env(&attached);
    if (env == NULL) {
        return 0;
    }
    jstring jid = salam_jni_str(env, id != NULL ? id : "");
    if (jid != NULL) {
        r = (*env)->CallStaticBooleanMethod(env, transfer_cls, *mid, jid);
    }
    if (transfer_failed(env)) {
        r = JNI_FALSE;
    }
    (*env)->DeleteLocalRef(env, jid);
    salam_jni_done(attached);
    return r ? 1 : 0;
}

/* Keeps the text in *copy, valid until the next call with the same copy. */
static const char *transfer_keep(JNIEnv *env, jstring s, char **copy)
{
    if (!transfer_failed(env) && s != NULL) {
        *copy = salam_jni_utf8(env, s);
        (*env)->DeleteLocalRef(env, s);
    }
    return *copy != NULL ? *copy : "";
}

int salam_host_transfer_supported(void)
{
    return transfer_bool(&transfer_supported_mid);
}

int salam_host_transfer_can_pause(void)
{
    return transfer_bool(&transfer_can_pause_mid);
}

/* The texts below are static buffers, valid until the next call of the same function. */
const char *salam_host_transfer_download(const char *url, const char *path, const char *headers, const char *title,
                                         int wifi, int charging)
{
    static char *copy;
    int attached;
    free(copy);
    copy = NULL;
    JNIEnv *env = transfer_env(&attached);
    if (env == NULL) {
        return "";
    }
    jstring ju = salam_jni_str(env, url != NULL ? url : "");
    jstring jp = ju != NULL ? salam_jni_str(env, path != NULL ? path : "") : NULL;
    jstring jh = jp != NULL ? salam_jni_str(env, headers != NULL ? headers : "") : NULL;
    jstring jt = jh != NULL ? salam_jni_str(env, title != NULL ? title : "") : NULL;
    jstring s = NULL;
    if (jt != NULL) {
        s = (jstring)(*env)->CallStaticObjectMethod(env, transfer_cls, transfer_download_mid, ju, jp, jh, jt,
                                                    wifi ? JNI_TRUE : JNI_FALSE, charging ? JNI_TRUE : JNI_FALSE);
    }
    const char *r = transfer_keep(env, s, &copy);
    (*env)->DeleteLocalRef(env, ju);
    (*env)->DeleteLocalRef(env, jp);
    (*env)->DeleteLocalRef(env, jh);
    (*env)->DeleteLocalRef(env, jt);
    salam_jni_done(attached);
    return r;
}

const char *salam_host_transfer_upload(const char *path, const char *url, const char *headers, const char *title,
                                       const char *method, int wifi, int charging, int resumable)
{
    static char *copy;
    int attached;
    free(copy);
    copy = NULL;
    JNIEnv *env = transfer_env(&attached);
    if (env == NULL) {
        return "";
    }
    jstring jp = salam_jni_str(env, path != NULL ? path : "");
    jstring ju = jp != NULL ? salam_jni_str(env, url != NULL ? url : "") : NULL;
    jstring jh = ju != NULL ? salam_jni_str(env, headers != NULL ? headers : "") : NULL;
    jstring jt = jh != NULL ? salam_jni_str(env, title != NULL ? title : "") : NULL;
    jstring jm = jt != NULL ? salam_jni_str(env, method != NULL ? method : "") : NULL;
    jstring s = NULL;
    if (jm != NULL) {
        s = (jstring)(*env)->CallStaticObjectMethod(env, transfer_cls, transfer_upload_mid, jp, ju, jh, jt, jm,
                                                    wifi ? JNI_TRUE : JNI_FALSE, charging ? JNI_TRUE : JNI_FALSE,
                                                    resumable ? JNI_TRUE : JNI_FALSE);
    }
    const char *r = transfer_keep(env, s, &copy);
    (*env)->DeleteLocalRef(env, jp);
    (*env)->DeleteLocalRef(env, ju);
    (*env)->DeleteLocalRef(env, jh);
    (*env)->DeleteLocalRef(env, jt);
    (*env)->DeleteLocalRef(env, jm);
    salam_jni_done(attached);
    return r;
}

int salam_host_transfer_pause(const char *id)
{
    return transfer_bool_id(&transfer_pause_mid, id);
}

int salam_host_transfer_resume(const char *id)
{
    return transfer_bool_id(&transfer_resume_mid, id);
}

int salam_host_transfer_cancel(const char *id)
{
    return transfer_bool_id(&transfer_cancel_mid, id);
}

int salam_host_transfer_forget(const char *id)
{
    return transfer_bool_id(&transfer_forget_mid, id);
}

const char *salam_host_transfer_get(const char *id)
{
    static char *copy;
    int attached;
    free(copy);
    copy = NULL;
    JNIEnv *env = transfer_env(&attached);
    if (env == NULL) {
        return "";
    }
    jstring jid = salam_jni_str(env, id != NULL ? id : "");
    jstring s = NULL;
    if (jid != NULL) {
        s = (jstring)(*env)->CallStaticObjectMethod(env, transfer_cls, transfer_get_mid, jid);
    }
    const char *r = transfer_keep(env, s, &copy);
    (*env)->DeleteLocalRef(env, jid);
    salam_jni_done(attached);
    return r;
}

const char *salam_host_transfer_list(void)
{
    static char *copy;
    int attached;
    free(copy);
    copy = NULL;
    JNIEnv *env = transfer_env(&attached);
    if (env == NULL) {
        return "";
    }
    jstring s = (jstring)(*env)->CallStaticObjectMethod(env, transfer_cls, transfer_list_mid);
    const char *r = transfer_keep(env, s, &copy);
    salam_jni_done(attached);
    return r;
}
