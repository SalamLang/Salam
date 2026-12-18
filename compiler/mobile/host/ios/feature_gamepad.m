/* gamepad: controllers through GameController (see docs/design/DEVICE_APIS.md).
 * The newest values are kept here and one SALAM_EV_DEVICE is posted per frame
 * at most. build-ios-app.sh sets SALAM_HOST_GAMEPAD and links GameController
 * and CoreHaptics when the app calls these functions. */

#include "salam_host_ios.h"

#if SALAM_HOST_GAMEPAD
#import <CoreHaptics/CoreHaptics.h>
#import <GameController/GameController.h>

#define GAMEPAD_EVENT 190
#define GAMEPAD_SLOTS 16
#define GAMEPAD_BUTTONS 17
#define GAMEPAD_STANDARD 21
#define GAMEPAD_RAW_AXES_AT 85
#define GAMEPAD_STRIDE 117
#define GAMEPAD_FRAME_NS (16 * NSEC_PER_MSEC)

@interface SalamGamepad : NSObject
@property(nonatomic, strong) GCController *controller;
@property(nonatomic, strong) NSString *key;
@property(nonatomic, strong) id engine;
@property(nonatomic, strong) id player;
@end

@implementation SalamGamepad
@end

static pthread_mutex_t gamepad_mu = PTHREAD_MUTEX_INITIALIZER;
static char *gamepad_records;
static char *gamepad_handed;
static char gamepad_keys[GAMEPAD_SLOTS][16];
static double gamepad_values[GAMEPAD_SLOTS][GAMEPAD_STRIDE];
static int gamepad_flags;
static int gamepad_posted;
static int gamepad_flushing;
static int gamepad_running;
static int gamepad_session;
static int gamepad_count;
static NSMutableArray<SalamGamepad *> *gamepad_all;
static id gamepad_added;
static id gamepad_removed;

static void gamepad_flush(void)
{
    pthread_mutex_lock(&gamepad_mu);
    gamepad_flushing = 0;
    int post = gamepad_running && gamepad_flags != 0 && !gamepad_posted;
    if (post) {
        gamepad_posted = 1;
    }
    pthread_mutex_unlock(&gamepad_mu);
    if (post) {
        salam_host_post(SALAM_EV_DEVICE, GAMEPAD_EVENT, 0, 0, 0, 0, NULL);
    }
}

static void gamepad_flush_soon(void)
{
    pthread_mutex_lock(&gamepad_mu);
    int schedule = !gamepad_flushing;
    gamepad_flushing = 1;
    pthread_mutex_unlock(&gamepad_mu);
    if (schedule) {
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)GAMEPAD_FRAME_NS), dispatch_get_main_queue(), ^{
            gamepad_flush();
        });
    }
}

static int gamepad_slot(const char *key)
{
    for (int i = 0; key[0] != 0 && i < GAMEPAD_SLOTS; i++) {
        if (strcmp(gamepad_keys[i], key) == 0) {
            return i;
        }
    }
    return -1;
}

static void gamepad_store(SalamGamepad *one)
{
    GCExtendedGamepad *p = one.controller.extendedGamepad;
    if (p == nil) {
        return;
    }
    double v[GAMEPAD_STRIDE];
    memset(v, 0, sizeof(v));
    v[0] = p.buttonA.value;
    v[1] = p.buttonB.value;
    v[2] = p.buttonX.value;
    v[3] = p.buttonY.value;
    v[4] = p.leftShoulder.value;
    v[5] = p.rightShoulder.value;
    v[6] = p.leftTrigger.value;
    v[7] = p.rightTrigger.value;
    if (@available(iOS 12.1, *)) {
        v[10] = p.leftThumbstickButton.value;
        v[11] = p.rightThumbstickButton.value;
    }
    if (@available(iOS 13.0, *)) {
        v[8] = p.buttonOptions.value;
        v[9] = p.buttonMenu.value;
    }
    if (@available(iOS 14.0, *)) {
        v[16] = p.buttonHome.value;
    }
    v[12] = p.dpad.up.value;
    v[13] = p.dpad.down.value;
    v[14] = p.dpad.left.value;
    v[15] = p.dpad.right.value;
    v[17] = p.leftThumbstick.xAxis.value;
    v[18] = -p.leftThumbstick.yAxis.value;
    v[19] = p.rightThumbstick.xAxis.value;
    v[20] = -p.rightThumbstick.yAxis.value;
    for (int i = 0; i < GAMEPAD_BUTTONS; i++) {
        v[GAMEPAD_STANDARD + i] = v[i];
    }
    for (int i = GAMEPAD_BUTTONS; i < GAMEPAD_STANDARD; i++) {
        v[GAMEPAD_RAW_AXES_AT + i - GAMEPAD_BUTTONS] = v[i];
    }
    pthread_mutex_lock(&gamepad_mu);
    int i = gamepad_slot(one.key.UTF8String);
    if (gamepad_running && i >= 0) {
        memcpy(gamepad_values[i], v, sizeof(v));
        gamepad_flags |= 1;
    }
    pthread_mutex_unlock(&gamepad_mu);
    gamepad_flush_soon();
}

