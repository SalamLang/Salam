/* media: the page's video and audio elements through AVPlayer. See docs/design/DEVICE_APIS.md. */

#include "salam_host_ios.h"

#if SALAM_HOST_MEDIA
#include "../common/media_frames.h"

/* Everything in a player runs on the main queue. */
@interface SalamMedia : NSObject
@end

static NSMutableDictionary<NSNumber *, SalamMedia *> *media_open_players;

static void media_post(int kind)
{
    salam_host_post(SALAM_EV_DEVICE, kind, 0, 0, 0, 0, NULL);
}

static void media_tell(int number, int what, double time)
{
    if (media_news(number, what, time)) {
        media_post(MEDIA_EV_STATE);
    }
}

/* Keeps a capture session of device.sound; otherwise asks for sound that ignores the silent switch. */
static void media_take_sound(void)
{
    AVAudioSession *s = [AVAudioSession sharedInstance];
    if (![s.category isEqualToString:AVAudioSessionCategoryPlayAndRecord] &&
        ![s.category isEqualToString:AVAudioSessionCategoryPlayback]) {
        [s setCategory:AVAudioSessionCategoryPlayback mode:AVAudioSessionModeDefault options:0 error:nil];
    }
    [s setActive:YES error:nil];
}

@implementation SalamMedia {
    int number;
    BOOL video;
    BOOL ready;
    BOOL broken;
    BOOL wanted;
    BOOL finished;
    BOOL loop;
    double start;
    int rotation;
    AVPlayer *player;
    AVPlayerItem *item;
    AVPlayerItemVideoOutput *output;
    CADisplayLink *link;
    id timer;
    NSMutableArray *watches;
}

- (instancetype)initWithNumber:(int)n source:(NSString *)src video:(BOOL)v
{
    self = [super init];
    if (self == nil) {
        return nil;
    }
    number = n;
    video = v;
    start = -1;
    watches = [NSMutableArray array];
    NSURL *url = [src hasPrefix:@"/"] ? [NSURL fileURLWithPath:src] : [NSURL URLWithString:src];
    if (url == nil) {
        [self fail];
        return self;
    }
    item = [AVPlayerItem playerItemWithURL:url];
    player = [AVPlayer playerWithPlayerItem:item];
    [item addObserver:self forKeyPath:@"status" options:NSKeyValueObservingOptionInitial context:NULL];
    __weak SalamMedia *me = self;
    timer = [player addPeriodicTimeObserverForInterval:CMTimeMake(1, 4)
                                                 queue:dispatch_get_main_queue()
                                            usingBlock:^(CMTime t) {
                                                [me passed:t];
                                            }];
    [self watch:AVPlayerItemDidPlayToEndTimeNotification
              of:item
              by:^(NSNotification *note) {
                  [me reachedEnd];
              }];
    [self watch:AVPlayerItemFailedToPlayToEndTimeNotification
              of:item
              by:^(NSNotification *note) {
                  [me fail];
              }];
    [self watch:UIApplicationWillEnterForegroundNotification
              of:nil
              by:^(NSNotification *note) {
                  [me apply];
              }];
    [self watch:UIApplicationDidEnterBackgroundNotification
              of:nil
              by:^(NSNotification *note) {
                  [me apply];
              }];
    [self watch:SALAM_IOS_SESSION_CHANGED
              of:nil
              by:^(NSNotification *note) {
                  [me apply];
              }];
    [self watch:AVAudioSessionInterruptionNotification
              of:nil
              by:^(NSNotification *note) {
                  NSNumber *type = note.userInfo[AVAudioSessionInterruptionTypeKey];
                  if (type.unsignedIntegerValue == AVAudioSessionInterruptionTypeBegan) {
                      [me play:NO];
                  }
              }];
    return self;
}

- (void)watch:(NSNotificationName)name of:(id)object by:(void (^)(NSNotification *))block
{
    [watches addObject:[NSNotificationCenter.defaultCenter addObserverForName:name
                                                                       object:object
                                                                        queue:NSOperationQueue.mainQueue
                                                                   usingBlock:block]];
}

- (void)observeValueForKeyPath:(NSString *)path ofObject:(id)object change:(NSDictionary *)change context:(void *)context
{
    __weak SalamMedia *me = self;
    dispatch_async(dispatch_get_main_queue(), ^{
        [me statusChanged];
    });
}

