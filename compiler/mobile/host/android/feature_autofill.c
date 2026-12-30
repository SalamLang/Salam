/* autofill: the page's inputs as virtual views of the SalamView. The Kotlin side is Host.kt
 * and SalamView.kt. */

static pthread_mutex_t autofill_mu = PTHREAD_MUTEX_INITIALIZER;
static int autofill_on;
static int autofill_turns;

int salam_host_autofill_on(void)
{
    pthread_mutex_lock(&autofill_mu);
    int on = autofill_on;
    pthread_mutex_unlock(&autofill_mu);
    return on;
}

JNIEXPORT void JNICALL Java_ir_salamlang_host_Host_nativeAutofillOn(JNIEnv *env, jclass cls, jboolean on)
{
    (void)env;
    (void)cls;
    pthread_mutex_lock(&autofill_mu);
    int changed = (autofill_on != 0) != (on != 0);
    if (changed) {
        autofill_on = on ? autofill_turns++ % 1000000 + 1 : 0;
    }
    pthread_mutex_unlock(&autofill_mu);
    if (changed) {
        salam_host_post(SALAM_EV_DEVICE, 90, 0, 0, 0, 0, NULL);
    }
}

static void autofill_call(const char *name, const char *sig, const char *fields)
{
    int attached;
    JNIEnv *env = salam_jni_env(&attached);
    if (env == NULL) {
        return;
    }
    jclass cls = salam_jni_class(env, "ir.salamlang.host.Host");
    jmethodID mid = cls != NULL ? (*env)->GetStaticMethodID(env, cls, name, sig) : NULL;
    if (mid != NULL && fields == NULL) {
        (*env)->CallStaticVoidMethod(env, cls, mid);
    } else if (mid != NULL) {
        jstring s = jstring_from_utf8(env, fields);
        if (s != NULL) {
            (*env)->CallStaticVoidMethod(env, cls, mid, s);
            (*env)->DeleteLocalRef(env, s);
        }
    }
    if ((*env)->ExceptionCheck(env)) {
        (*env)->ExceptionClear(env);
    }
    if (cls != NULL) {
        (*env)->DeleteGlobalRef(env, cls);
    }
    salam_jni_done(attached);
}

void salam_host_autofill_update(const char *fields)
{
    autofill_call("autofillFields", "(Ljava/lang/String;)V", fields);
}

void salam_host_autofill_commit(void)
{
    autofill_call("autofillCommit", "()V", NULL);
}
