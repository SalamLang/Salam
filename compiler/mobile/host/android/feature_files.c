/* files: document and media pickers, saving to a document or the gallery (Files.kt). See docs/design/DEVICE_APIS.md. */
static jclass files_cls;
static jmethodID files_open_mid;
static jmethodID files_pick_state_mid;
static jmethodID files_picked_mid;
static jmethodID files_save_mid;
static jmethodID files_gallery_mid;
static jmethodID files_save_state_mid;
static jmethodID files_cancel_mid;
static jmethodID files_clear_mid;

static JNIEnv *files_env(int *attached)
{
    JNIEnv *env = salam_jni_env(attached);
    if (env == NULL) {
        return NULL;
    }
    if (files_cls == NULL) {
        jclass cls = salam_jni_class(env, "ir.salamlang.host.Files");
        if (cls != NULL) {
            files_open_mid = (*env)->GetStaticMethodID(env, cls, "open", "(Ljava/lang/String;ZZ)Z");
            files_pick_state_mid = (*env)->GetStaticMethodID(env, cls, "pickState", "()I");
            files_picked_mid = (*env)->GetStaticMethodID(env, cls, "picked", "()Ljava/lang/String;");
            files_save_mid = (*env)->GetStaticMethodID(env, cls, "save", "(Ljava/lang/String;Ljava/lang/String;Ljava/lang/String;)Z");
            files_gallery_mid = (*env)->GetStaticMethodID(env, cls, "gallery", "(Ljava/lang/String;Ljava/lang/String;Ljava/lang/String;)Z");
            files_save_state_mid = (*env)->GetStaticMethodID(env, cls, "saveState", "()I");
            files_cancel_mid = (*env)->GetStaticMethodID(env, cls, "cancel", "()V");
            files_clear_mid = (*env)->GetStaticMethodID(env, cls, "clear", "()V");
            if ((*env)->ExceptionCheck(env)) {
                (*env)->ExceptionClear(env);
            } else {
                files_cls = cls;
            }
        }
    }
    if (files_cls == NULL) {
        salam_jni_done(*attached);
        return NULL;
    }
    return env;
}

static int files_failed(JNIEnv *env)
{
    if ((*env)->ExceptionCheck(env)) {
        (*env)->ExceptionClear(env);
        return 1;
    }
    return 0;
}

static int files_int(int save)
{
    int attached;
    JNIEnv *env = files_env(&attached);
    if (env == NULL) {
        return 0;
    }
    jint r = (*env)->CallStaticIntMethod(env, files_cls, save ? files_save_state_mid : files_pick_state_mid);
    if (files_failed(env)) {
        r = 0;
    }
    salam_jni_done(attached);
    return (int)r;
}

static void files_void(int clear)
{
    int attached;
    JNIEnv *env = files_env(&attached);
    if (env == NULL) {
        return;
    }
    (*env)->CallStaticVoidMethod(env, files_cls, clear ? files_clear_mid : files_cancel_mid);
    (void)files_failed(env);
    salam_jni_done(attached);
}

static int files_store(int gallery, const char *path, const char *name, const char *mime)
{
    int attached;
    jboolean r = JNI_FALSE;
    JNIEnv *env = files_env(&attached);
    if (env == NULL) {
        return 0;
    }
    jstring jp = salam_jni_str(env, path);
    jstring jn = salam_jni_str(env, name);
    jstring jm = salam_jni_str(env, mime);
    if (jp != NULL && jn != NULL && jm != NULL) {
        r = (*env)->CallStaticBooleanMethod(env, files_cls, gallery ? files_gallery_mid : files_save_mid, jp, jn, jm);
    }
    if (files_failed(env)) {
        r = JNI_FALSE;
    }
    (*env)->DeleteLocalRef(env, jp);
    (*env)->DeleteLocalRef(env, jn);
    (*env)->DeleteLocalRef(env, jm);
    salam_jni_done(attached);
    return r ? 1 : 0;
}

int salam_host_files_open(const char *types, int multiple, int media)
{
    int attached;
    jboolean r = JNI_FALSE;
    JNIEnv *env = files_env(&attached);
    if (env == NULL) {
        return 0;
    }
    jstring jt = salam_jni_str(env, types);
    if (jt != NULL) {
        r = (*env)->CallStaticBooleanMethod(env, files_cls, files_open_mid, jt, (jboolean)(multiple != 0), (jboolean)(media != 0));
    }
    if (files_failed(env)) {
        r = JNI_FALSE;
    }
    (*env)->DeleteLocalRef(env, jt);
    salam_jni_done(attached);
    return r ? 1 : 0;
}

int salam_host_files_pick_state(void)
{
    return files_int(0);
}

int salam_host_files_save_state(void)
{
    return files_int(1);
}

/* Static buffer, valid until the next call. */
const char *salam_host_files_picked(void)
{
    static char *copy;
    int attached;
    JNIEnv *env = files_env(&attached);
    free(copy);
    copy = NULL;
    if (env == NULL) {
        return "";
    }
    jstring s = (jstring)(*env)->CallStaticObjectMethod(env, files_cls, files_picked_mid);
    if (!files_failed(env) && s != NULL) {
        copy = salam_jni_utf8(env, s);
        (*env)->DeleteLocalRef(env, s);
    }
    salam_jni_done(attached);
    return copy != NULL ? copy : "";
}

int salam_host_files_save(const char *path, const char *name, const char *mime)
{
    return files_store(0, path, name, mime);
}

int salam_host_files_gallery(const char *path, const char *name, const char *mime)
{
    return files_store(1, path, name, mime);
}

void salam_host_files_cancel(void)
{
    files_void(0);
}

void salam_host_files_clear(void)
{
    files_void(1);
}
