/* rfcomm: Classic Bluetooth serial links for device.rfcomm (docs/design/DEVICE_APIS.md).
 * The Kotlin side is ir.salamlang.host.Rfcomm. Strings returned to Salam are
 * static buffers owned here and replaced by the next call of the same
 * function; the Salam side clones them. */

#define RFCOMM_STR "Ljava/lang/String;"

static jclass rfcomm_cls;

typedef struct {
    JNIEnv *env;
    int attached;
    jmethodID mid;
    jstring s[4];
} rfcomm_call;

static int rfcomm_begin(rfcomm_call *c, jmethodID *mid, const char *name, const char *sig,
                        const char *const *in, int n)
{
    memset(c, 0, sizeof(*c));
    c->env = salam_jni_env(&c->attached);
    if (c->env == NULL) {
        return 0;
    }
    if (rfcomm_cls == NULL) {
        rfcomm_cls = salam_jni_class(c->env, "ir.salamlang.host.Rfcomm");
        if (rfcomm_cls == NULL) {
            return 0;
        }
    }
    if (*mid == NULL) {
        *mid = (*c->env)->GetStaticMethodID(c->env, rfcomm_cls, name, sig);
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

static void rfcomm_end(rfcomm_call *c)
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

static int rfcomm_number(const char *name, const char *sig, jmethodID *mid,
                         const char *const *in, int n, jint last)
{
    rfcomm_call c;
    int r = 0;
    if (rfcomm_begin(&c, mid, name, sig, in, n)) {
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
            r = (*c.env)->CallStaticIntMethodA(c.env, rfcomm_cls, c.mid, v);
        } else {
            r = (*c.env)->CallStaticBooleanMethodA(c.env, rfcomm_cls, c.mid, v) ? 1 : 0;
        }
        if ((*c.env)->ExceptionCheck(c.env)) {
            r = 0;
        }
    }
    rfcomm_end(&c);
    return r;
}

static const char *rfcomm_text(const char *name, const char *sig, jmethodID *mid,
                               const char *const *in, int n, char **copy)
{
    rfcomm_call c;
    free(*copy);
    *copy = NULL;
    if (rfcomm_begin(&c, mid, name, sig, in, n)) {
        jvalue v[4];
        for (int i = 0; i < n; i++) {
            v[i].l = c.s[i];
        }
        jstring js =
            (jstring)(*c.env)->CallStaticObjectMethodA(c.env, rfcomm_cls, c.mid, v);
        if (js != NULL && !(*c.env)->ExceptionCheck(c.env)) {
            *copy = salam_jni_utf8(c.env, js);
            (*c.env)->DeleteLocalRef(c.env, js);
        }
    }
    rfcomm_end(&c);
    return *copy != NULL ? *copy : "";
}

int salam_host_rfcomm_supported(void)
{
    static jmethodID mid;
    return rfcomm_number("supported", "()Z", &mid, NULL, 0, 0);
}

const char *salam_host_rfcomm_paired(void)
{
    static jmethodID mid;
    static _Thread_local char *copy;
    return rfcomm_text("paired", "()" RFCOMM_STR, &mid, NULL, 0, &copy);
}

int salam_host_rfcomm_discover(int seconds)
{
    static jmethodID mid;
    return rfcomm_number("discover", "(I)Z", &mid, NULL, 0, seconds);
}

int salam_host_rfcomm_stop_discover(void)
{
    static jmethodID mid;
    return rfcomm_number("stopDiscover", "()Z", &mid, NULL, 0, 0);
}

int salam_host_rfcomm_discovering(void)
{
    static jmethodID mid;
    return rfcomm_number("discovering", "()Z", &mid, NULL, 0, 0);
}

const char *salam_host_rfcomm_found(void)
{
    static jmethodID mid;
    static _Thread_local char *copy;
    return rfcomm_text("found", "()" RFCOMM_STR, &mid, NULL, 0, &copy);
}

int salam_host_rfcomm_discoverable(int seconds)
{
    static jmethodID mid;
    return rfcomm_number("discoverable", "(I)Z", &mid, NULL, 0, seconds);
}

int salam_host_rfcomm_is_discoverable(void)
{
    static jmethodID mid;
    return rfcomm_number("isDiscoverable", "()Z", &mid, NULL, 0, 0);
}

int salam_host_rfcomm_listen(const char *name, const char *service, int secure)
{
    static jmethodID mid;
    const char *in[] = {name, service};
    return rfcomm_number("listen", "(" RFCOMM_STR RFCOMM_STR "Z)Z", &mid, in, 2, secure);
}

int salam_host_rfcomm_stop_listen(void)
{
    static jmethodID mid;
    return rfcomm_number("stopListen", "()Z", &mid, NULL, 0, 0);
}

int salam_host_rfcomm_listening(void)
{
    static jmethodID mid;
    return rfcomm_number("listening", "()I", &mid, NULL, 0, 0);
}

int salam_host_rfcomm_connect(const char *id, const char *service, int secure)
{
    static jmethodID mid;
    const char *in[] = {id, service};
    return rfcomm_number("connect", "(" RFCOMM_STR RFCOMM_STR "Z)Z", &mid, in, 2, secure);
}

int salam_host_rfcomm_state(const char *id)
{
    static jmethodID mid;
    const char *in[] = {id};
    return rfcomm_number("state", "(" RFCOMM_STR ")I", &mid, in, 1, 0);
}

const char *salam_host_rfcomm_peers(void)
{
    static jmethodID mid;
    static _Thread_local char *copy;
    return rfcomm_text("peers", "()" RFCOMM_STR, &mid, NULL, 0, &copy);
}

int salam_host_rfcomm_send(const char *id, const char *data)
{
    static jmethodID mid;
    const char *in[] = {id, data};
    return rfcomm_number("send", "(" RFCOMM_STR RFCOMM_STR ")Z", &mid, in, 2, 0);
}

int salam_host_rfcomm_close(const char *id)
{
    static jmethodID mid;
    const char *in[] = {id};
    return rfcomm_number("close", "(" RFCOMM_STR ")Z", &mid, in, 1, 0);
}

const char *salam_host_rfcomm_take(void)
{
    static jmethodID mid;
    static _Thread_local char *copy;
    return rfcomm_text("take", "()" RFCOMM_STR, &mid, NULL, 0, &copy);
}

JNIEXPORT void JNICALL Java_ir_salamlang_host_Rfcomm_nativeEvent(JNIEnv *env, jclass cls,
                                                                 jint kind)
{
    (void)env;
    (void)cls;
    salam_host_device_changed(kind);
}