- (void)statusChanged
{
    if (broken || item == nil) {
        return;
    }
    if (item.status == AVPlayerItemStatusFailed) {
        [self fail];
    } else if (item.status == AVPlayerItemStatusReadyToPlay && !ready) {
        ready = YES;
        if (video) {
            [self showPictures];
        }
        double length = CMTIME_IS_NUMERIC(item.duration) ? CMTimeGetSeconds(item.duration) : 0;
        CGSize size = item.presentationSize;
        if (media_loaded(number, length, (int)size.width, (int)size.height)) {
            media_post(MEDIA_EV_STATE);
        }
        if (start >= 0) {
            [self seek:start];
        }
        [self apply];
    }
}

/* Asks for pictures no larger than 1280 on the long side: a phone page shows no more than that. */
- (void)showPictures
{
    CGSize size = item.presentationSize;
    for (AVPlayerItemTrack *t in item.tracks) {
        AVAssetTrack *a = t.assetTrack;
        if (a != nil && [a.mediaType isEqualToString:AVMediaTypeVideo]) {
            CGAffineTransform m = a.preferredTransform;
            rotation = ((int)lround(atan2(m.b, m.a) * 2 / M_PI) * 90 + 360) % 360;
            size = a.naturalSize;
            break;
        }
    }
    NSMutableDictionary *want = [NSMutableDictionary
        dictionaryWithObject:@(kCVPixelFormatType_420YpCbCr8BiPlanarFullRange)
                      forKey:(id)kCVPixelBufferPixelFormatTypeKey];
    double longest = MAX(size.width, size.height);
    if (longest > 1280) {
        want[(id)kCVPixelBufferWidthKey] = @((int)(size.width * 640 / longest) * 2);
        want[(id)kCVPixelBufferHeightKey] = @((int)(size.height * 640 / longest) * 2);
    }
    output = [[AVPlayerItemVideoOutput alloc] initWithPixelBufferAttributes:want];
    [item addOutput:output];
    link = [CADisplayLink displayLinkWithTarget:self selector:@selector(picture:)];
    [link addToRunLoop:NSRunLoop.mainRunLoop forMode:NSRunLoopCommonModes];
}

- (void)picture:(CADisplayLink *)sender
{
    CMTime t = [output itemTimeForHostTime:CACurrentMediaTime()];
    if (![output hasNewPixelBufferForItemTime:t]) {
        return;
    }
    CVPixelBufferRef pb = [output copyPixelBufferForItemTime:t itemTimeForDisplay:NULL];
    if (pb == NULL) {
        return;
    }
    if (CVPixelBufferGetPlaneCount(pb) >= 2 && CVPixelBufferLockBaseAddress(pb, kCVPixelBufferLock_ReadOnly) == kCVReturnSuccess) {
        int w = (int)CVPixelBufferGetWidth(pb);
        int h = (int)CVPixelBufferGetHeight(pb);
        const unsigned char *y = (const unsigned char *)CVPixelBufferGetBaseAddressOfPlane(pb, 0);
        const unsigned char *uv = (const unsigned char *)CVPixelBufferGetBaseAddressOfPlane(pb, 1);
        size_t yrow = CVPixelBufferGetBytesPerRowOfPlane(pb, 0);
        size_t uvrow = CVPixelBufferGetBytesPerRowOfPlane(pb, 1);
        if (y != NULL && uv != NULL && yrow >= (size_t)w && uvrow >= (size_t)((w + 1) / 2) * 2 &&
            media_show(number, w, h, MEDIA_NV12, rotation, y, yrow, uv, uvrow)) {
            media_post(MEDIA_EV_FRAME);
        }
        CVPixelBufferUnlockBaseAddress(pb, kCVPixelBufferLock_ReadOnly);
    }
    CVPixelBufferRelease(pb);
}

- (void)passed:(CMTime)t
{
    if (wanted && CMTIME_IS_NUMERIC(t)) {
        media_tell(number, -1, CMTimeGetSeconds(t));
    }
}

- (double)time
{
    CMTime t = player.currentTime;
    return CMTIME_IS_NUMERIC(t) ? CMTimeGetSeconds(t) : 0;
}

