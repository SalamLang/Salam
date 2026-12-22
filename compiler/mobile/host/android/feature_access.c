/* accessibility: the page's accessibility tree for TalkBack. The Kotlin side is Access.kt.
 * The app thread pushes a text snapshot of the tree; actions come back through a small
 * queue that the app thread drains. */

#define AX_CAP 16

static pthread_mutex_t ax_mu = PTHREAD_MUTEX_INITIALIZER;
static int ax_on;
static int ax_turns;
static int ax_head;
static int ax_count;
static struct {
    int id;
    int code;
    char *text;
} ax_queue[AX_CAP];
static char *ax_text;
static jclass ax_cls;

int salam_host_access_on(void)
{
    pthread_mutex_lock(&ax_mu);
    int on = ax_on;
    pthread_mutex_unlock(&ax_mu);
    return on;
}

void salam_host_access_update(const char *tree)
{
    int attached;
    JNIEnv *env = salam_jni_env(&attached);
    if (env == NULL) {
        return;
    }
    if (ax_cls == NULL) {
        ax_cls = salam_jni_class(env, "ir.salamlang.host.Access");
    }
    jmethodID mid = ax_cls != NULL ? (*env)->GetStaticMethodID(env, ax_cls, "update", "(Ljava/lang/String;)V") : NULL;
    jstring s = mid != NULL ? jstring_from_utf8(env, tree) : NULL;
    if (s != NULL) {
        (*env)->CallStaticVoidMethod(env, ax_cls, mid, s);
        (*env)->DeleteLocalRef(env, s);
    }
    if ((*env)->ExceptionCheck(env)) {
        (*env)->ExceptionClear(env);
    }
    salam_jni_done(attached);
}

int salam_host_access_next(double *out)
{
    pthread_mutex_lock(&ax_mu);
    free(ax_text);
    ax_text = NULL;
    int has = ax_count > 0;
    if (has) {
        out[0] = ax_queue[ax_head].id;
        out[1] = ax_queue[ax_head].code;
        ax_text = ax_queue[ax_head].text;
        ax_head = (ax_head + 1) % AX_CAP;
        ax_count--;
    }
    pthread_mutex_unlock(&ax_mu);
    return has;
}

const char *salam_host_access_text(void)
{
    return ax_text != NULL ? ax_text : "";
}

JNIEXPORT void JNICALL Java_ir_salamlang_host_Access_nativeOn(JNIEnv *env, jclass cls, jboolean on)
{
    (void)env;
    (void)cls;
    pthread_mutex_lock(&ax_mu);
    ax_on = on ? ax_turns++ % 1000000 + 1 : 0;
    pthread_mutex_unlock(&ax_mu);
    salam_host_post(SALAM_EV_DEVICE, 90, 0, 0, 0, 0, NULL);
}

JNIEXPORT void JNICALL Java_ir_salamlang_host_Access_nativeAction(JNIEnv *env, jclass cls, jint id, jint code, jstring text)
{
    (void)cls;
    char *u = utf8_from_jstring(env, text);
    pthread_mutex_lock(&ax_mu);
    if (ax_count < AX_CAP) {
        int at = (ax_head + ax_count) % AX_CAP;
        ax_queue[at].id = id;
        ax_queue[at].code = code;
        ax_queue[at].text = u;
        u = NULL;
        ax_count++;
    }
    pthread_mutex_unlock(&ax_mu);
    free(u);
    salam_host_post(SALAM_EV_DEVICE, 90, 0, 0, 0, 0, NULL);
}
