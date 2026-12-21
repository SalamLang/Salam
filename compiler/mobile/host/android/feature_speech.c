/* speech: text to speech and dictation (see docs/design/DEVICE_APIS.md).
 * The Kotlin side is Speech.kt. Events 210 to 213. Strings returned here are heap memory the Salam side frees. */

static jclass speech_cls;

static jmethodID speech_method(JNIEnv *env, const char *name, const char *sig)
{
    if (speech_cls == NULL) {
        speech_cls = salam_jni_class(env, "ir.salamlang.host.Speech");
    }
    return speech_cls != NULL ? (*env)->GetStaticMethodID(env, speech_cls, name, sig) : NULL;
}

static int speech_finish(JNIEnv *env, int attached, int r)
{
    if ((*env)->ExceptionCheck(env)) {
        (*env)->ExceptionClear(env);
        r = 0;
    }
    salam_jni_done(attached);
    return r;
}

int salam_host_speech_info(int what)
{
    int attached;
    int r = 0;
    JNIEnv *env = salam_jni_env(&attached);
    if (env == NULL) {
        return 0;
    }
    jmethodID mid = speech_method(env, "info", "(I)I");
    if (mid != NULL) {
        r = (*env)->CallStaticIntMethod(env, speech_cls, mid, (jint)what);
    }
    return speech_finish(env, attached, r);
}

int salam_host_speech_control(int op)
{
    int attached;
    int r = 0;
    JNIEnv *env = salam_jni_env(&attached);
    if (env == NULL) {
        return 0;
    }
    jmethodID mid = speech_method(env, "control", "(I)Z");
    if (mid != NULL) {
        r = (*env)->CallStaticBooleanMethod(env, speech_cls, mid, (jint)op) ? 1 : 0;
    }
    return speech_finish(env, attached, r);
}

int salam_host_speech_speak(const char *text, const char *language, const char *voice, double rate, double pitch, double volume)
{
    int attached;
    int r = 0;
    JNIEnv *env = salam_jni_env(&attached);
    if (env == NULL) {
        return 0;
    }
    jmethodID mid = speech_method(env, "speak", "(Ljava/lang/String;Ljava/lang/String;Ljava/lang/String;DDD)Z");
    jstring t = mid != NULL ? salam_jni_str(env, text) : NULL;
    jstring l = t != NULL ? salam_jni_str(env, language) : NULL;
    jstring v = l != NULL ? salam_jni_str(env, voice) : NULL;
    if (v != NULL) {
        r = (*env)->CallStaticBooleanMethod(env, speech_cls, mid, t, l, v, rate, pitch, volume) ? 1 : 0;
    }
    if ((*env)->ExceptionCheck(env)) {
        (*env)->ExceptionClear(env);
        r = 0;
    }
    if (v != NULL) {
        (*env)->DeleteLocalRef(env, v);
    }
    if (l != NULL) {
        (*env)->DeleteLocalRef(env, l);
    }
    if (t != NULL) {
        (*env)->DeleteLocalRef(env, t);
    }
    salam_jni_done(attached);
    return r;
}

int salam_host_speech_listen(const char *language)
{
    int attached;
    int r = 0;
    JNIEnv *env = salam_jni_env(&attached);
    if (env == NULL) {
        return 0;
    }
    jmethodID mid = speech_method(env, "listen", "(Ljava/lang/String;)Z");
    jstring l = mid != NULL ? salam_jni_str(env, language) : NULL;
    if (l != NULL) {
        r = (*env)->CallStaticBooleanMethod(env, speech_cls, mid, l) ? 1 : 0;
    }
    if ((*env)->ExceptionCheck(env)) {
        (*env)->ExceptionClear(env);
        r = 0;
    }
    if (l != NULL) {
        (*env)->DeleteLocalRef(env, l);
    }
    salam_jni_done(attached);
    return r;
}

char *salam_host_speech_text(int what)
{
    int attached;
    char *out = NULL;
    JNIEnv *env = salam_jni_env(&attached);
    if (env == NULL) {
        return NULL;
    }
    jmethodID mid = speech_method(env, "text", "(I)Ljava/lang/String;");
    jstring s = mid != NULL ? (jstring)(*env)->CallStaticObjectMethod(env, speech_cls, mid, (jint)what) : NULL;
    if ((*env)->ExceptionCheck(env)) {
        (*env)->ExceptionClear(env);
        s = NULL;
    }
    if (s != NULL) {
        out = salam_jni_utf8(env, s);
        (*env)->DeleteLocalRef(env, s);
    }
    salam_jni_done(attached);
    if (out != NULL && out[0] == 0) {
        free(out);
        out = NULL;
    }
    return out;
}

JNIEXPORT void JNICALL Java_ir_salamlang_host_Speech_nativeChanged(JNIEnv *env, jobject self, jint kind)
{
    (void)env;
    (void)self;
    salam_host_device_changed((int)kind);
}