- (void)reachedEnd
{
    if (broken) {
        return;
    }
    if (loop) {
        [player seekToTime:kCMTimeZero toleranceBefore:kCMTimeZero toleranceAfter:kCMTimeZero];
        [self apply];
        return;
    }
    wanted = NO;
    finished = YES;
    media_tell(number, MEDIA_ENDED, [self time]);
}

- (void)fail
{
    if (broken) {
        return;
    }
    broken = YES;
    wanted = NO;
    [player pause];
    media_tell(number, MEDIA_ERROR, -1);
}

- (void)play:(BOOL)on
{
    if (broken || wanted == on) {
        return;
    }
    wanted = on;
    if (on && finished) {
        finished = NO;
        [player seekToTime:kCMTimeZero toleranceBefore:kCMTimeZero toleranceAfter:kCMTimeZero];
    }
    media_tell(number, on ? MEDIA_PLAY : MEDIA_PAUSE, [self time]);
    [self apply];
}

/* The app may play in the background, but only while a session of device.mediasession runs. */
- (void)apply
{
    if (!ready || broken) {
        return;
    }
    BOOL away = UIApplication.sharedApplication.applicationState == UIApplicationStateBackground;
    if (wanted && (!away || salam_ios_session_running())) {
        if (player.volume > 0) {
            media_take_sound();
        }
        [player play];
    } else {
        [player pause];
    }
}

- (void)seek:(double)seconds
{
    if (broken) {
        return;
    }
    if (!ready) {
        start = seconds;
        return;
    }
    finished = NO;
    int n = number;
    [player seekToTime:CMTimeMakeWithSeconds(seconds, 600)
          toleranceBefore:kCMTimeZero
           toleranceAfter:kCMTimeZero
        completionHandler:^(BOOL done) {
            if (done) {
                media_tell(n, MEDIA_SEEKED, seconds);
            }
        }];
}

- (void)volume:(double)volume loop:(BOOL)again
{
    loop = again;
    player.volume = (float)volume;
}

- (void)close
{
    broken = YES;
    wanted = NO;
    [link invalidate];
    link = nil;
    for (id w in watches) {
        [NSNotificationCenter.defaultCenter removeObserver:w];
    }
    [watches removeAllObjects];
    if (timer != nil) {
        [player removeTimeObserver:timer];
        timer = nil;
    }
    [player pause];
    [item removeObserver:self forKeyPath:@"status"];
    item = nil;
    player = nil;
}
@end

static void media_do(int number, void (^work)(SalamMedia *))
{
    dispatch_async(dispatch_get_main_queue(), ^{
        SalamMedia *m = media_open_players[@(number)];
        if (m != nil) {
            work(m);
        }
    });
}

int salam_host_media_open(const char *src, int video)
{
    NSString *s = src != NULL ? [NSString stringWithUTF8String:src] : nil;
    int number = s != nil ? media_new() : 0;
    if (number > 0) {
        dispatch_async(dispatch_get_main_queue(), ^{
            if (media_open_players == nil) {
                media_open_players = [NSMutableDictionary dictionary];
            }
            media_open_players[@(number)] = [[SalamMedia alloc] initWithNumber:number source:s video:video != 0];
        });
    }
    return number;
}

int salam_host_media_close(int number)
{
    media_do(number, ^(SalamMedia *m) {
        [m close];
        [media_open_players removeObjectForKey:@(number)];
    });
    media_drop(number);
    return 1;
}

int salam_host_media_play(int number, int on)
{
    media_do(number, ^(SalamMedia *m) {
        [m play:on != 0];
    });
    return 1;
}

int salam_host_media_seek(int number, double seconds)
{
    media_do(number, ^(SalamMedia *m) {
        [m seek:seconds];
    });
    return 1;
}

int salam_host_media_set(int number, double volume, int loop)
{
    media_do(number, ^(SalamMedia *m) {
        [m volume:volume loop:loop != 0];
    });
    return 1;
}

int salam_host_media_info(int number, double *out)
{
    return media_info(number, out);
}

int salam_host_media_read(int number, unsigned char *out, int cap, double *info)
{
    return media_read(number, out, cap, info);
}

int salam_ios_media_built(void)
{
    return 1;
}
#else
int salam_ios_media_built(void)
{
    return 0;
}
#endif
