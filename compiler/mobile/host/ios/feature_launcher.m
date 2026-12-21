/* launcher: app shortcuts and the number on the icon. See docs/design/DEVICE_APIS.md. */

#include "salam_host_ios.h"

#if SALAM_HOST_LAUNCHER
#define LAUNCHER_SHORTCUT 231

static pthread_mutex_t launcher_mu = PTHREAD_MUTEX_INITIALIZER;
static NSString *launcher_link;
static int launcher_opened;

BOOL salam_ios_shortcut(UIApplicationShortcutItem *item, int launch)
{
    if (item.type.length == 0) {
        return NO;
    }
    pthread_mutex_lock(&launcher_mu);
    launcher_link = [item.type copy];
    launcher_opened++;
    pthread_mutex_unlock(&launcher_mu);
    if (!launch) {
        salam_host_post(SALAM_EV_DEVICE, LAUNCHER_SHORTCUT, 0, 0, 0, 0, NULL);
    }
    return YES;
}

int salam_host_launcher_shortcut_count(void)
{
    pthread_mutex_lock(&launcher_mu);
    int n = launcher_opened;
    pthread_mutex_unlock(&launcher_mu);
    return n;
}

/* Static buffer, valid until the next call. */
const char *salam_host_launcher_shortcut(void)
{
    static char out[4096];
    pthread_mutex_lock(&launcher_mu);
    if (launcher_link == nil || ![launcher_link getCString:out maxLength:sizeof out encoding:NSUTF8StringEncoding]) {
        out[0] = 0;
    }
    pthread_mutex_unlock(&launcher_mu);
    return out;
}

/* One record per shortcut: link, label. An empty list takes all of them away. */
int salam_host_launcher_set_shortcuts(const char *list)
{
    NSString *text = [NSString stringWithUTF8String:list];
    if (text == nil) {
        return 0;
    }
    NSMutableArray<UIApplicationShortcutItem *> *items = [NSMutableArray array];
    for (NSString *row in [text componentsSeparatedByString:@"\x1e"]) {
        NSArray<NSString *> *f = [row componentsSeparatedByString:@"\x1f"];
        if (f.count == 2 && f[0].length > 0 && f[1].length > 0 && items.count < 4) {
            [items addObject:[[UIApplicationShortcutItem alloc] initWithType:f[0] localizedTitle:f[1]]];
        }
    }
    dispatch_async(dispatch_get_main_queue(), ^{
        UIApplication.sharedApplication.shortcutItems = items;
    });
    return 1;
}

/* iOS shows the number only with the notification permission. */
int salam_host_launcher_badge(int n)
{
    NSInteger shown = n > 0 ? n : 0;
    dispatch_async(dispatch_get_main_queue(), ^{
        if (@available(iOS 16.0, *)) {
            [UNUserNotificationCenter.currentNotificationCenter setBadgeCount:shown withCompletionHandler:nil];
        } else {
            UIApplication.sharedApplication.applicationIconBadgeNumber = shown;
        }
    });
    return 1;
}
#else
BOOL salam_ios_shortcut(UIApplicationShortcutItem *item, int launch)
{
    (void)item;
    (void)launch;
    return NO;
}
#endif
