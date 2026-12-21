/* authsession: a sign-in page in ASWebAuthenticationSession and the redirect it returns. See docs/design/DEVICE_APIS.md. */

#include "salam_host_ios.h"

#if SALAM_HOST_AUTHSESSION
#import <AuthenticationServices/AuthenticationServices.h>

#define AUTHSESSION_EVENT 270

enum { AUTH_IDLE, AUTH_RUNNING, AUTH_DONE, AUTH_CANCELLED, AUTH_FAILED };

@interface SalamAuthAnchor : NSObject <ASWebAuthenticationPresentationContextProviding>
@end

@implementation SalamAuthAnchor
- (ASPresentationAnchor)presentationAnchorForWebAuthenticationSession:(ASWebAuthenticationSession *)session
{
    (void)session;
    UIWindow *w = top_controller().view.window;
    return w != nil ? w : [UIWindow new];
}
@end

static pthread_mutex_t auth_mu = PTHREAD_MUTEX_INITIALIZER;
static int auth_state;
static int auth_gen;
static NSString *auth_result;
static NSString *auth_error;
static NSURL *auth_callback;
static ASWebAuthenticationSession *auth_session;
static SalamAuthAnchor *auth_anchor;

static void auth_post(void)
{
    salam_host_post(SALAM_EV_DEVICE, AUTHSESSION_EVENT, 0, 0, 0, 0, NULL);
}

static NSString *auth_lower(NSString *s)
{
    return s != nil ? s.lowercaseString : @"";
}

/* The whole scheme, host, port and path must match; a longer host or path is a different place. */
static BOOL auth_same(NSURL *a, NSURL *b)
{
    if (a == nil || b == nil) {
        return NO;
    }
    NSString *pa = a.path != nil ? a.path : @"";
    NSString *pb = b.path != nil ? b.path : @"";
    BOOL ports = (a.port == nil && b.port == nil) || [a.port isEqualToNumber:b.port];
    return [auth_lower(a.scheme) isEqualToString:auth_lower(b.scheme)] &&
           [auth_lower(a.host) isEqualToString:auth_lower(b.host)] && ports && [pa isEqualToString:pb];
}

static void auth_finish(int gen, NSURL *back, NSError *err)
{
    pthread_mutex_lock(&auth_mu);
    if (gen != auth_gen || auth_state != AUTH_RUNNING) {
        pthread_mutex_unlock(&auth_mu);
        return;
    }
    if (err != nil) {
        BOOL closed = err.code == ASWebAuthenticationSessionErrorCodeCanceledLogin &&
                      [err.domain isEqualToString:@"com.apple.AuthenticationServices.WebAuthenticationSession"];
        auth_state = closed ? AUTH_CANCELLED : AUTH_FAILED;
        auth_error = closed ? @"" : @"the sign-in page stopped with an error";
    } else if (auth_same(back, auth_callback)) {
        auth_state = AUTH_DONE;
        auth_result = back.absoluteString;
    } else {
        auth_state = AUTH_FAILED;
        auth_error = @"the redirect did not match the callback";
    }
    auth_session = nil;
    pthread_mutex_unlock(&auth_mu);
    auth_post();
}

int salam_host_authsession_supported(void)
{
    return 1;
}

int salam_host_authsession_start(const char *url, const char *callback, int ephemeral)
{
    NSURL *page = [NSURL URLWithString:[NSString stringWithUTF8String:url != NULL ? url : ""]];
    NSURL *back = [NSURL URLWithString:[NSString stringWithUTF8String:callback != NULL ? callback : ""]];
    NSString *scheme = auth_lower(back.scheme);
    if (page == nil || ![auth_lower(page.scheme) isEqualToString:@"https"] || page.host.length == 0 || back == nil ||
        scheme.length == 0 || [scheme isEqualToString:@"http"] || [scheme isEqualToString:@"https"]) {
        return 0;
    }
    pthread_mutex_lock(&auth_mu);
    if (auth_state == AUTH_RUNNING) {
        pthread_mutex_unlock(&auth_mu);
        return 0;
    }
    int gen = ++auth_gen;
    auth_state = AUTH_RUNNING;
    auth_result = @"";
    auth_error = @"";
    auth_callback = back;
    pthread_mutex_unlock(&auth_mu);
    __block BOOL shown = NO;
    run_main_sync(^{
        if (auth_anchor == nil) {
            auth_anchor = [SalamAuthAnchor new];
        }
        ASWebAuthenticationSession *s =
            [[ASWebAuthenticationSession alloc] initWithURL:page
                                          callbackURLScheme:scheme
                                          completionHandler:^(NSURL *got, NSError *err) {
                                              auth_finish(gen, got, err);
                                          }];
        if (@available(iOS 13.0, *)) {
            s.presentationContextProvider = auth_anchor;
            s.prefersEphemeralWebBrowserSession = ephemeral != 0;
        }
        pthread_mutex_lock(&auth_mu);
        auth_session = s;
        pthread_mutex_unlock(&auth_mu);
        shown = [s start];
    });
    if (!shown) {
        pthread_mutex_lock(&auth_mu);
        if (gen == auth_gen && auth_state == AUTH_RUNNING) {
            auth_state = AUTH_FAILED;
            auth_error = @"the sign-in page could not be shown";
            auth_session = nil;
        }
        pthread_mutex_unlock(&auth_mu);
        auth_post();
        return 0;
    }
    return 1;
}

int salam_host_authsession_status(void)
{
    pthread_mutex_lock(&auth_mu);
    int s = auth_state;
    pthread_mutex_unlock(&auth_mu);
    return s;
}

/* The texts below are static buffers, valid until the next call of the same function. */
static const char *auth_keep(NSString *s, char **copy)
{
    free(*copy);
    *copy = strdup(s != nil ? s.UTF8String : "");
    return *copy != NULL ? *copy : "";
}

const char *salam_host_authsession_result(void)
{
    static char *copy;
    pthread_mutex_lock(&auth_mu);
    NSString *s = auth_state == AUTH_DONE ? auth_result : @"";
    pthread_mutex_unlock(&auth_mu);
    return auth_keep(s, &copy);
}

const char *salam_host_authsession_error(void)
{
    static char *copy;
    pthread_mutex_lock(&auth_mu);
    NSString *s = auth_state == AUTH_FAILED ? auth_error : @"";
    pthread_mutex_unlock(&auth_mu);
    return auth_keep(s, &copy);
}

void salam_host_authsession_cancel(void)
{
    pthread_mutex_lock(&auth_mu);
    if (auth_state != AUTH_RUNNING) {
        pthread_mutex_unlock(&auth_mu);
        return;
    }
    auth_state = AUTH_CANCELLED;
    auth_gen++;
    ASWebAuthenticationSession *s = auth_session;
    auth_session = nil;
    pthread_mutex_unlock(&auth_mu);
    dispatch_async(dispatch_get_main_queue(), ^{
        [s cancel];
    });
    auth_post();
}
#else
int salam_host_authsession_supported(void)
{
    return 0;
}

int salam_host_authsession_start(const char *url, const char *callback, int ephemeral)
{
    (void)url;
    (void)callback;
    (void)ephemeral;
    return 0;
}

int salam_host_authsession_status(void)
{
    return 0;
}

const char *salam_host_authsession_result(void)
{
    return "";
}

const char *salam_host_authsession_error(void)
{
    return "";
}

void salam_host_authsession_cancel(void)
{
}
#endif
