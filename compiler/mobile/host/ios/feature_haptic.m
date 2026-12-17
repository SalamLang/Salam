/* haptic: vibration patterns and predefined effects (see docs/design/DEVICE_APIS.md).
 * Core Haptics is linked only when the app plays patterns (SALAM_HOST_HAPTICS). */

#if SALAM_HOST_HAPTICS
#import <CoreHaptics/CoreHaptics.h>

static CHHapticEngine *haptic_engine;
static id<CHHapticAdvancedPatternPlayer> haptic_player;

static int haptic_rich(void)
{
    return CHHapticEngine.capabilitiesForHardware.supportsHaptics ? 1 : 0;
}

static CHHapticEngine *haptic_start_engine(void)
{
    if (haptic_engine == nil) {
        NSError *err = nil;
        haptic_engine = [[CHHapticEngine alloc] initAndReturnError:&err];
        if (haptic_engine == nil) {
            return nil;
        }
        haptic_engine.playsHapticsOnly = YES;
        haptic_engine.autoShutdownEnabled = YES;
        haptic_engine.resetHandler = ^{
            haptic_player = nil;
            [haptic_engine startAndReturnError:nil];
        };
    }
    if (![haptic_engine startAndReturnError:nil]) {
        return nil;
    }
    return haptic_engine;
}
#else
static int haptic_rich(void)
{
    return 0;
}
#endif

int salam_host_haptic_caps(void)
{
    return 1 | (haptic_rich() ? 6 : 0);
}

int salam_host_haptic_play(const double *values, int count, int looped)
{
    if (values == NULL || count <= 0) {
        return 0;
    }
#if SALAM_HOST_HAPTICS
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
            if (level > 0) {
                CHHapticEventParameter *pi = [[CHHapticEventParameter alloc] initWithParameterID:CHHapticEventParameterIDHapticIntensity value:(float)level];
                CHHapticEventParameter *ps = [[CHHapticEventParameter alloc] initWithParameterID:CHHapticEventParameterIDHapticSharpness value:(float)sharp];
                [events addObject:[[CHHapticEvent alloc] initWithEventType:CHHapticEventTypeHapticContinuous
                                                               parameters:@[ pi, ps ]
                                                             relativeTime:t / 1000.0
                                                                 duration:ms / 1000.0]];
            }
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
            if (haptic_player != nil) {
                [haptic_player stopAtTime:CHHapticTimeImmediate error:nil];
            }
            haptic_player = [engine createAdvancedPlayerWithPattern:pattern error:&err];
            haptic_player.loopEnabled = loop;
            haptic_player.loopEnd = total;
            [haptic_player startAtTime:CHHapticTimeImmediate error:nil];
        });
        return 1;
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
    dispatch_async(dispatch_get_main_queue(), ^{
        if (haptic_player != nil) {
            [haptic_player stopAtTime:CHHapticTimeImmediate error:nil];
            haptic_player = nil;
        }
    });
#endif
    return 1;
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
