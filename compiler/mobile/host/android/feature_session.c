/* session: now playing and media keys (see docs/design/DEVICE_APIS.md).
 * The Kotlin side is Session.kt. Event 240. */

static jclass session_cls;

static jmethodID session_method(JNIEnv *env, const char *name, const char *sig)
{
    if (session_cls == NULL) {
        session_cls = salam_jni_class(env, "ir.salamlang.host.Session");
    }
    return session_cls != NULL ? (*env)->GetStaticMethodID(env, session_cls, name, sig) : NULL;
}

static int session_finish(JNIEnv *env, int attached, int r)
{
    if ((*env)->ExceptionCheck(env)) {
        (*env)->ExceptionClear(env);
        r = 0;
    }
    salam_jni_done(attached);
    return r;
}

int salam_host_session_start(const char *name)
{
    int attached;
    int r = 0;
    JNIEnv *env = salam_jni_env(&attached);
    if (env == NULL) {
        return 0;
    }
    jmethodID mid = session_method(env, "start", "(Ljava/lang/String;)Z");
    jstring s = mid != NULL ? salam_jni_str(env, name) : NULL;
    if (s != NULL) {
        r = (*env)->CallStaticBooleanMethod(env, session_cls, mid, s) ? 1 : 0;
        (*env)->DeleteLocalRef(env, s);
    }
    return session_finish(env, attached, r);
}

int salam_host_session_stop(void)
{
    int attached;
    JNIEnv *env = salam_jni_env(&attached);
    if (env == NULL) {
        return 0;
    }
    jmethodID mid = session_method(env, "stop", "()V");
    if (mid != NULL) {
        (*env)->CallStaticVoidMethod(env, session_cls, mid);
    }
    return session_finish(env, attached, mid != NULL);
}

int salam_host_session_alive(void)
{
    int attached;
    int r = 0;
    JNIEnv *env = salam_jni_env(&attached);
    if (env == NULL) {
        return 0;
    }
    jmethodID mid = session_method(env, "alive", "()Z");
    if (mid != NULL) {
        r = (*env)->CallStaticBooleanMethod(env, session_cls, mid) ? 1 : 0;
    }
    return session_finish(env, attached, r);
}

int salam_host_session_info(const char *title, const char *artist, const char *album, const char *artwork, double duration)
{
    const char *texts[4] = {title, artist, album, artwork};
    jstring made[4] = {NULL, NULL, NULL, NULL};
    int attached;
    int n = 0;
    int r = 0;
    JNIEnv *env = salam_jni_env(&attached);
    if (env == NULL) {
        return 0;
    }
    jmethodID mid = session_method(env, "info", "(Ljava/lang/String;Ljava/lang/String;Ljava/lang/String;Ljava/lang/String;D)V");
    while (mid != NULL && n < 4 && (made[n] = salam_jni_str(env, texts[n])) != NULL) {
        n++;
    }
    if (n == 4) {
        (*env)->CallStaticVoidMethod(env, session_cls, mid, made[0], made[1], made[2], made[3], (jdouble)duration);
        r = 1;
    }
    if ((*env)->ExceptionCheck(env)) {
        (*env)->ExceptionClear(env);
        r = 0;
    }
    while (n > 0) {
        (*env)->DeleteLocalRef(env, made[--n]);
    }
    salam_jni_done(attached);
    return r;
}

int salam_host_session_playback(int state, double position, double rate)
{
    int attached;
    JNIEnv *env = salam_jni_env(&attached);
    if (env == NULL) {
        return 0;
    }
    jmethodID mid = session_method(env, "playback", "(IDD)V");
    if (mid != NULL) {
        (*env)->CallStaticVoidMethod(env, session_cls, mid, (jint)state, (jdouble)position, (jdouble)rate);
    }
    return session_finish(env, attached, mid != NULL);
}

int salam_host_session_commands(int mask, double skip)
{
    int attached;
    JNIEnv *env = salam_jni_env(&attached);
    if (env == NULL) {
        return 0;
    }
    jmethodID mid = session_method(env, "commands", "(ID)V");
    if (mid != NULL) {
        (*env)->CallStaticVoidMethod(env, session_cls, mid, (jint)mask, (jdouble)skip);
    }
    return session_finish(env, attached, mid != NULL);
}

int salam_host_session_take(double *seconds)
{
    int attached;
    int r = 0;
    JNIEnv *env = salam_jni_env(&attached);
    if (env == NULL) {
        return 0;
    }
    jmethodID mid = session_method(env, "take", "()[D");
    jdoubleArray a = mid != NULL ? (jdoubleArray)(*env)->CallStaticObjectMethod(env, session_cls, mid) : NULL;
    if (a != NULL && !(*env)->ExceptionCheck(env) && (*env)->GetArrayLength(env, a) == 2) {
        jdouble got[2];
        (*env)->GetDoubleArrayRegion(env, a, 0, 2, got);
        r = (int)got[0];
        if (seconds != NULL) {
            *seconds = got[1];
        }
    }
    r = session_finish(env, 0, r);
    if (a != NULL) {
        (*env)->DeleteLocalRef(env, a);
    }
    salam_jni_done(attached);
    return r;
}

JNIEXPORT void JNICALL Java_ir_salamlang_host_Session_nativeChanged(JNIEnv *env, jobject self)
{
    (void)env;
    (void)self;
    salam_host_device_changed(240);
}
