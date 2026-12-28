/* launcher: received shares and app shortcuts (Launcher.kt). See docs/design/DEVICE_APIS.md. */
static jclass launcher_cls;
static jmethodID launcher_count_mid;
static jmethodID launcher_text_mid;
static jmethodID launcher_clear_mid;
static jmethodID launcher_has_shortcuts_mid;
static jmethodID launcher_set_shortcuts_mid;

static JNIEnv *launcher_env(int *attached)
{
    JNIEnv *env = salam_jni_env(attached);
    if (env == NULL) {
        return NULL;
    }
    if (launcher_cls == NULL) {
        jclass cls = salam_jni_class(env, "ir.salamlang.host.Launcher");
        if (cls != NULL) {
            launcher_count_mid = (*env)->GetStaticMethodID(env, cls, "count", "(I)I");
            launcher_text_mid = (*env)->GetStaticMethodID(env, cls, "text", "(I)Ljava/lang/String;");
            launcher_clear_mid = (*env)->GetStaticMethodID(env, cls, "clear", "()V");
            launcher_has_shortcuts_mid = (*env)->GetStaticMethodID(env, cls, "hasShortcuts", "()Z");
            launcher_set_shortcuts_mid = (*env)->GetStaticMethodID(env, cls, "setShortcuts", "(Ljava/lang/String;)Z");
            if ((*env)->ExceptionCheck(env)) {
                (*env)->ExceptionClear(env);
            } else {
                launcher_cls = cls;
            }
        }
    }
    if (launcher_cls == NULL) {
        salam_jni_done(*attached);
        return NULL;
    }
    return env;
}

static int launcher_failed(JNIEnv *env)
{
    if ((*env)->ExceptionCheck(env)) {
        (*env)->ExceptionClear(env);
        return 1;
    }
    return 0;
}

static int launcher_count(int what)
{
    int attached;
    JNIEnv *env = launcher_env(&attached);
    if (env == NULL) {
        return 0;
    }
    jint r = (*env)->CallStaticIntMethod(env, launcher_cls, launcher_count_mid, (jint)what);
    if (launcher_failed(env)) {
        r = 0;
    }
    salam_jni_done(attached);
    return (int)r;
}

static const char *launcher_text(int what, char **copy)
{
    int attached;
    JNIEnv *env = launcher_env(&attached);
    free(*copy);
    *copy = NULL;
    if (env == NULL) {
        return "";
    }
    jstring s = (jstring)(*env)->CallStaticObjectMethod(env, launcher_cls, launcher_text_mid, (jint)what);
    if (!launcher_failed(env) && s != NULL) {
        *copy = salam_jni_utf8(env, s);
        (*env)->DeleteLocalRef(env, s);
    }
    salam_jni_done(attached);
    return *copy != NULL ? *copy : "";
}

int salam_host_launcher_share_count(void)
{
    return launcher_count(0);
}

/* Static buffer, valid until the next call. The build adds the app to the share sheet when this is used. */
const char *salam_host_launcher_share(void)
{
    static char *copy;
    return launcher_text(0, &copy);
}

int salam_host_launcher_shortcut_count(void)
{
    return launcher_count(1);
}

/* Static buffer, valid until the next call. */
const char *salam_host_launcher_shortcut(void)
{
    static char *copy;
    return launcher_text(1, &copy);
}

void salam_host_launcher_clear(void)
{
    int attached;
    JNIEnv *env = launcher_env(&attached);
    if (env == NULL) {
        return;
    }
    (*env)->CallStaticVoidMethod(env, launcher_cls, launcher_clear_mid);
    (void)launcher_failed(env);
    salam_jni_done(attached);
}

int salam_host_launcher_has_shortcuts(void)
{
    int attached;
    JNIEnv *env = launcher_env(&attached);
    if (env == NULL) {
        return 0;
    }
    jboolean r = (*env)->CallStaticBooleanMethod(env, launcher_cls, launcher_has_shortcuts_mid);
    if (launcher_failed(env)) {
        r = JNI_FALSE;
    }
    salam_jni_done(attached);
    return r ? 1 : 0;
}

int salam_host_launcher_set_shortcuts(const char *list)
{
    int attached;
    jboolean r = JNI_FALSE;
    JNIEnv *env = launcher_env(&attached);
    if (env == NULL) {
        return 0;
    }
    jstring js = salam_jni_str(env, list);
    if (js != NULL) {
        r = (*env)->CallStaticBooleanMethod(env, launcher_cls, launcher_set_shortcuts_mid, js);
    }
    if (launcher_failed(env)) {
        r = JNI_FALSE;
    }
    if (js != NULL) {
        (*env)->DeleteLocalRef(env, js);
    }
    salam_jni_done(attached);
    return r ? 1 : 0;
}

static int review_call(const char *method)
{
    static jclass review_cls;
    int attached;
    jboolean r = JNI_FALSE;
    JNIEnv *env = salam_jni_env(&attached);
    if (env == NULL) {
        return 0;
    }
    if (review_cls == NULL) {
        review_cls = salam_jni_class(env, "ir.salamlang.host.Review");
    }
    if (review_cls != NULL) {
        jmethodID mid = (*env)->GetStaticMethodID(env, review_cls, method, "()Z");
        if (!launcher_failed(env) && mid != NULL) {
            r = (*env)->CallStaticBooleanMethod(env, review_cls, mid);
            if (launcher_failed(env)) {
                r = JNI_FALSE;
            }
        }
    }
    salam_jni_done(attached);
    return r ? 1 : 0;
}

int salam_host_launcher_has_review(void)
{
    return review_call("available");
}

int salam_host_launcher_review(void)
{
    return review_call("request");
}
