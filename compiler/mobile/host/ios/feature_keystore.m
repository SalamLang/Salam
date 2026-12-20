/* keystore: signing keys kept by the Secure Enclave. A private key never leaves the system. See docs/design/DEVICE_APIS.md.
 * The simulator copies the Secure Enclave in software, so its keys are ordinary keychain keys and are reported as software. */

#include "salam_host_ios.h"

enum { KEYSTORE_UNKNOWN, KEYSTORE_SOFTWARE, KEYSTORE_HARDWARE, KEYSTORE_SECURE_ELEMENT };

int salam_host_keystore_supported(void)
{
    return 1;
}

int salam_host_keystore_level(void)
{
#if TARGET_OS_SIMULATOR
    return KEYSTORE_SOFTWARE;
#else
    return KEYSTORE_SECURE_ELEMENT;
#endif
}

int salam_host_keystore_can_confirm(void)
{
#if TARGET_OS_SIMULATOR
    return 0;
#else
    return [[LAContext new] canEvaluatePolicy:LAPolicyDeviceOwnerAuthentication error:nil] ? 1 : 0;
#endif
}

#if SALAM_HOST_KEYSTORE

#define KEYSTORE_CREATED 250
#define KEYSTORE_SIGNED 251
#define KEYSTORE_PREFIX @"salam.key."

enum {
    KEYSTORE_IDLE,
    KEYSTORE_WAITING,
    KEYSTORE_READY,
    KEYSTORE_CANCELLED,
    KEYSTORE_DENIED,
    KEYSTORE_NO_HARDWARE,
    KEYSTORE_EXISTS,
    KEYSTORE_MISSING,
    KEYSTORE_LOCKED,
    KEYSTORE_INVALIDATED,
    KEYSTORE_FAILED,
    KEYSTORE_CANNOT_CONFIRM
};

static pthread_mutex_t keystore_mu = PTHREAD_MUTEX_INITIALIZER;
static int keystore_create_now;
static int keystore_sign_now;
static NSString *keystore_signed;

static dispatch_queue_t keystore_queue(void)
{
    static dispatch_queue_t queue;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        queue = dispatch_queue_create("salam.keystore", DISPATCH_QUEUE_SERIAL);
    });
    return queue;
}

static NSString *keystore_string(const char *text)
{
    return (text != NULL ? [NSString stringWithUTF8String:text] : nil) ?: @"";
}

/* Static buffer of the caller, valid until its next call. */
static const char *keystore_copy(char **copy, NSString *text)
{
    free(*copy);
    *copy = strdup(text.UTF8String ?: "");
    return *copy != NULL ? *copy : "";
}

static NSMutableDictionary *keystore_query(NSString *name)
{
    NSMutableDictionary *q = [NSMutableDictionary new];
    q[(__bridge id)kSecClass] = (__bridge id)kSecClassKey;
    q[(__bridge id)kSecAttrKeyClass] = (__bridge id)kSecAttrKeyClassPrivate;
    if (name != nil) {
        q[(__bridge id)kSecAttrApplicationTag] = [[KEYSTORE_PREFIX stringByAppendingString:name] dataUsingEncoding:NSUTF8StringEncoding];
    }
    return q;
}

static OSStatus keystore_find(NSMutableDictionary *q, LAContext *context, CFTypeRef *out)
{
    q[(__bridge id)kSecUseAuthenticationContext] = context;
    return SecItemCopyMatching((__bridge CFDictionaryRef)q, out);
}

/* A context that never shows a question, for reading what is there. */
static LAContext *keystore_quiet(void)
{
    LAContext *context = [LAContext new];
    context.interactionNotAllowed = YES;
    return context;
}

static NSDictionary *keystore_attributes(NSString *name, OSStatus *status)
{
    NSMutableDictionary *q = keystore_query(name);
    q[(__bridge id)kSecReturnAttributes] = @YES;
    CFTypeRef out = NULL;
    *status = keystore_find(q, keystore_quiet(), &out);
    id found = CFBridgingRelease(out);
    return *status == errSecSuccess && [found isKindOfClass:NSDictionary.class] ? found : nil;
}

