/* ble: BLE GATT client for device.ble (docs/design/DEVICE_APIS.md).
 * The Kotlin side is ir.salamlang.host.Ble. Strings returned to Salam are
 * static buffers owned here and replaced by the next call of the same
 * function; the Salam side clones them. */

#define BLE_STR "Ljava/lang/String;"

enum {
    BLE_SUPPORTED,
    BLE_CONNECT,
    BLE_DISCONNECT,
    BLE_STATE,
    BLE_SERVICES,
    BLE_READ,
    BLE_WRITE,
    BLE_OP_STATE,
    BLE_VALUE,
    BLE_SUBSCRIBE,
    BLE_TAKE,
    BLE_REQUEST_MTU,
    BLE_MTU,
    BLE_REQUEST_RSSI,
    BLE_RSSI,
    BLE_SCAN,
    BLE_METHODS
};

static const char *const ble_names[BLE_METHODS][2] = {
    {"supported", "()Z"},
    {"connect", "(" BLE_STR ")Z"},
    {"disconnect", "(" BLE_STR ")Z"},
    {"state", "(" BLE_STR ")I"},
    {"services", "(" BLE_STR ")" BLE_STR},
    {"read", "(" BLE_STR BLE_STR BLE_STR ")Z"},
    {"write", "(" BLE_STR BLE_STR BLE_STR BLE_STR "Z)Z"},
    {"opState", "(" BLE_STR BLE_STR BLE_STR "I)I"},
    {"value", "(" BLE_STR BLE_STR BLE_STR ")" BLE_STR},
    {"subscribe", "(" BLE_STR BLE_STR BLE_STR "Z)Z"},
    {"take", "()" BLE_STR},
    {"requestMtu", "(" BLE_STR "I)Z"},
    {"mtu", "(" BLE_STR ")I"},
    {"requestRssi", "(" BLE_STR ")Z"},
    {"rssi", "(" BLE_STR ")I"},
    {"scan", "(" BLE_STR "I)Z"},
};

static jclass ble_cls;
static jmethodID ble_mids[BLE_METHODS];

typedef struct {
    JNIEnv *env;
    int attached;
    jmethodID mid;
    jstring s[4];
} ble_call;

static int ble_begin(ble_call *c, int method, const char *a, const char *b, const char *d, const char *e)
{
    const char *in[4] = {a, b, d, e};
    memset(c, 0, sizeof(*c));
    c->env = salam_jni_env(&c->attached);
    if (c->env == NULL) {
        return 0;
    }
    if (ble_cls == NULL) {
        ble_cls = salam_jni_class(c->env, "ir.salamlang.host.Ble");
        if (ble_cls == NULL) {
            return 0;
        }
    }
    if (ble_mids[method] == NULL) {
        ble_mids[method] = (*c->env)->GetStaticMethodID(c->env, ble_cls, ble_names[method][0], ble_names[method][1]);
        if ((*c->env)->ExceptionCheck(c->env)) {
            (*c->env)->ExceptionClear(c->env);
        }
        if (ble_mids[method] == NULL) {
            return 0;
        }
    }
    c->mid = ble_mids[method];
    for (int i = 0; i < 4; i++) {
        if (in[i] != NULL) {
            c->s[i] = salam_jni_str(c->env, in[i]);
            if (c->s[i] == NULL) {
                return 0;
            }
        }
    }
    return 1;
}

static void ble_end(ble_call *c)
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

static const char *ble_keep(ble_call *c, jstring js, char **copy)
{
    free(*copy);
    *copy = NULL;
    if (js != NULL) {
        if (!(*c->env)->ExceptionCheck(c->env)) {
            *copy = salam_jni_utf8(c->env, js);
        }
        (*c->env)->DeleteLocalRef(c->env, js);
    }
    return *copy != NULL ? *copy : "";
}

int salam_host_ble_supported(void)
{
    ble_call c;
    int r = 0;
    if (ble_begin(&c, BLE_SUPPORTED, NULL, NULL, NULL, NULL)) {
        r = (*c.env)->CallStaticBooleanMethod(c.env, ble_cls, c.mid) ? 1 : 0;
    }
    ble_end(&c);
    return r;
}

int salam_host_ble_scan(const char *filter, int seconds)
{
    ble_call c;
    int r = 0;
    if (ble_begin(&c, BLE_SCAN, filter, NULL, NULL, NULL)) {
        r = (*c.env)->CallStaticBooleanMethod(c.env, ble_cls, c.mid, c.s[0], (jint)seconds) ? 1 : 0;
    }
    ble_end(&c);
    return r;
}

static int ble_id_bool(int method, const char *id)
{
    ble_call c;
    int r = 0;
    if (ble_begin(&c, method, id, NULL, NULL, NULL)) {
        r = (*c.env)->CallStaticBooleanMethod(c.env, ble_cls, c.mid, c.s[0]) ? 1 : 0;
    }
    ble_end(&c);
    return r;
}

