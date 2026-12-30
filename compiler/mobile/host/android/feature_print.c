/* print: the system print window (see docs/design/DEVICE_APIS.md). The Kotlin side is Printing.kt. */

static jclass print_cls;

static jmethodID print_method(JNIEnv *env, const char *name, const char *sig)
{
    if (print_cls == NULL) {
        print_cls = salam_jni_class(env, "ir.salamlang.host.Printing");
    }
    return print_cls != NULL ? (*env)->GetStaticMethodID(env, print_cls, name, sig) : NULL;
}

static int print_finish(JNIEnv *env, int attached, int r)
{
    if ((*env)->ExceptionCheck(env)) {
        (*env)->ExceptionClear(env);
        r = 0;
    }
    salam_jni_done(attached);
    return r;
}

int salam_host_print_supported(void)
{
    int attached;
    int r = 0;
    JNIEnv *env = salam_jni_env(&attached);
    if (env == NULL) {
        return 0;
    }
    jmethodID mid = print_method(env, "supported", "()Z");
    if (mid != NULL) {
        r = (*env)->CallStaticBooleanMethod(env, print_cls, mid) ? 1 : 0;
    }
    return print_finish(env, attached, r);
}

/* Android's print window has its own copy count, so copies is not passed on. */
int salam_host_print_show(const char *path, const char *title, const char *paper, int landscape, int grayscale,
                          int copies)
{
    int attached;
    int r = 0;
    (void)copies;
    JNIEnv *env = salam_jni_env(&attached);
    if (env == NULL) {
        return 0;
    }
    jmethodID mid = print_method(env, "show", "(Ljava/lang/String;Ljava/lang/String;Ljava/lang/String;ZZ)Z");
    jstring file = mid != NULL ? salam_jni_str(env, path) : NULL;
    jstring name = file != NULL ? salam_jni_str(env, title) : NULL;
    jstring size = name != NULL ? salam_jni_str(env, paper) : NULL;
    if (size != NULL) {
        r = (*env)->CallStaticBooleanMethod(env, print_cls, mid, file, name, size, (jboolean)(landscape != 0),
                                            (jboolean)(grayscale != 0))
                ? 1
                : 0;
        (*env)->DeleteLocalRef(env, size);
    }
    if (name != NULL) {
        (*env)->DeleteLocalRef(env, name);
    }
    if (file != NULL) {
        (*env)->DeleteLocalRef(env, file);
    }
    return print_finish(env, attached, r);
}