/* Read back from the key itself: what was asked for proves nothing. */
static int keystore_level_of(SecKeyRef key)
{
#if !TARGET_OS_SIMULATOR
    NSDictionary *attributes = CFBridgingRelease(SecKeyCopyAttributes(key));
    if (attributes == nil) {
        return KEYSTORE_UNKNOWN;
    }
    if ([attributes[(__bridge id)kSecAttrTokenID] isEqual:(__bridge id)kSecAttrTokenIDSecureEnclave]) {
        return KEYSTORE_SECURE_ELEMENT;
    }
#endif
    (void)key;
    return KEYSTORE_SOFTWARE;
}

static int keystore_status(OSStatus status)
{
    switch (status) {
    case errSecUserCanceled:
        return KEYSTORE_CANCELLED;
    case errSecAuthFailed:
        return KEYSTORE_DENIED;
    case errSecInteractionNotAllowed:
        return KEYSTORE_LOCKED;
    case errSecItemNotFound:
        return KEYSTORE_MISSING;
    default:
        return KEYSTORE_FAILED;
    }
}

static int keystore_problem(CFErrorRef problem)
{
    NSError *error = CFBridgingRelease(problem);
    if (![error.domain isEqualToString:@"com.apple.LocalAuthentication"]) {
        return keystore_status((OSStatus)error.code);
    }
    switch (error.code) {
    case LAErrorUserCancel:
    case LAErrorSystemCancel:
    case LAErrorAppCancel:
        return KEYSTORE_CANCELLED;
    case LAErrorAuthenticationFailed:
    case LAErrorBiometryLockout:
        return KEYSTORE_DENIED;
    case LAErrorPasscodeNotSet:
        return KEYSTORE_CANNOT_CONFIRM;
    case LAErrorNotInteractive:
        return KEYSTORE_LOCKED;
    default:
        return KEYSTORE_FAILED;
    }
}

static int keystore_generate(NSString *name, BOOL enclave, BOOL confirm, int *level)
{
    CFErrorRef problem = NULL;
    NSMutableDictionary *kept = [NSMutableDictionary new];
    kept[(__bridge id)kSecAttrIsPermanent] = @YES;
    kept[(__bridge id)kSecAttrApplicationTag] = [[KEYSTORE_PREFIX stringByAppendingString:name] dataUsingEncoding:NSUTF8StringEncoding];
    if (enclave) {
        SecAccessControlCreateFlags flags = kSecAccessControlPrivateKeyUsage | (confirm ? kSecAccessControlUserPresence : 0);
        CFStringRef when = confirm ? kSecAttrAccessibleWhenPasscodeSetThisDeviceOnly : kSecAttrAccessibleWhenUnlockedThisDeviceOnly;
        SecAccessControlRef control = SecAccessControlCreateWithFlags(NULL, when, flags, &problem);
        if (control == NULL) {
            return keystore_problem(problem);
        }
        kept[(__bridge id)kSecAttrAccessControl] = CFBridgingRelease(control);
    } else {
        kept[(__bridge id)kSecAttrAccessible] = (__bridge id)kSecAttrAccessibleWhenUnlockedThisDeviceOnly;
        kept[(__bridge id)kSecAttrIsExtractable] = @NO;
    }
    NSMutableDictionary *wanted = [NSMutableDictionary new];
    wanted[(__bridge id)kSecAttrKeyType] = (__bridge id)kSecAttrKeyTypeECSECPrimeRandom;
    wanted[(__bridge id)kSecAttrKeySizeInBits] = @256;
    wanted[(__bridge id)kSecPrivateKeyAttrs] = kept;
    if (enclave) {
        wanted[(__bridge id)kSecAttrTokenID] = (__bridge id)kSecAttrTokenIDSecureEnclave;
    }
    SecKeyRef key = SecKeyCreateRandomKey((__bridge CFDictionaryRef)wanted, &problem);
    if (key == NULL) {
        return keystore_problem(problem);
    }
    *level = keystore_level_of(key);
    CFRelease(key);
    return KEYSTORE_READY;
}