static NSString *gamepad_clean(NSString *s)
{
    if (s == nil) {
        return @"Controller";
    }
    return [[s componentsSeparatedByCharactersInSet:[NSCharacterSet controlCharacterSet]] componentsJoinedByString:@" "];
}

static int gamepad_can_rumble(GCController *c)
{
    if (@available(iOS 14.0, *)) {
        return c.haptics != nil ? 1 : 0;
    }
    return 0;
}

static void gamepad_tell(void)
{
    NSMutableArray<NSString *> *rows = [NSMutableArray array];
    for (SalamGamepad *one in gamepad_all) {
        NSArray<NSString *> *fields = @[
            one.key, gamepad_clean(one.controller.vendorName), @"0", @"0", @"1",
            gamepad_can_rumble(one.controller) ? @"1" : @"0", @"17", @"4"
        ];
        [rows addObject:[fields componentsJoinedByString:@"\x1f"]];
    }
    const char *text = [rows componentsJoinedByString:@"\x1e"].UTF8String;
    pthread_mutex_lock(&gamepad_mu);
    free(gamepad_records);
    gamepad_records = strdup(text != NULL ? text : "");
    memset(gamepad_keys, 0, sizeof(gamepad_keys));
    memset(gamepad_values, 0, sizeof(gamepad_values));
    int i = 0;
    for (SalamGamepad *one in gamepad_all) {
        if (i < GAMEPAD_SLOTS) {
            strlcpy(gamepad_keys[i], one.key.UTF8String, sizeof(gamepad_keys[i]));
            i++;
        }
    }
    gamepad_flags = 3;
    pthread_mutex_unlock(&gamepad_mu);
    for (SalamGamepad *one in gamepad_all) {
        gamepad_store(one);
    }
    gamepad_flush_soon();
}

static void gamepad_add(GCController *c)
{
    if (c == nil || c.extendedGamepad == nil) {
        return;
    }
    for (SalamGamepad *one in gamepad_all) {
        if (one.controller == c) {
            return;
        }
    }
    SalamGamepad *one = [SalamGamepad new];
    one.controller = c;
    one.key = [NSString stringWithFormat:@"gc%d", ++gamepad_count];
    [gamepad_all addObject:one];
    __weak SalamGamepad *weak = one;
    c.handlerQueue = dispatch_get_main_queue();
    c.extendedGamepad.valueChangedHandler = ^(GCExtendedGamepad *pad, GCControllerElement *element) {
        (void)pad;
        (void)element;
        SalamGamepad *now = weak;
        if (now != nil) {
            gamepad_store(now);
        }
    };
}

static void gamepad_quiet(SalamGamepad *one)
{
    if (@available(iOS 14.0, *)) {
        if (one.player != nil) {
            [(id<CHHapticPatternPlayer>)one.player stopAtTime:CHHapticTimeImmediate error:nil];
        }
        if (one.engine != nil) {
            [(CHHapticEngine *)one.engine stopWithCompletionHandler:nil];
        }
    }
    one.player = nil;
    one.engine = nil;
}

static void gamepad_forget(GCController *c)
{
    for (SalamGamepad *one in [gamepad_all copy]) {
        if (one.controller == c) {
            c.extendedGamepad.valueChangedHandler = nil;
            gamepad_quiet(one);
            [gamepad_all removeObject:one];
        }
    }
}

static void gamepad_end_main(void)
{
    NSNotificationCenter *center = [NSNotificationCenter defaultCenter];
    if (gamepad_added != nil) {
        [center removeObserver:gamepad_added];
        gamepad_added = nil;
    }
    if (gamepad_removed != nil) {
        [center removeObserver:gamepad_removed];
        gamepad_removed = nil;
    }
    for (SalamGamepad *one in [gamepad_all copy]) {
        gamepad_forget(one.controller);
    }
}

static int gamepad_is_current(int session)
{
    pthread_mutex_lock(&gamepad_mu);
    int ok = session == gamepad_session;
    pthread_mutex_unlock(&gamepad_mu);
    return ok;
}

static void gamepad_begin_main(int session)
{
    if (!gamepad_is_current(session)) {
        return;
    }
    gamepad_end_main();
    if (gamepad_all == nil) {
        gamepad_all = [NSMutableArray array];
    }
    NSNotificationCenter *center = [NSNotificationCenter defaultCenter];
    gamepad_added = [center addObserverForName:GCControllerDidConnectNotification
                                        object:nil
                                         queue:[NSOperationQueue mainQueue]
                                    usingBlock:^(NSNotification *note) {
                                        if (gamepad_is_current(session)) {
                                            gamepad_add((GCController *)note.object);
                                            gamepad_tell();
                                        }
                                    }];
    gamepad_removed = [center addObserverForName:GCControllerDidDisconnectNotification
                                          object:nil
                                           queue:[NSOperationQueue mainQueue]
                                      usingBlock:^(NSNotification *note) {
                                          if (gamepad_is_current(session)) {
                                              gamepad_forget((GCController *)note.object);
                                              gamepad_tell();
                                          }
                                      }];
    for (GCController *c in [GCController controllers]) {
        gamepad_add(c);
    }
    gamepad_tell();
}