static int ble_id_int(int method, const char *id)
{
    ble_call c;
    int r = 0;
    if (ble_begin(&c, method, id, NULL, NULL, NULL)) {
        r = (*c.env)->CallStaticIntMethod(c.env, ble_cls, c.mid, c.s[0]);
    }
    ble_end(&c);
    return r;
}

int salam_host_ble_connect(const char *id)
{
    return ble_id_bool(BLE_CONNECT, id);
}

int salam_host_ble_disconnect(const char *id)
{
    return ble_id_bool(BLE_DISCONNECT, id);
}

int salam_host_ble_state(const char *id)
{
    return ble_id_int(BLE_STATE, id);
}

const char *salam_host_ble_services(const char *id)
{
    static char *copy;
    ble_call c;
    const char *r = "";
    if (ble_begin(&c, BLE_SERVICES, id, NULL, NULL, NULL)) {
        r = ble_keep(&c, (jstring)(*c.env)->CallStaticObjectMethod(c.env, ble_cls, c.mid, c.s[0]), &copy);
    }
    ble_end(&c);
    return r;
}

int salam_host_ble_read(const char *id, const char *service, const char *characteristic)
{
    ble_call c;
    int r = 0;
    if (ble_begin(&c, BLE_READ, id, service, characteristic, NULL)) {
        r = (*c.env)->CallStaticBooleanMethod(c.env, ble_cls, c.mid, c.s[0], c.s[1], c.s[2]) ? 1 : 0;
    }
    ble_end(&c);
    return r;
}

int salam_host_ble_write(const char *id, const char *service, const char *characteristic, const char *hex, int response)
{
    ble_call c;
    int r = 0;
    if (ble_begin(&c, BLE_WRITE, id, service, characteristic, hex)) {
        r = (*c.env)->CallStaticBooleanMethod(c.env, ble_cls, c.mid, c.s[0], c.s[1], c.s[2], c.s[3],
                                              (jboolean)(response ? JNI_TRUE : JNI_FALSE))
                ? 1
                : 0;
    }
    ble_end(&c);
    return r;
}

int salam_host_ble_op_state(const char *id, const char *service, const char *characteristic, int kind)
{
    ble_call c;
    int r = 0;
    if (ble_begin(&c, BLE_OP_STATE, id, service, characteristic, NULL)) {
        r = (*c.env)->CallStaticIntMethod(c.env, ble_cls, c.mid, c.s[0], c.s[1], c.s[2], (jint)kind);
    }
    ble_end(&c);
    return r;
}

const char *salam_host_ble_value(const char *id, const char *service, const char *characteristic)
{
    static char *copy;
    ble_call c;
    const char *r = "";
    if (ble_begin(&c, BLE_VALUE, id, service, characteristic, NULL)) {
        r = ble_keep(&c, (jstring)(*c.env)->CallStaticObjectMethod(c.env, ble_cls, c.mid, c.s[0], c.s[1], c.s[2]), &copy);
    }
    ble_end(&c);
    return r;
}

int salam_host_ble_subscribe(const char *id, const char *service, const char *characteristic, int enable)
{
    ble_call c;
    int r = 0;
    if (ble_begin(&c, BLE_SUBSCRIBE, id, service, characteristic, NULL)) {
        r = (*c.env)->CallStaticBooleanMethod(c.env, ble_cls, c.mid, c.s[0], c.s[1], c.s[2],
                                              (jboolean)(enable ? JNI_TRUE : JNI_FALSE))
                ? 1
                : 0;
    }
    ble_end(&c);
    return r;
}

const char *salam_host_ble_take(void)
{
    static char *copy;
    ble_call c;
    const char *r = "";
    if (ble_begin(&c, BLE_TAKE, NULL, NULL, NULL, NULL)) {
        r = ble_keep(&c, (jstring)(*c.env)->CallStaticObjectMethod(c.env, ble_cls, c.mid), &copy);
    }
    ble_end(&c);
    return r;
}

int salam_host_ble_request_mtu(const char *id, int size)
{
    ble_call c;
    int r = 0;
    if (ble_begin(&c, BLE_REQUEST_MTU, id, NULL, NULL, NULL)) {
        r = (*c.env)->CallStaticBooleanMethod(c.env, ble_cls, c.mid, c.s[0], (jint)size) ? 1 : 0;
    }
    ble_end(&c);
    return r;
}

int salam_host_ble_mtu(const char *id)
{
    return ble_id_int(BLE_MTU, id);
}

int salam_host_ble_request_rssi(const char *id)
{
    return ble_id_bool(BLE_REQUEST_RSSI, id);
}

int salam_host_ble_rssi(const char *id)
{
    return ble_id_int(BLE_RSSI, id);
}

JNIEXPORT void JNICALL Java_ir_salamlang_host_Ble_nativeEvent(JNIEnv *env, jclass cls, jint kind)
{
    (void)env;
    (void)cls;
    salam_host_device_changed(kind);
}