static int keystore_make(NSString *name, BOOL software, BOOL confirm)
{
    OSStatus status;
    (void)keystore_attributes(name, &status);
    if (status == errSecSuccess || status == errSecInteractionNotAllowed) {
        return KEYSTORE_EXISTS;
    }
    if (status != errSecItemNotFound) {
        return KEYSTORE_FAILED;
    }
    if (confirm && !salam_host_keystore_can_confirm()) {
        return KEYSTORE_CANNOT_CONFIRM;
    }
    int level = KEYSTORE_UNKNOWN;
#if TARGET_OS_SIMULATOR
    int state = software ? keystore_generate(name, NO, NO, &level) : KEYSTORE_NO_HARDWARE;
#else
    int state = keystore_generate(name, YES, confirm, &level);
    if (state == KEYSTORE_FAILED && software && !confirm) {
        state = keystore_generate(name, NO, NO, &level);
    }
#endif
    if (state != KEYSTORE_READY) {
        return state;
    }
    if (software || level >= KEYSTORE_HARDWARE) {
        return KEYSTORE_READY;
    }
    SecItemDelete((__bridge CFDictionaryRef)keystore_query(name));
    return KEYSTORE_NO_HARDWARE;
}

int salam_host_keystore_create(const char *name, int software, int confirm)
{
    NSString *key = keystore_string(name);
    pthread_mutex_lock(&keystore_mu);
    BOOL busy = keystore_create_now == KEYSTORE_WAITING;
    if (!busy) {
        keystore_create_now = KEYSTORE_WAITING;
    }
    pthread_mutex_unlock(&keystore_mu);
    if (busy) {
        return 0;
    }
    dispatch_async(keystore_queue(), ^{
        int state = keystore_make(key, software != 0, confirm != 0);
        pthread_mutex_lock(&keystore_mu);
        keystore_create_now = state;
        pthread_mutex_unlock(&keystore_mu);
        salam_host_post(SALAM_EV_DEVICE, KEYSTORE_CREATED, 0, 0, 0, 0, NULL);
    });
    return 1;
}

int salam_host_keystore_create_state(void)
{
    pthread_mutex_lock(&keystore_mu);
    int state = keystore_create_now;
    pthread_mutex_unlock(&keystore_mu);
    return state;
}

static int keystore_use(NSString *name, NSData *message, NSString *reason, NSString **signature)
{
    LAContext *context = [LAContext new];
    context.localizedReason = reason.length > 0 ? reason : @"Confirm it is you";
    NSMutableDictionary *q = keystore_query(name);
    q[(__bridge id)kSecReturnRef] = @YES;
    CFTypeRef found = NULL;
    OSStatus status = keystore_find(q, context, &found);
    if (status != errSecSuccess) {
        return keystore_status(status);
    }
    CFErrorRef problem = NULL;
    CFDataRef made = SecKeyCreateSignature((SecKeyRef)found, kSecKeyAlgorithmECDSASignatureMessageX962SHA256,
                                           (__bridge CFDataRef)message, &problem);
    CFRelease(found);
    if (made == NULL) {
        return keystore_problem(problem);
    }
    NSData *bytes = CFBridgingRelease(made);
    *signature = [bytes base64EncodedStringWithOptions:0];
    return KEYSTORE_READY;
}

int salam_host_keystore_sign(const char *name, const char *message, const char *reason)
{
    NSString *key = keystore_string(name);
    NSString *why = keystore_string(reason);
    NSData *data = [[NSData alloc] initWithBase64EncodedString:keystore_string(message) options:0];
    if (data == nil) {
        return 0;
    }
    pthread_mutex_lock(&keystore_mu);
    BOOL busy = keystore_sign_now == KEYSTORE_WAITING;
    if (!busy) {
        keystore_sign_now = KEYSTORE_WAITING;
        keystore_signed = nil;
    }
    pthread_mutex_unlock(&keystore_mu);
    if (busy) {
        return 0;
    }
    dispatch_async(keystore_queue(), ^{
        NSString *signature = nil;
        int state = keystore_use(key, data, why, &signature);
        pthread_mutex_lock(&keystore_mu);
        keystore_sign_now = state;
        keystore_signed = signature;
        pthread_mutex_unlock(&keystore_mu);
        salam_host_post(SALAM_EV_DEVICE, KEYSTORE_SIGNED, 0, 0, 0, 0, NULL);
    });
    return 1;
}

int salam_host_keystore_sign_state(void)
{
    pthread_mutex_lock(&keystore_mu);
    int state = keystore_sign_now;
    pthread_mutex_unlock(&keystore_mu);
    return state;
}

