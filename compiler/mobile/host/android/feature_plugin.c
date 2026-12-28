/* plugin: calls into the Java and Kotlin code that packages bring (see docs/design/NATIVE_PLUGINS.md).
 * The Kotlin side is Plugins.kt. The reply starts with '+' (value) or '-' (error text); an empty
 * reply to take means no event is waiting. */

#include <stdlib.h>
#include <string.h>

static jclass plugin_cls;
static _Thread_local char *plugin_reply;

const char *salam_host_plugin_call(const char *type_name, const char *method, const char *arg)
{
    int attached;
    JNIEnv *env = salam_jni_env(&attached);
    if (env == NULL) {
        return "-no Java environment";
    }
    free(plugin_reply);
    plugin_reply = NULL;
    if (plugin_cls == NULL) {
        plugin_cls = salam_jni_class(env, "ir.salamlang.host.Plugins");
    }
    jmethodID mid = plugin_cls != NULL ? (*env)->GetStaticMethodID(env, plugin_cls, "call", "(Ljava/lang/String;Ljava/lang/String;Ljava/lang/String;)Ljava/lang/String;") : NULL;
    jstring jt = mid != NULL ? salam_jni_str(env, type_name) : NULL;
    jstring jm = jt != NULL ? salam_jni_str(env, method) : NULL;
    jstring ja = jm != NULL ? salam_jni_str(env, arg) : NULL;
    if (ja != NULL) {
        jstring r = (jstring)(*env)->CallStaticObjectMethod(env, plugin_cls, mid, jt, jm, ja);
        if (!(*env)->ExceptionCheck(env) && r != NULL) {
            plugin_reply = salam_jni_utf8(env, r);
            (*env)->DeleteLocalRef(env, r);
        }
        (*env)->DeleteLocalRef(env, ja);
    }
    if (jm != NULL) {
        (*env)->DeleteLocalRef(env, jm);
    }
    if (jt != NULL) {
        (*env)->DeleteLocalRef(env, jt);
    }
    if ((*env)->ExceptionCheck(env)) {
        (*env)->ExceptionClear(env);
    }
    salam_jni_done(attached);
    return plugin_reply != NULL ? plugin_reply : "-the plugin call failed";
}

const char *salam_host_plugin_take(const char *name)
{
    int attached;
    JNIEnv *env = salam_jni_env(&attached);
    if (env == NULL) {
        return "";
    }
    free(plugin_reply);
    plugin_reply = NULL;
    if (plugin_cls == NULL) {
        plugin_cls = salam_jni_class(env, "ir.salamlang.host.Plugins");
    }
    jmethodID mid = plugin_cls != NULL ? (*env)->GetStaticMethodID(env, plugin_cls, "take", "(Ljava/lang/String;)Ljava/lang/String;") : NULL;
    jstring jn = mid != NULL ? salam_jni_str(env, name) : NULL;
    if (jn != NULL) {
        jstring r = (jstring)(*env)->CallStaticObjectMethod(env, plugin_cls, mid, jn);
        if (!(*env)->ExceptionCheck(env) && r != NULL) {
            plugin_reply = salam_jni_utf8(env, r);
            (*env)->DeleteLocalRef(env, r);
        }
        (*env)->DeleteLocalRef(env, jn);
    }
    if ((*env)->ExceptionCheck(env)) {
        (*env)->ExceptionClear(env);
    }
    salam_jni_done(attached);
    return plugin_reply != NULL ? plugin_reply : "";
}
