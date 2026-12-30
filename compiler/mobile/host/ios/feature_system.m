/* system: a snapshot of the state of the phone (see docs/design/DEVICE_APIS.md),
 * in the same text the Android host returns. */

#include "salam_host_ios.h"

#if SALAM_HOST_SYSTEM
#include <time.h>

int salam_host_network(void);
int salam_host_network_known(void);

static double system_warned;

static double system_uptime(void)
{
    return (double)clock_gettime_nsec_np(CLOCK_MONOTONIC_RAW) / 1000000000.0;
}

static NSString *system_text(NSString *value)
{
    if (value == nil) {
        return @"";
    }
    return [[value componentsSeparatedByCharactersInSet:NSCharacterSet.controlCharacterSet]
        componentsJoinedByString:@" "];
}

static NSString *system_power(void)
{
    UIDevice *d = UIDevice.currentDevice;
    d.batteryMonitoringEnabled = YES;
    UIDeviceBatteryState state = d.batteryState;
    int source = state == UIDeviceBatteryStateUnknown ? 0 : state == UIDeviceBatteryStateUnplugged ? 2 : 1;
    int percent = d.batteryLevel < 0 ? -1 : (int)(d.batteryLevel * 100 + 0.5);
    return [NSString stringWithFormat:@"%d,%d,%d,%d", source, percent, state == UIDeviceBatteryStateCharging ? 1 : 0,
                                      NSProcessInfo.processInfo.lowPowerModeEnabled ? 1 : 0];
}

static int system_heat(void)
{
    switch (NSProcessInfo.processInfo.thermalState) {
    case NSProcessInfoThermalStateNominal:
        return 0;
    case NSProcessInfoThermalStateFair:
        return 1;
    case NSProcessInfoThermalStateSerious:
        return 3;
    default:
        return 4;
    }
}

static NSString *system_displays(void)
{
    NSMutableArray<NSString *> *all = [NSMutableArray array];
    for (UIScreen *screen in UIScreen.screens) {
        CGSize size = screen.bounds.size;
        CGFloat scale = screen.nativeScale;
        int primary = screen == UIScreen.mainScreen ? 1 : 0;
        NSUInteger at = all.count;
        [all addObject:[NSString stringWithFormat:@"%lu\x1f%@\x1f%d\x1f%d\x1f%d", (unsigned long)at,
                                                  primary ? @"screen" : @"external", (int)(size.width * scale + 0.5),
                                                  (int)(size.height * scale + 0.5), primary]];
    }
    return [all componentsJoinedByString:@"\x1e"];
}

const char *salam_host_system_read(void)
{
    static char *keep;
    static dispatch_once_t once;
    __block NSString *out = @"";
    void (^read)(void) = ^{
        dispatch_once(&once, ^{
            [NSNotificationCenter.defaultCenter addObserverForName:UIApplicationDidReceiveMemoryWarningNotification
                                                            object:nil
                                                             queue:NSOperationQueue.mainQueue
                                                        usingBlock:^(NSNotification *note) {
                                                            system_warned = system_uptime();
                                                        }];
        });
        [NSTimeZone resetSystemTimeZone];
        int low = system_warned > 0 && system_uptime() - system_warned < 10;
        int online = salam_host_network() > 0 || !salam_host_network_known();
        long long boot = (long long)((NSDate.date.timeIntervalSince1970 - system_uptime()) * 1000);
        out = [NSString stringWithFormat:@"p=%@\nt=%d\nd=%@\nk=%d\nm=%d\nn=%d\nl=%@\nz=%@\nc=%lld\n",
                                         system_power(), system_heat(), system_displays(),
                                         UIApplication.sharedApplication.protectedDataAvailable ? 0 : 1, low ? 2 : 1,
                                         online,
                                         system_text(NSLocale.preferredLanguages.firstObject),
                                         system_text(NSTimeZone.systemTimeZone.name), boot];
    };
    if (NSThread.isMainThread) {
        read();
    } else {
        dispatch_sync(dispatch_get_main_queue(), read);
    }
    free(keep);
    keep = strdup(out.UTF8String);
    return keep != NULL ? keep : "";
}
#endif
