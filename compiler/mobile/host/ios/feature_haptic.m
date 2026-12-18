/* haptic: vibration patterns and predefined effects (see docs/design/DEVICE_APIS.md).
 * Core Haptics is linked only when the app plays patterns (SALAM_HOST_HAPTICS). */

#include "salam_host_ios.h"

#if SALAM_HOST_HAPTICS
#import <CoreHaptics/CoreHaptics.h>

/* CHHapticEngine and its player, kept as id: Core Haptics needs iOS 13. */
static id haptic_engine;
static id haptic_player;

static int haptic_rich(void)
{
    if (@available(iOS 13.0, *)) {
        return CHHapticEngine.capabilitiesForHardware.supportsHaptics ? 1 : 0;
    }
    return 0;
}

API_AVAILABLE(ios(13.0))
static CHHapticEngine *haptic_start_engine(void)
{
    if (haptic_engine == nil) {
        NSError *err = nil;
        CHHapticEngine *e = [[CHHapticEngine alloc] initAndReturnError:&err];
        if (e == nil) {
            return nil;
        }
        e.playsHapticsOnly = YES;
        e.autoShutdownEnabled = YES;
        e.resetHandler = ^{
            dispatch_async(dispatch_get_main_queue(), ^{
                haptic_player = nil;
                [(CHHapticEngine *)haptic_engine startAndReturnError:nil];
            });
        };
        haptic_engine = e;
    }
    CHHapticEngine *engine = haptic_engine;
    if (![engine startAndReturnError:nil]) {
        return nil;
    }
    return engine;
}

API_AVAILABLE(ios(13.0))
static void haptic_stop_player(void)
{
    id<CHHapticAdvancedPatternPlayer> p = haptic_player;
    if (p != nil) {
        [p stopAtTime:CHHapticTimeImmediate error:nil];
    }
    haptic_player = nil;
}
#else
static int haptic_rich(void)
{
    return 0;
}
#endif

int salam_host_haptic_caps(void)
{
    if (haptic_rich()) {
        return 7;
    }
    return UIDevice.currentDevice.userInterfaceIdiom == UIUserInterfaceIdiomPhone ? 1 : 0;
}

int salam_host_haptic_play(const double *values, int count, int looped)
{
    if (values == NULL || count <= 0 || salam_host_haptic_caps() == 0) {
        return 0;
    }
#if SALAM_HOST_HAPTICS
    if (@available(iOS 13.0, *)) {
        if (haptic_rich()) {
            NSMutableArray<CHHapticEvent *> *events = [NSMutableArray array];
            double t = 0;
            for (int i = 0; i < count; i++) {
                double ms = values[i * 3];
                double level = values[i * 3 + 1];
                double sharp = values[i * 3 + 2];
                if (ms <= 0) {
                    continue;
                }
                CHHapticEventParameter *pi = [[CHHapticEventParameter alloc] initWithParameterID:CHHapticEventParameterIDHapticIntensity value:(float)level];
                CHHapticEventParameter *ps = [[CHHapticEventParameter alloc] initWithParameterID:CHHapticEventParameterIDHapticSharpness value:(float)sharp];
                [events addObject:[[CHHapticEvent alloc] initWithEventType:CHHapticEventTypeHapticContinuous
                                                                parameters:@[ pi, ps ]
                                                              relativeTime:t / 1000.0
                                                                  duration:ms / 1000.0]];
                t += ms;
            }
            if (events.count == 0) {
                return 0;
            }
            double total = t / 1000.0;
            BOOL loop = looped != 0;
            dispatch_async(dispatch_get_main_queue(), ^{
                CHHapticEngine *engine = haptic_start_engine();
                if (engine == nil) {
                    return;
                }
                NSError *err = nil;
                CHHapticPattern *pattern = [[CHHapticPattern alloc] initWithEvents:events parameters:@[] error:&err];
                if (pattern == nil) {
                    return;
                }
                haptic_stop_player();
                id<CHHapticAdvancedPatternPlayer> player = [engine createAdvancedPlayerWithPattern:pattern error:&err];
                if (player == nil) {
                    return;
                }
                player.loopEnabled = loop;
                player.loopEnd = total;
                [player startAtTime:CHHapticTimeImmediate error:nil];
                haptic_player = player;
            });
            return 1;
        }
    }
#endif
    int strong = 0;
    for (int i = 0; i < count; i++) {
        if (values[i * 3] > 0 && values[i * 3 + 1] > 0) {
            strong = values[i * 3 + 1] >= 0.7 ? 2 : (strong > 1 ? strong : 1);
        }
    }
    if (strong == 0) {
        return 0;
    }
    dispatch_async(dispatch_get_main_queue(), ^{
        UIImpactFeedbackGenerator *g = [[UIImpactFeedbackGenerator alloc] initWithStyle:strong == 2 ? UIImpactFeedbackStyleHeavy : UIImpactFeedbackStyleMedium];
        [g prepare];
        [g impactOccurred];
    });
    return 1;
}

int salam_host_haptic_stop(void)
{
#if SALAM_HOST_HAPTICS
    if (@available(iOS 13.0, *)) {
        dispatch_async(dispatch_get_main_queue(), ^{
            haptic_stop_player();
        });
    }
#endif
    return salam_host_haptic_caps() != 0;
}

static void haptic_impact(UIImpactFeedbackStyle style, double delay)
{
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(delay * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        UIImpactFeedbackGenerator *g = [[UIImpactFeedbackGenerator alloc] initWithStyle:style];
        [g prepare];
        [g impactOccurred];
    });
}

int salam_host_haptic_effect(int kind)
{
    if (!salam_host_haptic_stop()) {
        return 0;
    }
    switch (kind) {
    case 0:
        haptic_impact(UIImpactFeedbackStyleMedium, 0);
        return 1;
    case 1:
        haptic_impact(UIImpactFeedbackStyleMedium, 0);
        haptic_impact(UIImpactFeedbackStyleMedium, 0.1);
        return 1;
    case 2:
        haptic_impact(UIImpactFeedbackStyleHeavy, 0);
        return 1;
    case 3:
        dispatch_async(dispatch_get_main_queue(), ^{
            UISelectionFeedbackGenerator *g = [UISelectionFeedbackGenerator new];
            [g prepare];
            [g selectionChanged];
        });
        return 1;
    case 4:
    case 5:
    case 6:
        dispatch_async(dispatch_get_main_queue(), ^{
            UINotificationFeedbackGenerator *g = [UINotificationFeedbackGenerator new];
            [g prepare];
            [g notificationOccurred:kind == 4 ? UINotificationFeedbackTypeSuccess : kind == 5 ? UINotificationFeedbackTypeWarning : UINotificationFeedbackTypeError];
        });
        return 1;
    default:
        return 0;
    }
}
