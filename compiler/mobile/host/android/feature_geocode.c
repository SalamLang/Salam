/* geocode: the system geocoder (Geocode.kt). See docs/design/DEVICE_APIS.md. */
static jclass geocode_class(JNIEnv *env)
{
    static jclass cls;
    if (cls == NULL) {
        cls = salam_jni_class(env, "ir.salamlang.host.Geocode");
    }
    return cls;
}

int salam_host_geocode_available(void)
{
    int attached;
    jboolean r = JNI_FALSE;
    JNIEnv *env = salam_jni_env(&attached);
    if (env == NULL) {
        return 0;
    }
    jclass cls = geocode_class(env);
    jmethodID mid = cls != NULL ? (*env)->GetStaticMethodID(env, cls, "available", "()Z") : NULL;
    if (mid != NULL) {
        r = (*env)->CallStaticBooleanMethod(env, cls, mid);
    }
    if ((*env)->ExceptionCheck(env)) {
        (*env)->ExceptionClear(env);
        r = JNI_FALSE;
    }
    salam_jni_done(attached);
    return r ? 1 : 0;
}

/* Static buffer, valid until the next call. A NULL query asks for the place at a position. */
static const char *geocode_ask(const char *query, int limit, double latitude, double longitude, const char *language)
{
    static char *copy;
    int attached;
    JNIEnv *env = salam_jni_env(&attached);
    free(copy);
    copy = NULL;
    if (env == NULL) {
        return "!the app is not running";
    }
    jclass cls = geocode_class(env);
    jstring lang = cls != NULL ? salam_jni_str(env, language) : NULL;
    jstring asked = cls != NULL && query != NULL ? salam_jni_str(env, query) : NULL;
    jstring s = NULL;
    if (query != NULL && asked != NULL && lang != NULL) {
        jmethodID mid = (*env)->GetStaticMethodID(env, cls, "search", "(Ljava/lang/String;ILjava/lang/String;)Ljava/lang/String;");
        if (mid != NULL) {
            s = (jstring)(*env)->CallStaticObjectMethod(env, cls, mid, asked, (jint)limit, lang);
        }
    } else if (query == NULL && lang != NULL) {
        jmethodID mid = (*env)->GetStaticMethodID(env, cls, "reverse", "(DDLjava/lang/String;)Ljava/lang/String;");
        if (mid != NULL) {
            s = (jstring)(*env)->CallStaticObjectMethod(env, cls, mid, (jdouble)latitude, (jdouble)longitude, lang);
        }
    }
    if ((*env)->ExceptionCheck(env)) {
        (*env)->ExceptionClear(env);
        s = NULL;
    }
    if (s != NULL) {
        copy = salam_jni_utf8(env, s);
        (*env)->DeleteLocalRef(env, s);
    }
    if (asked != NULL) {
        (*env)->DeleteLocalRef(env, asked);
    }
    if (lang != NULL) {
        (*env)->DeleteLocalRef(env, lang);
    }
    salam_jni_done(attached);
    return copy != NULL ? copy : "!the geocoder failed";
}

const char *salam_host_geocode(const char *query, int limit, const char *language)
{
    return geocode_ask(query != NULL ? query : "", limit, 0, 0, language);
}

const char *salam_host_geocode_reverse(double latitude, double longitude, const char *language)
{
    return geocode_ask(NULL, 1, latitude, longitude, language);
}
