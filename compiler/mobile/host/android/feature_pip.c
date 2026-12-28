/* device.pip: picture in picture of the whole app (see Pip.kt).
 * op: 0 supported, 1 enter, 2 active, 3 enter when the user leaves, 4 stop doing that. */

int salam_host_pip(int op, int width, int height)
{
    static jclass pip_cls;
    int attached;
    int done = 0;
    JNIEnv *env = salam_jni_env(&attached);
    if (env == NULL) {
        return 0;
    }
    if (pip_cls == NULL) {
        pip_cls = salam_jni_class(env, "ir.salamlang.host.Pip");
    }
    jmethodID mid = pip_cls != NULL ? (*env)->GetStaticMethodID(env, pip_cls, "run", "(III)Z") : NULL;
    if (mid != NULL) {
        done = (*env)->CallStaticBooleanMethod(env, pip_cls, mid, (jint)op, (jint)width, (jint)height) == JNI_TRUE;
    }
    if ((*env)->ExceptionCheck(env)) {
        (*env)->ExceptionClear(env);
        done = 0;
    }
    salam_jni_done(attached);
    return done;
}
