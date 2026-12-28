/* device.agenda: the system calendar (see docs/design/CALENDAR_API.md). The Kotlin side is Agenda.kt.
 * op: 0 sources, 1 events, 2 save, 3 delete. The reply starts with '+' (value) or '-' (error text). */

#include <stdlib.h>

const char *salam_host_calendar(int op, const char *record)
{
    static jclass agenda_cls;
    static _Thread_local char *reply;
    int attached;
    JNIEnv *env = salam_jni_env(&attached);
    if (env == NULL) {
        return "-no Java environment";
    }
    free(reply);
    reply = NULL;
    if (agenda_cls == NULL) {
        agenda_cls = salam_jni_class(env, "ir.salamlang.host.Agenda");
    }
    jmethodID mid = agenda_cls != NULL ? (*env)->GetStaticMethodID(env, agenda_cls, "run", "(ILjava/lang/String;)Ljava/lang/String;") : NULL;
    jstring jr = mid != NULL ? salam_jni_str(env, record) : NULL;
    if (jr != NULL) {
        jstring r = (jstring)(*env)->CallStaticObjectMethod(env, agenda_cls, mid, (jint)op, jr);
        if (!(*env)->ExceptionCheck(env) && r != NULL) {
            reply = salam_jni_utf8(env, r);
            (*env)->DeleteLocalRef(env, r);
        }
        (*env)->DeleteLocalRef(env, jr);
    }
    if ((*env)->ExceptionCheck(env)) {
        (*env)->ExceptionClear(env);
    }
    salam_jni_done(attached);
    return reply != NULL ? reply : "-the calendar call failed";
}
