/* location: continuous location and compass heading (see docs/design/DEVICE_APIS.md).
 * The Kotlin side is LocationWatch.kt. Event kinds: 130 fix, 131 failed, 132 heading. */

static pthread_mutex_t location_mu = PTHREAD_MUTEX_INITIALIZER;
static jclass location_cls;
static int location_state;
static int location_gen;
static int location_posted;
static double location_fix[10];
static int location_heading_running;
static int location_heading_gen;
static int location_heading_posted;
static double location_heading_val[5];

static jclass location_class(JNIEnv *env)
{
    if (location_cls == NULL) {
        location_cls = salam_jni_class(env, "ir.salamlang.host.LocationWatch");
    }
    return location_cls;
}

/* kind 0: ()Z, 1: (ID)Z with gen, d, 2: (IIDI)Z with gen, i, d, j */
static int location_call(const char *name, int kind, int gen, int i, double d, int j)
{
    static const char *sigs[] = {"()Z", "(ID)Z", "(IIDI)Z"};
    int attached;
    int r = 0;
    JNIEnv *env = salam_jni_env(&attached);
    if (env == NULL) {
        return 0;
    }
    jclass cls = location_class(env);
    jmethodID mid = cls != NULL ? (*env)->GetStaticMethodID(env, cls, name, sigs[kind]) : NULL;
    if (mid != NULL) {
        if (kind == 0) {
            r = (*env)->CallStaticBooleanMethod(env, cls, mid) ? 1 : 0;
        } else if (kind == 1) {
            r = (*env)->CallStaticBooleanMethod(env, cls, mid, (jint)gen, (jdouble)d) ? 1 : 0;
        } else {
            r = (*env)->CallStaticBooleanMethod(env, cls, mid, (jint)gen, (jint)i, (jdouble)d, (jint)j) ? 1 : 0;
        }
    }
    if ((*env)->ExceptionCheck(env)) {
        (*env)->ExceptionClear(env);
        r = 0;
    }
    salam_jni_done(attached);
    return r;
}

int salam_host_location_watch(int accuracy, double min_distance, int min_interval_ms)
{
    if (accuracy < 0 || accuracy > 2) {
        return 0;
    }
    pthread_mutex_lock(&location_mu);
    location_state = 1;
    int gen = ++location_gen;
    pthread_mutex_unlock(&location_mu);
    int r = location_call("start", 2, gen, accuracy, min_distance, min_interval_ms);
    if (!r) {
        location_call("stop", 0, 0, 0, 0, 0);
        pthread_mutex_lock(&location_mu);
        location_state = 3;
        pthread_mutex_unlock(&location_mu);
    }
    return r;
}

int salam_host_location_unwatch(void)
{
    int was;
    pthread_mutex_lock(&location_mu);
    was = location_state == 1 || location_state == 2;
    if (was) {
        location_state = 0;
    }
    pthread_mutex_unlock(&location_mu);
    location_call("stop", 0, 0, 0, 0, 0);
    return was;
}

int salam_host_location_background(int on, const char *notice)
{
    int attached;
    int r = 0;
    JNIEnv *env = salam_jni_env(&attached);
    if (env == NULL) {
        return 0;
    }
    jclass cls = location_class(env);
    jmethodID mid = cls != NULL ? (*env)->GetStaticMethodID(env, cls, "background", "(ZLjava/lang/String;)Z") : NULL;
    jstring text = mid != NULL ? salam_jni_str(env, notice != NULL ? notice : "") : NULL;
    if (text != NULL) {
        r = (*env)->CallStaticBooleanMethod(env, cls, mid, (jboolean)(on != 0), text) ? 1 : 0;
        (*env)->DeleteLocalRef(env, text);
    }
    if ((*env)->ExceptionCheck(env)) {
        (*env)->ExceptionClear(env);
        r = 0;
    }
    salam_jni_done(attached);
    return r;
}

int salam_host_location_fix_get(double *out)
{
    pthread_mutex_lock(&location_mu);
    int s = location_state;
    memcpy(out, location_fix, sizeof location_fix);
    location_posted = 0;
    pthread_mutex_unlock(&location_mu);
    return s;
}