const char *salam_host_keystore_signature(void)
{
    static char *copy;
    pthread_mutex_lock(&keystore_mu);
    NSString *text = keystore_signed;
    pthread_mutex_unlock(&keystore_mu);
    return keystore_copy(&copy, text);
}

static NSString *keystore_public(SecKeyRef key)
{
    SecKeyRef open = SecKeyCopyPublicKey(key);
    if (open == NULL) {
        return @"";
    }
    NSData *point = CFBridgingRelease(SecKeyCopyExternalRepresentation(open, NULL));
    CFRelease(open);
    return [point base64EncodedStringWithOptions:0] ?: @"";
}

/* "level, confirm, public key"; empty when there is no such key, and level 0 while the phone is locked. */
const char *salam_host_keystore_info(const char *name)
{
    static char *copy;
    NSString *key = keystore_string(name);
    OSStatus status;
    NSDictionary *attributes = keystore_attributes(key, &status);
    if (attributes == nil && status != errSecInteractionNotAllowed) {
        return keystore_copy(&copy, @"");
    }
    NSMutableDictionary *q = keystore_query(key);
    q[(__bridge id)kSecReturnRef] = @YES;
    CFTypeRef found = NULL;
    if (keystore_find(q, keystore_quiet(), &found) != errSecSuccess || found == NULL) {
        return keystore_copy(&copy, @"0\x1f" @"0\x1f");
    }
    /* Only keys that ask are stored with this accessibility, and only they can hide their attributes from an unlocked phone. */
    BOOL confirm = attributes == nil ||
                   [attributes[(__bridge id)kSecAttrAccessible] isEqual:(__bridge id)kSecAttrAccessibleWhenPasscodeSetThisDeviceOnly];
    NSString *text = [NSString stringWithFormat:@"%d\x1f%d\x1f%@", keystore_level_of((SecKeyRef)found), confirm ? 1 : 0,
                                                keystore_public((SecKeyRef)found)];
    CFRelease(found);
    return keystore_copy(&copy, text);
}

const char *salam_host_keystore_list(void)
{
    static char *copy;
    NSMutableDictionary *q = keystore_query(nil);
    q[(__bridge id)kSecReturnAttributes] = @YES;
    q[(__bridge id)kSecMatchLimit] = (__bridge id)kSecMatchLimitAll;
    CFTypeRef out = NULL;
    OSStatus status = keystore_find(q, keystore_quiet(), &out);
    id found = CFBridgingRelease(out);
    NSMutableArray *names = [NSMutableArray new];
    if (status == errSecSuccess && [found isKindOfClass:NSArray.class]) {
        for (NSDictionary *item in found) {
            NSData *tag = item[(__bridge id)kSecAttrApplicationTag];
            NSString *text = [tag isKindOfClass:NSData.class] ? [[NSString alloc] initWithData:tag encoding:NSUTF8StringEncoding] : nil;
            if ([text hasPrefix:KEYSTORE_PREFIX]) {
                [names addObject:[text substringFromIndex:KEYSTORE_PREFIX.length]];
            }
        }
    }
    return keystore_copy(&copy, [names componentsJoinedByString:@"\x1e"]);
}

int salam_host_keystore_delete(const char *name)
{
    return SecItemDelete((__bridge CFDictionaryRef)keystore_query(keystore_string(name))) == errSecSuccess ? 1 : 0;
}

#else

int salam_host_keystore_create(const char *name, int software, int confirm)
{
    (void)name;
    (void)software;
    (void)confirm;
    return 0;
}

int salam_host_keystore_create_state(void)
{
    return 0;
}

int salam_host_keystore_sign(const char *name, const char *message, const char *reason)
{
    (void)name;
    (void)message;
    (void)reason;
    return 0;
}

int salam_host_keystore_sign_state(void)
{
    return 0;
}

const char *salam_host_keystore_signature(void)
{
    return "";
}

const char *salam_host_keystore_info(const char *name)
{
    (void)name;
    return "";
}

const char *salam_host_keystore_list(void)
{
    return "";
}

int salam_host_keystore_delete(const char *name)
{
    (void)name;
    return 0;
}

#endif
