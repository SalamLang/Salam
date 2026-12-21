/* telephony: SIM cards, call state, SMS and USSD (see docs/design/DEVICE_APIS.md).
 * The Kotlin side is Telephony.kt. Events use kind 280. */

static jclass telephony_cls;

static JNIEnv *telephony_env(int *attached)
{
    JNIEnv *env = salam_jni_env(attached);
    if (env == NULL) {
        return NULL;
    }
    if (telephony_cls == NULL) {
        telephony_cls = salam_jni_class(env, "ir.salamlang.host.Telephony");
    }
    if (telephony_cls == NULL) {
        salam_jni_done(*attached);
        return NULL;
    }
    return env;
}

static int telephony_finish(JNIEnv *env, int attached, int r)
{
    if ((*env)->ExceptionCheck(env)) {
        (*env)->ExceptionClear(env);
        r = 0;
    }
    salam_jni_done(attached);
    return r;
}

static int telephony_int(const char *name)
{
    int attached;
    int r = 0;
    JNIEnv *env = telephony_env(&attached);
    if (env == NULL) {
        return 0;
    }
    jmethodID mid = (*env)->GetStaticMethodID(env, telephony_cls, name, "()I");
    if (mid != NULL) {
        r = (*env)->CallStaticIntMethod(env, telephony_cls, mid);
    }
    return telephony_finish(env, attached, r);
}

static char *telephony_text(const char *name, char **keep)
{
    int attached;
    static char empty[1] = {0};
    JNIEnv *env = telephony_env(&attached);
    if (env == NULL) {
        return empty;
    }
    free(*keep);
    *keep = NULL;
    jmethodID mid = (*env)->GetStaticMethodID(env, telephony_cls, name, "()Ljava/lang/String;");
    if (mid != NULL) {
        jstring s = (jstring)(*env)->CallStaticObjectMethod(env, telephony_cls, mid);
        if (!(*env)->ExceptionCheck(env) && s != NULL) {
            *keep = salam_jni_utf8(env, s);
            (*env)->DeleteLocalRef(env, s);
        }
    }
    telephony_finish(env, attached, 0);
    return *keep != NULL ? *keep : empty;
}

int salam_host_telephony_supported(void) { return telephony_int("supported"); }
int salam_host_telephony_sms_state(void) { return telephony_int("smsState"); }
int salam_host_telephony_sims_request(void) { return telephony_int("requestSims"); }
int salam_host_telephony_sims_state(void) { return telephony_int("simsState"); }
int salam_host_telephony_calls_start(void) { return telephony_int("startCalls"); }
void salam_host_telephony_calls_stop(void) { telephony_int("stopCalls"); }
int salam_host_telephony_calls_running(void) { return telephony_int("callsRunning"); }
int salam_host_telephony_call_state(void) { return telephony_int("callState"); }
int salam_host_telephony_ussd_state(void) { return telephony_int("ussdState"); }
void salam_host_telephony_poll(void) { telephony_int("poll"); }

/* The returned text stays valid until the next call; the Salam side clones it. */
const char *salam_host_telephony_sims(void)
{
    static char *keep;
    return telephony_text("sims", &keep);
}

const char *salam_host_telephony_ussd_reply(void)
{
    static char *keep;
    return telephony_text("ussdReply", &keep);
}

int salam_host_telephony_send_sms(const char *number, const char *text, int sim)
{
    int attached;
    int r = 0;
    JNIEnv *env = telephony_env(&attached);
    if (env == NULL) {
        return 0;
    }
    jmethodID mid = (*env)->GetStaticMethodID(env, telephony_cls, "sendSms", "(Ljava/lang/String;Ljava/lang/String;I)I");
    jstring n = mid != NULL ? salam_jni_str(env, number != NULL ? number : "") : NULL;
    jstring t = n != NULL ? salam_jni_str(env, text != NULL ? text : "") : NULL;
    if (t != NULL) {
        r = (*env)->CallStaticIntMethod(env, telephony_cls, mid, n, t, (jint)sim);
        (*env)->DeleteLocalRef(env, t);
    }
    if (n != NULL) {
        (*env)->DeleteLocalRef(env, n);
    }
    return telephony_finish(env, attached, r);
}

int salam_host_telephony_ussd(const char *code, int sim)
{
    int attached;
    int r = 0;
    JNIEnv *env = telephony_env(&attached);
    if (env == NULL) {
        return 0;
    }
    jmethodID mid = (*env)->GetStaticMethodID(env, telephony_cls, "ussd", "(Ljava/lang/String;I)I");
    jstring c = mid != NULL ? salam_jni_str(env, code != NULL ? code : "") : NULL;
    if (c != NULL) {
        r = (*env)->CallStaticIntMethod(env, telephony_cls, mid, c, (jint)sim);
        (*env)->DeleteLocalRef(env, c);
    }
    return telephony_finish(env, attached, r);
}

JNIEXPORT void JNICALL Java_ir_salamlang_host_Telephony_nativeChanged(JNIEnv *env, jclass cls)
{
    (void)env;
    (void)cls;
    salam_host_device_changed(280);
}