int salam_host_heading_available(void)
{
    return location_call("headingAvailable", 0, 0, 0, 0, 0);
}

int salam_host_heading_watch(double min_degrees)
{
    pthread_mutex_lock(&location_mu);
    location_heading_running = 1;
    int gen = ++location_heading_gen;
    pthread_mutex_unlock(&location_mu);
    int r = location_call("headingStart", 1, gen, 0, min_degrees, 0);
    if (!r) {
        location_call("headingStop", 0, 0, 0, 0, 0);
        pthread_mutex_lock(&location_mu);
        location_heading_running = 0;
        pthread_mutex_unlock(&location_mu);
    }
    return r;
}

int salam_host_heading_unwatch(void)
{
    int was;
    pthread_mutex_lock(&location_mu);
    was = location_heading_running;
    location_heading_running = 0;
    pthread_mutex_unlock(&location_mu);
    location_call("headingStop", 0, 0, 0, 0, 0);
    return was;
}

int salam_host_heading_get(double *out)
{
    pthread_mutex_lock(&location_mu);
    int s = location_heading_running;
    memcpy(out, location_heading_val, sizeof location_heading_val);
    location_heading_posted = 0;
    pthread_mutex_unlock(&location_mu);
    return s;
}

JNIEXPORT void JNICALL Java_ir_salamlang_host_LocationWatch_nativeFix(JNIEnv *env, jclass cls, jint gen, jdoubleArray values)
{
    (void)cls;
    double v[9];
    if (values == NULL || (*env)->GetArrayLength(env, values) < 9) {
        return;
    }
    (*env)->GetDoubleArrayRegion(env, values, 0, 9, v);
    int post;
    pthread_mutex_lock(&location_mu);
    if (gen != location_gen || (location_state != 1 && location_state != 2)) {
        pthread_mutex_unlock(&location_mu);
        return;
    }
    location_fix[0] += 1;
    memcpy(&location_fix[1], v, sizeof v);
    location_state = 2;
    post = !location_posted;
    location_posted = 1;
    pthread_mutex_unlock(&location_mu);
    if (post) {
        salam_host_device_changed(130);
    }
}

JNIEXPORT void JNICALL Java_ir_salamlang_host_LocationWatch_nativeFailed(JNIEnv *env, jclass cls, jint gen)
{
    (void)env;
    (void)cls;
    pthread_mutex_lock(&location_mu);
    int was = gen == location_gen && (location_state == 1 || location_state == 2);
    if (was) {
        location_state = 3;
    }
    pthread_mutex_unlock(&location_mu);
    if (was) {
        salam_host_device_changed(131);
    }
}

JNIEXPORT void JNICALL Java_ir_salamlang_host_LocationWatch_nativeHeadingFailed(JNIEnv *env, jclass cls, jint gen)
{
    (void)env;
    (void)cls;
    pthread_mutex_lock(&location_mu);
    int was = gen == location_heading_gen && location_heading_running;
    if (was) {
        location_heading_running = 0;
    }
    pthread_mutex_unlock(&location_mu);
    if (was) {
        salam_host_device_changed(132);
    }
}

JNIEXPORT void JNICALL Java_ir_salamlang_host_LocationWatch_nativeHeading(JNIEnv *env, jclass cls, jint gen, jdouble magnetic, jdouble true_north, jdouble accuracy, jdouble time)
{
    (void)env;
    (void)cls;
    int post;
    pthread_mutex_lock(&location_mu);
    if (gen != location_heading_gen || !location_heading_running) {
        pthread_mutex_unlock(&location_mu);
        return;
    }
    location_heading_val[0] += 1;
    location_heading_val[1] = magnetic;
    location_heading_val[2] = true_north;
    location_heading_val[3] = accuracy;
    location_heading_val[4] = time;
    post = !location_heading_posted;
    location_heading_posted = 1;
    pthread_mutex_unlock(&location_mu);
    if (post) {
        salam_host_device_changed(132);
    }
}
