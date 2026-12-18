/* haptic: vibration patterns and predefined effects (see docs/design/DEVICE_APIS.md).
 * The Kotlin side is Haptic.kt. No events. */

static jclass haptic_cls;

static jclass haptic_class(JNIEnv *env)
{
    if (haptic_cls == NULL) {
        haptic_cls = salam_jni_class(env, "ir.salamlang.host.Haptic");
    }
    return haptic_cls;
}

static int haptic_finish(JNIEnv *env, int attached, int r)
{
    if ((*env)->ExceptionCheck(env)) {
        (*env)->ExceptionClear(env);
        r = 0;
    }
    salam_jni_done(attached);
    return r;
}

int salam_host_haptic_caps(void)
{
    int attached;
    int r = 0;
    JNIEnv *env = salam_jni_env(&attached);
    if (env == NULL) {
        return 0;
    }
    jclass cls = haptic_class(env);
    jmethodID mid = cls != NULL ? (*env)->GetStaticMethodID(env, cls, "caps", "()I") : NULL;
    if (mid != NULL) {
        r = (*env)->CallStaticIntMethod(env, cls, mid);
    }
    return haptic_finish(env, attached, r);
}

int salam_host_haptic_play(const double *values, int count, int looped)
{
    int attached;
    int r = 0;
    if (values == NULL || count <= 0) {
        return 0;
    }
    JNIEnv *env = salam_jni_env(&attached);
    if (env == NULL) {
        return 0;
    }
    jclass cls = haptic_class(env);
    jmethodID mid = cls != NULL ? (*env)->GetStaticMethodID(env, cls, "play", "([DZ)Z") : NULL;
    jdoubleArray arr = mid != NULL ? (*env)->NewDoubleArray(env, count * 3) : NULL;
    if (arr != NULL) {
        (*env)->SetDoubleArrayRegion(env, arr, 0, count * 3, values);
        r = (*env)->CallStaticBooleanMethod(env, cls, mid, arr, (jboolean)(looped != 0)) ? 1 : 0;
        (*env)->DeleteLocalRef(env, arr);
    }
    return haptic_finish(env, attached, r);
}

static int haptic_call(const char *name, const char *sig, int arg)
{
    int attached;
    int r = 0;
    JNIEnv *env = salam_jni_env(&attached);
    if (env == NULL) {
        return 0;
    }
    jclass cls = haptic_class(env);
    jmethodID mid = cls != NULL ? (*env)->GetStaticMethodID(env, cls, name, sig) : NULL;
    if (mid != NULL) {
        r = (sig[1] == ')' ? (*env)->CallStaticBooleanMethod(env, cls, mid) : (*env)->CallStaticBooleanMethod(env, cls, mid, (jint)arg)) ? 1 : 0;
    }
    return haptic_finish(env, attached, r);
}

int salam_host_haptic_stop(void)
{
    return haptic_call("stop", "()Z", 0);
}

int salam_host_haptic_effect(int kind)
{
    return haptic_call("effect", "(I)Z", kind);
}
