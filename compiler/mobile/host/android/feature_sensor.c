/* sensor: motion and environment sensors (see docs/design/DEVICE_APIS.md).
 * Kotlin side: Sensors.kt. The newest reading of each kind is kept here, and
 * Sensors.kt calls nativeFlush at most once per frame, which posts one
 * SALAM_EV_DEVICE unless the last one was not read yet. */

#include <jni.h>
#include <pthread.h>

#include "salam_host_jni.h"

#define SENSOR_KINDS 10
#define SENSOR_EVENT 100

static pthread_mutex_t sensor_mu = PTHREAD_MUTEX_INITIALIZER;
static double sensor_values[SENSOR_KINDS][6];
static int sensor_seq[SENSOR_KINDS];
static int sensor_stopped[SENSOR_KINDS];
static int sensor_posted;
static jclass sensor_cls;
static jmethodID sensor_available_mid;
static jmethodID sensor_start_mid;
static jmethodID sensor_stop_mid;

static jclass sensor_class(JNIEnv *env)
{
    pthread_mutex_lock(&sensor_mu);
    if (sensor_cls == NULL) {
        jclass c = salam_jni_class(env, "ir.salamlang.host.Sensors");
        if (c != NULL) {
            sensor_available_mid = (*env)->GetStaticMethodID(env, c, "available", "(I)Z");
            sensor_start_mid = (*env)->GetStaticMethodID(env, c, "start", "(II)Z");
            sensor_stop_mid = (*env)->GetStaticMethodID(env, c, "stop", "(I)Z");
            if ((*env)->ExceptionCheck(env)) {
                (*env)->ExceptionClear(env);
                (*env)->DeleteGlobalRef(env, c);
                c = NULL;
            }
        }
        sensor_cls = c;
    }
    pthread_mutex_unlock(&sensor_mu);
    return sensor_cls;
}

static int sensor_call(int which, int kind, int hz)
{
    if (kind < 0 || kind >= SENSOR_KINDS) {
        return 0;
    }
    int attached;
    JNIEnv *env = salam_jni_env(&attached);
    if (env == NULL) {
        return 0;
    }
    int r = 0;
    jclass c = sensor_class(env);
    if (c != NULL) {
        jboolean ok = JNI_FALSE;
        if (which == 0) {
            ok = (*env)->CallStaticBooleanMethod(env, c, sensor_available_mid, (jint)kind);
        } else if (which == 1) {
            ok = (*env)->CallStaticBooleanMethod(env, c, sensor_start_mid, (jint)kind, (jint)hz);
        } else {
            ok = (*env)->CallStaticBooleanMethod(env, c, sensor_stop_mid, (jint)kind);
        }
        if ((*env)->ExceptionCheck(env)) {
            (*env)->ExceptionClear(env);
            ok = JNI_FALSE;
        }
        r = ok ? 1 : 0;
    }
    salam_jni_done(attached);
    return r;
}

int salam_host_sensor_available(int kind)
{
    return sensor_call(0, kind, 0);
}

int salam_host_sensor_start(int kind, int hz)
{
    if (kind >= 0 && kind < SENSOR_KINDS) {
        pthread_mutex_lock(&sensor_mu);
        sensor_stopped[kind] = 0;
        pthread_mutex_unlock(&sensor_mu);
    }
    return sensor_call(1, kind, hz);
}

int salam_host_sensor_stop(int kind)
{
    return sensor_call(2, kind, 0);
}

int salam_host_sensor_read(int kind, double *out)
{
    if (kind < 0 || kind >= SENSOR_KINDS) {
        return 0;
    }
    pthread_mutex_lock(&sensor_mu);
    sensor_posted = 0;
    int n = sensor_stopped[kind] ? -1 - sensor_seq[kind] : sensor_seq[kind];
    if (out != NULL) {
        for (int i = 0; i < 6; i++) {
            out[i] = sensor_values[kind][i];
        }
    }
    pthread_mutex_unlock(&sensor_mu);
    return n;
}

JNIEXPORT void JNICALL Java_ir_salamlang_host_Sensors_nativeReading(JNIEnv *env, jclass cls, jint kind, jdouble x, jdouble y,
                                                                    jdouble z, jdouble w, jint accuracy, jdouble time)
{
    (void)env;
    (void)cls;
    if (kind < 0 || kind >= SENSOR_KINDS) {
        return;
    }
    pthread_mutex_lock(&sensor_mu);
    double *v = sensor_values[kind];
    v[0] = x;
    v[1] = y;
    v[2] = z;
    v[3] = w;
    v[4] = accuracy;
    v[5] = time;
    sensor_seq[kind]++;
    pthread_mutex_unlock(&sensor_mu);
}

JNIEXPORT void JNICALL Java_ir_salamlang_host_Sensors_nativeStopped(JNIEnv *env, jclass cls, jint kind)
{
    (void)env;
    (void)cls;
    if (kind < 0 || kind >= SENSOR_KINDS) {
        return;
    }
    pthread_mutex_lock(&sensor_mu);
    sensor_stopped[kind] = 1;
    sensor_posted = 0;
    pthread_mutex_unlock(&sensor_mu);
}

JNIEXPORT void JNICALL Java_ir_salamlang_host_Sensors_nativeFlush(JNIEnv *env, jclass cls)
{
    (void)env;
    (void)cls;
    pthread_mutex_lock(&sensor_mu);
    int post = !sensor_posted;
    sensor_posted = 1;
    pthread_mutex_unlock(&sensor_mu);
    if (post) {
        salam_host_device_changed(SENSOR_EVENT);
    }
}
