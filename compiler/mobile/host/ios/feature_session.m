/* session: now playing and media keys. It plays nothing and leaves the audio session alone.
 * Event 240. See docs/design/DEVICE_APIS.md. */

#include "salam_host_ios.h"

#if SALAM_HOST_SESSION
#import <MediaPlayer/MediaPlayer.h>

enum {
    SESSION_PLAY = 1,
    SESSION_PAUSE = 2,
    SESSION_TOGGLE = 3,
    SESSION_STOP = 4,
    SESSION_NEXT = 5,
    SESSION_PREVIOUS = 6,
    SESSION_SEEK = 7,
    SESSION_AHEAD = 8,
    SESSION_BACK = 9,
    SESSION_QUEUE = 64,
    SESSION_PICTURE_BYTES = 8 * 1024 * 1024,
    SESSION_EVENT = 240
};

static pthread_mutex_t session_mu = PTHREAD_MUTEX_INITIALIZER;
static int session_on;
static int session_count;
static int session_queue[SESSION_QUEUE];
static double session_seconds[SESSION_QUEUE];

/* Only the main thread touches these. */
static NSMutableDictionary *session_now;
static NSMutableArray *session_targets;
static NSString *session_artwork;
static int session_state;
static double session_at;
static double session_rate;
static double session_stamp;
static id session_route;

static void session_give(int command, double seconds)
{
    int kept = 0;
    pthread_mutex_lock(&session_mu);
    if (session_on && session_count < SESSION_QUEUE) {
        session_queue[session_count] = command;
        session_seconds[session_count] = seconds;
        session_count++;
        kept = 1;
    }
    pthread_mutex_unlock(&session_mu);
    if (kept) {
        salam_host_post(SALAM_EV_DEVICE, SESSION_EVENT, 0, 0, 0, 0, NULL);
    }
}

int salam_host_session_alive(void)
{
    pthread_mutex_lock(&session_mu);
    int on = session_on;
    pthread_mutex_unlock(&session_mu);
    return on;
}

int salam_ios_session_running(void)
{
    return salam_host_session_alive();
}

static void session_set_on(int on)
{
    pthread_mutex_lock(&session_mu);
    session_on = on;
    session_count = 0;
    pthread_mutex_unlock(&session_mu);
}

static void session_hear(MPRemoteCommand *c, int command)
{
    id target = [c addTargetWithHandler:^MPRemoteCommandHandlerStatus(MPRemoteCommandEvent *e) {
        double seconds = 0;
        if ([e isKindOfClass:[MPChangePlaybackPositionCommandEvent class]]) {
            seconds = ((MPChangePlaybackPositionCommandEvent *)e).positionTime;
        } else if ([e isKindOfClass:[MPSkipIntervalCommandEvent class]]) {
            seconds = ((MPSkipIntervalCommandEvent *)e).interval;
        }
        session_give(command, seconds);
        return MPRemoteCommandHandlerStatusSuccess;
    }];
    [session_targets addObject:@[ c, target ]];
}

static void session_open(void)
{
    if (session_targets != nil) {
        return;
    }
    MPRemoteCommandCenter *r = [MPRemoteCommandCenter sharedCommandCenter];
    session_targets = [NSMutableArray array];
    session_now = [NSMutableDictionary dictionary];
    session_hear(r.playCommand, SESSION_PLAY);
    session_hear(r.pauseCommand, SESSION_PAUSE);
    session_hear(r.togglePlayPauseCommand, SESSION_TOGGLE);
    session_hear(r.stopCommand, SESSION_STOP);
    session_hear(r.nextTrackCommand, SESSION_NEXT);
    session_hear(r.previousTrackCommand, SESSION_PREVIOUS);
    session_hear(r.changePlaybackPositionCommand, SESSION_SEEK);
    session_hear(r.skipForwardCommand, SESSION_AHEAD);
    session_hear(r.skipBackwardCommand, SESSION_BACK);
    session_route = [NSNotificationCenter.defaultCenter
        addObserverForName:AVAudioSessionRouteChangeNotification
                    object:nil
                     queue:NSOperationQueue.mainQueue
                usingBlock:^(NSNotification *n) {
                    NSNumber *why = n.userInfo[AVAudioSessionRouteChangeReasonKey];
                    if (session_state == 1 && why.unsignedIntegerValue == AVAudioSessionRouteChangeReasonOldDeviceUnavailable) {
                        session_give(SESSION_PAUSE, 0);
                    }
                }];
}

static void session_close(void)
{
    for (NSArray *pair in session_targets) {
        MPRemoteCommand *c = pair[0];
        [c removeTarget:pair[1]];
    }
    session_targets = nil;
    session_now = nil;
    session_artwork = nil;
    session_state = 0;
    if (session_route != nil) {
        [NSNotificationCenter.defaultCenter removeObserver:session_route];
        session_route = nil;
    }
    [MPNowPlayingInfoCenter defaultCenter].nowPlayingInfo = nil;
}

/* The system moves the shown time on from the last value it got, so each new value is the position now. */
static void session_show(void)
{
    if (session_now != nil) {
        double at = session_at;
        if (session_state == 1) {
            at += (CACurrentMediaTime() - session_stamp) * session_rate;
        }
        session_now[MPNowPlayingInfoPropertyElapsedPlaybackTime] = @(at);
    }
    [MPNowPlayingInfoCenter defaultCenter].nowPlayingInfo = session_state != 0 ? session_now : nil;
}