static int gamepad_reset(int running)
{
    pthread_mutex_lock(&gamepad_mu);
    free(gamepad_records);
    gamepad_records = NULL;
    memset(gamepad_keys, 0, sizeof(gamepad_keys));
    gamepad_flags = 0;
    gamepad_posted = 0;
    gamepad_running = running;
    int session = ++gamepad_session;
    pthread_mutex_unlock(&gamepad_mu);
    return session;
}

int salam_host_gamepad_start(void)
{
    int session = gamepad_reset(1);
    dispatch_async(dispatch_get_main_queue(), ^{
        gamepad_begin_main(session);
    });
    return 1;
}

int salam_host_gamepad_stop(void)
{
    int session = gamepad_reset(0);
    dispatch_async(dispatch_get_main_queue(), ^{
        if (gamepad_is_current(session)) {
            gamepad_end_main();
        }
    });
    return 1;
}

int salam_host_gamepad_poll(void)
{
    pthread_mutex_lock(&gamepad_mu);
    int flags = gamepad_flags;
    gamepad_flags = 0;
    gamepad_posted = 0;
    pthread_mutex_unlock(&gamepad_mu);
    return flags;
}

/* Valid until the next call. */
const char *salam_host_gamepad_list(void)
{
    pthread_mutex_lock(&gamepad_mu);
    free(gamepad_handed);
    gamepad_handed = gamepad_records != NULL ? strdup(gamepad_records) : NULL;
    const char *out = gamepad_handed != NULL ? gamepad_handed : "";
    pthread_mutex_unlock(&gamepad_mu);
    return out;
}

int salam_host_gamepad_read(const char *key, double *out)
{
    pthread_mutex_lock(&gamepad_mu);
    int i = key != NULL ? gamepad_slot(key) : -1;
    if (i >= 0) {
        memcpy(out, gamepad_values[i], sizeof(gamepad_values[i]));
    }
    pthread_mutex_unlock(&gamepad_mu);
    return i >= 0 ? 1 : 0;
}

static void gamepad_shake(SalamGamepad *one, double strong, double weak, int ms)
{
    gamepad_quiet(one);
    if (ms <= 0 || (strong <= 0 && weak <= 0)) {
        return;
    }
    if (@available(iOS 14.0, *)) {
        NSError *error = nil;
        CHHapticEngine *engine = [one.controller.haptics createEngineWithLocality:GCHapticsLocalityDefault];
        if (engine == nil || ![engine startAndReturnError:&error]) {
            return;
        }
        NSMutableArray<CHHapticEvent *> *events = [NSMutableArray array];
        double levels[2] = {strong, weak};
        for (int i = 0; i < 2; i++) {
            if (levels[i] <= 0) {
                continue;
            }
            CHHapticEventParameter *power =
                [[CHHapticEventParameter alloc] initWithParameterID:CHHapticEventParameterIDHapticIntensity
                                                              value:(float)levels[i]];
            CHHapticEventParameter *sharp =
                [[CHHapticEventParameter alloc] initWithParameterID:CHHapticEventParameterIDHapticSharpness
                                                              value:i == 0 ? 0.1f : 0.8f];
            [events addObject:[[CHHapticEvent alloc] initWithEventType:CHHapticEventTypeHapticContinuous
                                                            parameters:@[ power, sharp ]
                                                          relativeTime:0
                                                              duration:ms / 1000.0]];
        }
        CHHapticPattern *pattern = [[CHHapticPattern alloc] initWithEvents:events parameters:@[] error:&error];
        id<CHHapticPatternPlayer> player = pattern != nil ? [engine createPlayerWithPattern:pattern error:&error] : nil;
        if (player == nil) {
            [engine stopWithCompletionHandler:nil];
            return;
        }
        one.engine = engine;
        one.player = player;
        if (![player startAtTime:CHHapticTimeImmediate error:&error]) {
            gamepad_quiet(one);
        }
    }
}

int salam_host_gamepad_rumble(const char *key, double strong, double weak, int ms)
{
    pthread_mutex_lock(&gamepad_mu);
    int known = key != NULL && gamepad_running && gamepad_slot(key) >= 0;
    int session = gamepad_session;
    pthread_mutex_unlock(&gamepad_mu);
    if (!known) {
        return 0;
    }
    NSString *name = [NSString stringWithUTF8String:key];
    dispatch_async(dispatch_get_main_queue(), ^{
        if (!gamepad_is_current(session)) {
            return;
        }
        for (SalamGamepad *one in gamepad_all) {
            if ([one.key isEqualToString:name]) {
                gamepad_shake(one, strong, weak, ms);
            }
        }
    });
    return 1;
}
#endif
