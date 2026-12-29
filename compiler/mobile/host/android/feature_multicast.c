/* multicast: hold the Wi-Fi multicast lock while net.mdns is listening. The Kotlin
 * side is Multicast.kt. No events. */

int salam_host_multicast(int held)
{
    int attached;
    int r = 0;
    JNIEnv *env = salam_jni_env(&attached);
    if (env == NULL) {
        return 0;
    }
    jclass cls = salam_jni_class(env, "ir.salamlang.host.Multicast");
    jmethodID mid = cls != NULL ? (*env)->GetStaticMethodID(env, cls, "hold", "(Z)Z") : NULL;
    if (mid != NULL) {
        r = (*env)->CallStaticBooleanMethod(env, cls, mid, (jboolean)(held != 0)) ? 1 : 0;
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