static void session_picture(NSData *data, NSString *address)
{
    UIImage *image = data != nil && data.length <= SESSION_PICTURE_BYTES ? [UIImage imageWithData:data] : nil;
    if (image == nil) {
        return;
    }
    dispatch_async(dispatch_get_main_queue(), ^{
        if (session_now != nil && [address isEqualToString:session_artwork]) {
            session_now[MPMediaItemPropertyArtwork] = [[MPMediaItemArtwork alloc] initWithBoundsSize:image.size
                                                                                      requestHandler:^UIImage *(CGSize size) {
                                                                                          (void)size;
                                                                                          return image;
                                                                                      }];
            session_show();
        }
    });
}

static void session_load(NSString *address)
{
    NSURL *url = [address hasPrefix:@"/"] ? [NSURL fileURLWithPath:address] : [NSURL URLWithString:address];
    NSString *scheme = url.scheme.lowercaseString;
    if ([scheme isEqualToString:@"https"] || [scheme isEqualToString:@"http"] || [scheme isEqualToString:@"file"] ||
        [address hasPrefix:@"data:image/"]) {
        dispatch_async(dispatch_get_global_queue(QOS_CLASS_UTILITY, 0), ^{
            session_picture([NSData dataWithContentsOfURL:url options:NSDataReadingMappedIfSafe error:nil], address);
        });
    }
}

static NSString *session_text(const char *s)
{
    NSString *t = s != NULL ? [NSString stringWithUTF8String:s] : nil;
    return t != nil ? t : @"";
}

int salam_host_session_start(const char *name)
{
    (void)name;
    session_set_on(1);
    dispatch_async(dispatch_get_main_queue(), ^{
        if (salam_host_session_alive()) {
            session_open();
        }
        [NSNotificationCenter.defaultCenter postNotificationName:SALAM_IOS_SESSION_CHANGED object:nil];
    });
    return 1;
}

int salam_host_session_stop(void)
{
    session_set_on(0);
    dispatch_async(dispatch_get_main_queue(), ^{
        if (!salam_host_session_alive()) {
            session_close();
        }
        [NSNotificationCenter.defaultCenter postNotificationName:SALAM_IOS_SESSION_CHANGED object:nil];
    });
    return 1;
}

int salam_host_session_info(const char *title, const char *artist, const char *album, const char *artwork, double duration)
{
    NSString *t = session_text(title);
    NSString *by = session_text(artist);
    NSString *on = session_text(album);
    NSString *art = session_text(artwork);
    dispatch_async(dispatch_get_main_queue(), ^{
        if (session_now == nil) {
            return;
        }
        session_now[MPMediaItemPropertyTitle] = t;
        session_now[MPMediaItemPropertyArtist] = by;
        session_now[MPMediaItemPropertyAlbumTitle] = on;
        session_now[MPMediaItemPropertyPlaybackDuration] = duration > 0 ? @(duration) : nil;
        if (![art isEqualToString:session_artwork]) {
            session_artwork = art;
            session_now[MPMediaItemPropertyArtwork] = nil;
            session_load(art);
        }
        session_show();
    });
    return 1;
}

int salam_host_session_playback(int state, double position, double rate)
{
    dispatch_async(dispatch_get_main_queue(), ^{
        if (session_now == nil) {
            return;
        }
        session_state = state;
        session_at = position;
        session_rate = rate;
        session_stamp = CACurrentMediaTime();
        session_now[MPNowPlayingInfoPropertyPlaybackRate] = @(state == 1 ? rate : 0);
        session_show();
    });
    return 1;
}

int salam_host_session_commands(int mask, double skip)
{
    dispatch_async(dispatch_get_main_queue(), ^{
        if (session_now == nil) {
            return;
        }
        MPRemoteCommandCenter *r = [MPRemoteCommandCenter sharedCommandCenter];
        r.skipForwardCommand.preferredIntervals = @[ @(skip) ];
        r.skipBackwardCommand.preferredIntervals = @[ @(skip) ];
        r.playCommand.enabled = (mask >> SESSION_PLAY) & 1;
        r.pauseCommand.enabled = (mask >> SESSION_PAUSE) & 1;
        r.togglePlayPauseCommand.enabled = r.playCommand.enabled || r.pauseCommand.enabled;
        r.stopCommand.enabled = (mask >> SESSION_STOP) & 1;
        r.nextTrackCommand.enabled = (mask >> SESSION_NEXT) & 1;
        r.previousTrackCommand.enabled = (mask >> SESSION_PREVIOUS) & 1;
        r.changePlaybackPositionCommand.enabled = (mask >> SESSION_SEEK) & 1;
        r.skipForwardCommand.enabled = (mask >> SESSION_AHEAD) & 1;
        r.skipBackwardCommand.enabled = (mask >> SESSION_BACK) & 1;
    });
    return 1;
}

int salam_host_session_take(double *seconds)
{
    int command = 0;
    pthread_mutex_lock(&session_mu);
    if (session_count > 0) {
        command = session_queue[0];
        if (seconds != NULL) {
            *seconds = session_seconds[0];
        }
        session_count--;
        memmove(session_queue, session_queue + 1, (size_t)session_count * sizeof session_queue[0]);
        memmove(session_seconds, session_seconds + 1, (size_t)session_count * sizeof session_seconds[0]);
    }
    pthread_mutex_unlock(&session_mu);
    return command;
}
#else
int salam_ios_session_running(void)
{
    return 0;
}
#endif
