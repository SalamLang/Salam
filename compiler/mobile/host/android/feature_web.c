/* web view: the page's web view elements through android.webkit.WebView (Web.kt). */

static jclass web_cls;
static jmethodID web_place_mid;
static jmethodID web_close_mid;
static jmethodID web_back_mid;
static jmethodID web_info_mid;

static JNIEnv *web_env(int *attached)
{
    JNIEnv *env = salam_jni_env(attached);
    if (env == NULL) {
        return NULL;
    }
    if (web_cls == NULL) {
        web_cls = salam_jni_class(env, "ir.salamlang.host.Web");
        if (web_cls != NULL) {
            web_place_mid = (*env)->GetStaticMethodID(env, web_cls, "place", "(ILjava/lang/String;I[DI)Z");
            web_close_mid = (*env)->GetStaticMethodID(env, web_cls, "close", "(I)Z");
            web_back_mid = (*env)->GetStaticMethodID(env, web_cls, "back", "(I)Z");
            web_info_mid = (*env)->GetStaticMethodID(env, web_cls, "info", "(I)I");
            if ((*env)->ExceptionCheck(env)) {
                (*env)->ExceptionClear(env);
            }
        }
    }
    if (web_cls == NULL || web_place_mid == NULL || web_close_mid == NULL || web_back_mid == NULL ||
        web_info_mid == NULL) {
        salam_jni_done(*attached);
        return NULL;
    }
    return env;
}

static void web_done(JNIEnv *env, int attached)
{
    if ((*env)->ExceptionCheck(env)) {
        (*env)->ExceptionClear(env);
    }
    salam_jni_done(attached);
}

int salam_host_web_place(int number, const char *url, int flags, const double *box, int alpha)
{
    int attached;
    int done = 0;
    JNIEnv *env = web_env(&attached);
    if (env == NULL) {
        return 0;
    }
    jstring js = salam_jni_str(env, url);
    jdoubleArray jb = (*env)->NewDoubleArray(env, 8);
    if (js != NULL && jb != NULL) {
        (*env)->SetDoubleArrayRegion(env, jb, 0, 8, box);
        done = (*env)->CallStaticBooleanMethod(env, web_cls, web_place_mid, (jint)number, js, (jint)flags, jb,
                                               (jint)alpha) == JNI_TRUE;
    }
    if (js != NULL) {
        (*env)->DeleteLocalRef(env, js);
    }
    if (jb != NULL) {
        (*env)->DeleteLocalRef(env, jb);
    }
    web_done(env, attached);
    return done;
}

static int web_call(int number, int which)
{
    int attached;
    int done = 0;
    JNIEnv *env = web_env(&attached);
    if (env == NULL) {
        return 0;
    }
    if (which == 2) {
        done = (*env)->CallStaticIntMethod(env, web_cls, web_info_mid, (jint)number);
    } else {
        done = (*env)->CallStaticBooleanMethod(env, web_cls, which == 0 ? web_close_mid : web_back_mid,
                                               (jint)number) == JNI_TRUE;
    }
    web_done(env, attached);
    return done;
}

int salam_host_web_close(int number)
{
    return web_call(number, 0);
}

int salam_host_web_back(int number)
{
    return web_call(number, 1);
}

int salam_host_web_info(int number)
{
    return web_call(number, 2);
}
