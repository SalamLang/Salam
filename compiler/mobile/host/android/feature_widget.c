/* gui.widget: hands the content of a home screen widget to Widgets.kt (see docs/design/HOME_WIDGETS.md). */

int salam_host_widget_update(const char *name, const char *record)
{
    static jclass widgets_cls;
    int attached;
    int done = 0;
    JNIEnv *env = salam_jni_env(&attached);
    if (env == NULL) {
        return 0;
    }
    if (widgets_cls == NULL) {
        widgets_cls = salam_jni_class(env, "ir.salamlang.host.Widgets");
    }
    jmethodID mid = widgets_cls != NULL ? (*env)->GetStaticMethodID(env, widgets_cls, "update", "(Ljava/lang/String;Ljava/lang/String;)Z") : NULL;
    jstring jn = mid != NULL ? salam_jni_str(env, name) : NULL;
    jstring jr = jn != NULL ? salam_jni_str(env, record) : NULL;
    if (jr != NULL) {
        done = (*env)->CallStaticBooleanMethod(env, widgets_cls, mid, jn, jr) == JNI_TRUE;
        (*env)->DeleteLocalRef(env, jr);
    }
    if (jn != NULL) {
        (*env)->DeleteLocalRef(env, jn);
    }
    if ((*env)->ExceptionCheck(env)) {
        (*env)->ExceptionClear(env);
        done = 0;
    }
    salam_jni_done(attached);
    return done;
}
