/* bleserver: GATT server and advertising for device.bleserver
 * (docs/design/DEVICE_APIS.md). The Kotlin side is ir.salamlang.host.BleServer. Strings
 * returned to Salam are static buffers owned here and replaced by the next call of the
 * same function; the Salam side clones them. */

#define BLESERVER_STR "Ljava/lang/String;"

static jclass bleserver_cls;

typedef struct {
    JNIEnv *env;
    int attached;
    jmethodID mid;
    jstring s[4];
} bleserver_call;

static int bleserver_begin(bleserver_call *c, jmethodID *mid, const char *name,
                           const char *sig, const char *const *in, int n)
{
    memset(c, 0, sizeof(*c));
    c->env = salam_jni_env(&c->attached);
    if (c->env == NULL) {
        return 0;
    }
    if (bleserver_cls == NULL) {
        bleserver_cls = salam_jni_class(c->env, "ir.salamlang.host.BleServer");
        if (bleserver_cls == NULL) {
            return 0;
        }
    }
    if (*mid == NULL) {
        *mid = (*c->env)->GetStaticMethodID(c->env, bleserver_cls, name, sig);
        if ((*c->env)->ExceptionCheck(c->env)) {
            (*c->env)->ExceptionClear(c->env);
        }
        if (*mid == NULL) {
            return 0;
        }
    }
    c->mid = *mid;
    for (int i = 0; i < n; i++) {
        c->s[i] = salam_jni_str(c->env, in[i] != NULL ? in[i] : "");
        if (c->s[i] == NULL) {
            return 0;
        }
    }
    return 1;
}

static void bleserver_end(bleserver_call *c)
{
    if (c->env == NULL) {
        return;
    }
    if ((*c->env)->ExceptionCheck(c->env)) {
        (*c->env)->ExceptionClear(c->env);
    }
    for (int i = 0; i < 4; i++) {
        if (c->s[i] != NULL) {
            (*c->env)->DeleteLocalRef(c->env, c->s[i]);
        }
    }
    salam_jni_done(c->attached);
}

static int bleserver_number(const char *name, const char *sig, jmethodID *mid,
                            const char *const *in, int n, jint last)
{
    bleserver_call c;
    int r = 0;
    if (bleserver_begin(&c, mid, name, sig, in, n)) {
        jvalue v[5];
        for (int i = 0; i < n; i++) {
            v[i].l = c.s[i];
        }
        if (strstr(sig, "Z)") != NULL) {
            v[n].z = (jboolean)(last ? JNI_TRUE : JNI_FALSE);
        } else {
            v[n].i = last;
        }
        if (sig[strlen(sig) - 1] == 'I') {
            r = (*c.env)->CallStaticIntMethodA(c.env, bleserver_cls, c.mid, v);
        } else {
            r = (*c.env)->CallStaticBooleanMethodA(c.env, bleserver_cls, c.mid, v) ? 1
                                                                                   : 0;
        }
        if ((*c.env)->ExceptionCheck(c.env)) {
            r = 0;
        }
    }
    bleserver_end(&c);
    return r;
}

static const char *bleserver_text(const char *name, const char *sig, jmethodID *mid,
                                  const char *const *in, int n, char **copy)
{
    bleserver_call c;
    free(*copy);
    *copy = NULL;
    if (bleserver_begin(&c, mid, name, sig, in, n)) {
        jvalue v[4];
        for (int i = 0; i < n; i++) {
            v[i].l = c.s[i];
        }
        jstring js =
            (jstring)(*c.env)->CallStaticObjectMethodA(c.env, bleserver_cls, c.mid, v);
        if (js != NULL && !(*c.env)->ExceptionCheck(c.env)) {
            *copy = salam_jni_utf8(c.env, js);
            (*c.env)->DeleteLocalRef(c.env, js);
        }
    }
    bleserver_end(&c);
    return *copy != NULL ? *copy : "";
}

int salam_host_bleserver_supported(void)
{
    static jmethodID mid;
    return bleserver_number("supported", "()Z", &mid, NULL, 0, 0);
}

int salam_host_bleserver_start(const char *plan, const char *name)
{
    static jmethodID mid;
    const char *in[] = {plan, name};
    return bleserver_number("start", "(" BLESERVER_STR BLESERVER_STR ")Z", &mid, in, 2,
                            0);
}

int salam_host_bleserver_stop(void)
{
    static jmethodID mid;
    return bleserver_number("stop", "()Z", &mid, NULL, 0, 0);
}

int salam_host_bleserver_state(void)
{
    static jmethodID mid;
    return bleserver_number("state", "()I", &mid, NULL, 0, 0);
}

int salam_host_bleserver_set_value(const char *service, const char *characteristic,
                                   const char *data)
{
    static jmethodID mid;
    const char *in[] = {service, characteristic, data};
    return bleserver_number(
        "setValue", "(" BLESERVER_STR BLESERVER_STR BLESERVER_STR ")Z", &mid, in, 3, 0);
}

int salam_host_bleserver_notify(const char *id, const char *service,
                                const char *characteristic, const char *data)
{
    static jmethodID mid;
    const char *in[] = {id, service, characteristic, data};
    return bleserver_number(
        "notify", "(" BLESERVER_STR BLESERVER_STR BLESERVER_STR BLESERVER_STR ")Z", &mid,
        in, 4, 0);
}

const char *salam_host_bleserver_clients(void)
{
    static jmethodID mid;
    static _Thread_local char *copy;
    return bleserver_text("clients", "()" BLESERVER_STR, &mid, NULL, 0, &copy);
}

const char *salam_host_bleserver_subscribers(const char *service,
                                             const char *characteristic)
{
    static jmethodID mid;
    static _Thread_local char *copy;
    const char *in[] = {service, characteristic};
    return bleserver_text("subscribers",
                          "(" BLESERVER_STR BLESERVER_STR ")" BLESERVER_STR, &mid, in, 2,
                          &copy);
}

int salam_host_bleserver_mtu(const char *id)
{
    static jmethodID mid;
    const char *in[] = {id};
    return bleserver_number("mtu", "(" BLESERVER_STR ")I", &mid, in, 1, 0);
}

int salam_host_bleserver_disconnect(const char *id)
{
    static jmethodID mid;
    const char *in[] = {id};
    return bleserver_number("disconnect", "(" BLESERVER_STR ")Z", &mid, in, 1, 0);
}

const char *salam_host_bleserver_take(void)
{
    static jmethodID mid;
    static _Thread_local char *copy;
    return bleserver_text("take", "()" BLESERVER_STR, &mid, NULL, 0, &copy);
}

JNIEXPORT void JNICALL Java_ir_salamlang_host_BleServer_nativeEvent(JNIEnv *env,
                                                                    jclass cls, jint kind)
{
    (void)env;
    (void)cls;
    salam_host_device_changed(kind);
}
