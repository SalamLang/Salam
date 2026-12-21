/* screen: keep the app out of screenshots and recordings (see docs/design/DEVICE_APIS.md).
 * The Kotlin side is Screen.kt. No events. */

int salam_host_screen_protect(int enabled)
{
    int attached;
    int r = 0;
    JNIEnv *env = salam_jni_env(&attached);
    if (env == NULL) {
        return 0;
    }
    jclass cls = salam_jni_class(env, "ir.salamlang.host.Screen");
    jmethodID mid = cls != NULL ? (*env)->GetStaticMethodID(env, cls, "protect", "(Z)Z") : NULL;
    if (mid != NULL) {
        r = (*env)->CallStaticBooleanMethod(env, cls, mid, (jboolean)(enabled != 0)) ? 1 : 0;
    }
    if ((*env)->ExceptionCheck(env)) {
        (*env)->ExceptionClear(env);
        r = 0;
    }
    if (cls != NULL) {
        (*env)->DeleteGlobalRef(env, cls);
    }
    salam_jni_done(attached);
    return r;
}
