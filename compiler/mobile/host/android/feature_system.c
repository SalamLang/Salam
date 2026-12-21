/* system: a snapshot of the state of the phone (see docs/design/DEVICE_APIS.md).
 * The Kotlin side is SystemState.kt. */

static jclass system_cls;

/* The returned text stays valid until the next call; the Salam side copies it. */
const char *salam_host_system_read(void)
{
    static char *keep;
    static char empty[1] = {0};
    int attached;
    JNIEnv *env = salam_jni_env(&attached);
    if (env == NULL) {
        return empty;
    }
    free(keep);
    keep = NULL;
    if (system_cls == NULL) {
        system_cls = salam_jni_class(env, "ir.salamlang.host.SystemState");
    }
    if (system_cls != NULL) {
        jmethodID mid = (*env)->GetStaticMethodID(env, system_cls, "read", "()Ljava/lang/String;");
        if (mid != NULL) {
            jstring s = (jstring)(*env)->CallStaticObjectMethod(env, system_cls, mid);
            if (!(*env)->ExceptionCheck(env) && s != NULL) {
                keep = salam_jni_utf8(env, s);
                (*env)->DeleteLocalRef(env, s);
            }
        }
        if ((*env)->ExceptionCheck(env)) {
            (*env)->ExceptionClear(env);
        }
    }
    salam_jni_done(attached);
    return keep != NULL ? keep : empty;
}
