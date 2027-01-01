/* audio: see docs/design/DEVICE_APIS.md. AVAudioEngine: an input tap for capture, a source node for playback. */
#include "../common/salam_audio_core.h"

#define AUDIO_TMP_FRAMES 4096

static AVAudioEngine *audio_engine;
static AVAudioNode *audio_source;
static int audio_cap_on;
static int audio_play_on;
static int audio_voice_in;
static int audio_voice_out;
/* Short sounds of a game: they play together with the music of other apps. */
static int audio_quick;
static int audio_cap_rate;
static int audio_cap_ch;
static int audio_play_rate;
static int audio_play_ch;
static int audio_observing;
static int audio_tapped;
static int16_t audio_play_tmp[AUDIO_TMP_FRAMES * 2];

static void audio_tap(AVAudioConverter *conv, AVAudioFormat *want, AVAudioPCMBuffer *buf)
{
    if (buf.frameLength == 0 || buf.format.sampleRate <= 0) {
        return;
    }
    double ratio = want.sampleRate / buf.format.sampleRate;
    AVAudioFrameCount cap = (AVAudioFrameCount)(buf.frameLength * ratio) + 64;
    AVAudioPCMBuffer *out = [[AVAudioPCMBuffer alloc] initWithPCMFormat:want frameCapacity:cap];
    if (out == nil) {
        return;
    }
    __block BOOL given = NO;
    NSError *err = nil;
    AVAudioConverterOutputStatus st = [conv convertToBuffer:out
                                                      error:&err
                                         withInputFromBlock:^AVAudioBuffer *(AVAudioPacketCount n, AVAudioConverterInputStatus *status) {
                                             (void)n;
                                             if (given) {
                                                 *status = AVAudioConverterInputStatus_NoDataNow;
                                                 return nil;
                                             }
                                             given = YES;
                                             *status = AVAudioConverterInputStatus_HaveData;
                                             return buf;
                                         }];
    if (st == AVAudioConverterOutputStatus_Error || out.frameLength == 0 || out.int16ChannelData == NULL) {
        return;
    }
    audio_captured(out.int16ChannelData[0], (int)(out.frameLength * want.channelCount));
}

static OSStatus audio_render(int ch, AVAudioFrameCount frames, AudioBufferList *out)
{
    UInt32 done = 0;
    while (done < frames) {
        UInt32 n = frames - done;
        if (n > AUDIO_TMP_FRAMES) {
            n = AUDIO_TMP_FRAMES;
        }
        audio_pull(audio_play_tmp, (int)n * ch);
        for (UInt32 b = 0; b < out->mNumberBuffers; b++) {
            float *dst = (float *)out->mBuffers[b].mData;
            int c = (int)b < ch ? (int)b : ch - 1;
            if (dst == NULL) {
                continue;
            }
            for (UInt32 i = 0; i < n; i++) {
                dst[done + i] = (float)audio_play_tmp[i * (UInt32)ch + (UInt32)c] / 32768.0f;
            }
        }
        done += n;
    }
    return noErr;
}

static BOOL audio_session_setup(void)
{
    AVAudioSession *s = [AVAudioSession sharedInstance];
    BOOL voice = audio_voice_in || audio_voice_out;
    NSError *err = nil;
    BOOL ok;
    if (audio_cap_on || voice) {
        AVAudioSessionCategoryOptions opts = AVAudioSessionCategoryOptionAllowBluetooth;
        if (!voice) {
            opts |= AVAudioSessionCategoryOptionDefaultToSpeaker | AVAudioSessionCategoryOptionAllowBluetoothA2DP;
            if (audio_quick && audio_play_on) {
                opts |= AVAudioSessionCategoryOptionMixWithOthers;
            }
        }
        ok = [s setCategory:AVAudioSessionCategoryPlayAndRecord
                       mode:(voice ? AVAudioSessionModeVoiceChat : AVAudioSessionModeDefault)
                    options:opts
                      error:&err];
    } else {
        ok = [s setCategory:AVAudioSessionCategoryPlayback mode:AVAudioSessionModeDefault options:(audio_quick ? AVAudioSessionCategoryOptionMixWithOthers : 0) error:&err];
    }
    if (!ok) {
        return NO;
    }
    [s setPreferredIOBufferDuration:0.01 error:nil];
    return [s setActive:YES error:&err];
}

static void audio_teardown(void)
{
    if (audio_engine != nil) {
        [audio_engine stop];
        if (audio_tapped) {
            [audio_engine.inputNode removeTapOnBus:0];
        }
        audio_engine = nil;
    }
    audio_tapped = 0;
    audio_source = nil;
}

int salam_ios_audio_running(void)
{
    return audio_cap_on || audio_play_on;
}

void salam_ios_audio_session(void)
{
    audio_session_setup();
}

/* Runs on the main thread. Builds a new engine for whatever is switched on. */
static BOOL audio_rebuild(void)
{
    audio_teardown();
    if (!audio_cap_on && !audio_play_on) {
        if (salam_ios_speech_running()) {
            return YES;
        }
        [[AVAudioSession sharedInstance] setActive:NO
                                       withOptions:AVAudioSessionSetActiveOptionNotifyOthersOnDeactivation
                                             error:nil];
        return YES;
    }
    if (!audio_session_setup()) {
        return NO;
    }
    AVAudioEngine *e = [AVAudioEngine new];
    if (audio_cap_on) {
        AVAudioInputNode *in = e.inputNode;
        if (@available(iOS 13.0, *)) {
            if (audio_voice_in) {
                [in setVoiceProcessingEnabled:YES error:nil];
            }
        }
        AVAudioFormat *hw = [in outputFormatForBus:0];
        if (hw.sampleRate <= 0 || hw.channelCount == 0) {
            return NO;
        }
        AVAudioFormat *want = [[AVAudioFormat alloc] initWithCommonFormat:AVAudioPCMFormatInt16
                                                               sampleRate:audio_cap_rate
                                                                 channels:(AVAudioChannelCount)audio_cap_ch
                                                              interleaved:YES];
        AVAudioConverter *conv = want != nil ? [[AVAudioConverter alloc] initFromFormat:hw toFormat:want] : nil;
        if (conv == nil) {
            return NO;
        }
        [in installTapOnBus:0
                 bufferSize:(AVAudioFrameCount)(hw.sampleRate / 50)
                     format:hw
                      block:^(AVAudioPCMBuffer *buf, AVAudioTime *when) {
                          (void)when;
                          audio_tap(conv, want, buf);
                      }];
        audio_tapped = 1;
    }
    if (audio_play_on) {
        if (@available(iOS 13.0, *)) {
            AVAudioFormat *f = [[AVAudioFormat alloc] initStandardFormatWithSampleRate:audio_play_rate
                                                                              channels:(AVAudioChannelCount)audio_play_ch];
            int ch = audio_play_ch;
            AVAudioSourceNode *src = [[AVAudioSourceNode alloc] initWithFormat:f
                                                                   renderBlock:^OSStatus(BOOL *silence, const AudioTimeStamp *ts, AVAudioFrameCount frames, AudioBufferList *out) {
                                                                       (void)silence;
                                                                       (void)ts;
                                                                       return audio_render(ch, frames, out);
                                                                   }];
            [e attachNode:src];
            [e connect:src to:e.mainMixerNode format:f];
            audio_source = src;
        } else {
            return NO;
        }
    }
    [e prepare];
    NSError *err = nil;
    if (![e startAndReturnError:&err]) {
        if (audio_tapped) {
            [e.inputNode removeTapOnBus:0];
        }
        audio_tapped = 0;
        audio_source = nil;
        return NO;
    }
    audio_engine = e;
    return YES;
}

static void audio_give_up(void)
{
    if (audio_cap_on) {
        audio_cap_on = 0;
        audio_set_state(0, AUDIO_FAILED);
    }
    if (audio_play_on) {
        audio_play_on = 0;
        audio_set_state(1, AUDIO_FAILED);
    }
    audio_voice_in = 0;
    audio_voice_out = 0;
    audio_teardown();
}

static void audio_restart(void)
{
    if ((audio_cap_on || audio_play_on) && !audio_rebuild()) {
        audio_give_up();
    }
}

static BOOL audio_is_interrupted(void)
{
    return salam_host_audio_info(4) != 0;
}

/* iOS stops the engine when it suspends the app and does not always report
 * the end of an interruption, so look again when the app is back. While a
 * call still holds the audio the streams wait for the end of it. */
static void audio_resume(void)
{
    if ((!audio_cap_on && !audio_play_on) || audio_engine.isRunning) {
        return;
    }
    if (audio_rebuild()) {
        audio_set_interrupted(0);
    } else if (!audio_is_interrupted()) {
        audio_give_up();
    }
}

static BOOL audio_was_suspended(NSNotification *n)
{
    if (@available(iOS 14.5, *)) {
        NSNumber *reason = n.userInfo[AVAudioSessionInterruptionReasonKey];
        return reason != nil && reason.unsignedIntegerValue == 1;
    }
    return NO;
}

static void audio_observe(void)
{
    if (audio_observing) {
        return;
    }
    audio_observing = 1;
    NSNotificationCenter *nc = NSNotificationCenter.defaultCenter;
    [nc addObserverForName:AVAudioSessionRouteChangeNotification
                    object:nil
                     queue:nil
                usingBlock:^(NSNotification *n) {
                    (void)n;
                    audio_route_changed();
                }];
    [nc addObserverForName:AVAudioSessionInterruptionNotification
                    object:nil
                     queue:NSOperationQueue.mainQueue
                usingBlock:^(NSNotification *n) {
                    NSNumber *type = n.userInfo[AVAudioSessionInterruptionTypeKey];
                    if (type.unsignedIntegerValue == AVAudioSessionInterruptionTypeBegan) {
                        if (audio_was_suspended(n)) {
                            audio_resume();
                        } else {
                            audio_set_interrupted(1);
                        }
                    } else {
                        audio_set_interrupted(0);
                        audio_restart();
                    }
                }];
    [nc addObserverForName:AVAudioEngineConfigurationChangeNotification
                    object:nil
                     queue:NSOperationQueue.mainQueue
                usingBlock:^(NSNotification *n) {
                    if (n.object == audio_engine && !audio_is_interrupted()) {
                        audio_restart();
                    }
                }];
    [nc addObserverForName:AVAudioSessionMediaServicesWereResetNotification
                    object:nil
                     queue:NSOperationQueue.mainQueue
                usingBlock:^(NSNotification *n) {
                    (void)n;
                    /* The old engine died with the media server: drop it without touching it. */
                    audio_tapped = 0;
                    audio_source = nil;
                    audio_engine = nil;
                    audio_resume();
                }];
    [nc addObserverForName:UIApplicationDidBecomeActiveNotification
                    object:nil
                     queue:NSOperationQueue.mainQueue
                usingBlock:^(NSNotification *n) {
                    (void)n;
                    audio_resume();
                }];
}

static int audio_os_capture_start(int rate, int channels, int voice)
{
    if (av_state(AVMediaTypeAudio) != 1) {
        return AUDIO_DENIED;
    }
    __block BOOL ok = NO;
    run_main_sync(^{
        audio_observe();
        audio_cap_on = 1;
        audio_cap_rate = rate;
        audio_cap_ch = channels;
        audio_voice_in = voice;
        ok = audio_rebuild();
        if (!ok) {
            audio_cap_on = 0;
            audio_voice_in = 0;
            audio_restart();
        } else {
            audio_set_interrupted(0);
        }
    });
    return ok ? AUDIO_READY : AUDIO_FAILED;
}

static void audio_os_capture_stop(void)
{
    run_main_sync(^{
        if (!audio_cap_on) {
            return;
        }
        audio_cap_on = 0;
        audio_voice_in = 0;
        if (audio_play_on) {
            audio_restart();
        } else {
            audio_rebuild();
        }
    });
}

static int audio_os_play_start(int rate, int channels, int voice)
{
    __block BOOL ok = NO;
    run_main_sync(^{
        audio_observe();
        audio_play_on = 1;
        audio_play_rate = rate;
        audio_play_ch = channels;
        audio_voice_out = voice == 1;
        audio_quick = voice == 2;
        ok = audio_rebuild();
        if (!ok) {
            audio_play_on = 0;
            audio_voice_out = 0;
            audio_restart();
        } else {
            audio_set_interrupted(0);
        }
    });
    return ok ? AUDIO_READY : AUDIO_FAILED;
}

static void audio_os_play_stop(void)
{
    run_main_sync(^{
        if (!audio_play_on) {
            return;
        }
        audio_play_on = 0;
        audio_voice_out = 0;
        if (audio_cap_on) {
            audio_restart();
        } else {
            audio_rebuild();
        }
    });
}

static AVAudioSessionPortDescription *audio_input_port(int route)
{
    for (AVAudioSessionPortDescription *p in [AVAudioSession sharedInstance].availableInputs) {
        NSString *t = p.portType;
        if (route == 2 && [t isEqualToString:AVAudioSessionPortBuiltInMic]) {
            return p;
        }
        if (route == 3 && ([t isEqualToString:AVAudioSessionPortHeadsetMic] || [t isEqualToString:AVAudioSessionPortUSBAudio])) {
            return p;
        }
        if (route == 4 && [t isEqualToString:AVAudioSessionPortBluetoothHFP]) {
            return p;
        }
    }
    return nil;
}

static int audio_os_route(int route)
{
    __block BOOL ok = NO;
    run_main_sync(^{
        AVAudioSession *s = [AVAudioSession sharedInstance];
        NSError *err = nil;
        if (route == 1) {
            ok = [s overrideOutputAudioPort:AVAudioSessionPortOverrideSpeaker error:&err];
            return;
        }
        if (![s overrideOutputAudioPort:AVAudioSessionPortOverrideNone error:&err]) {
            return;
        }
        if (route == 0) {
            ok = [s setPreferredInput:nil error:&err];
            return;
        }
        AVAudioSessionPortDescription *port = audio_input_port(route);
        if (port != nil) {
            ok = [s setPreferredInput:port error:&err];
        }
    });
    return ok ? 1 : 0;
}

static int audio_os_current_route(void)
{
    AVAudioSessionPortDescription *o = [AVAudioSession sharedInstance].currentRoute.outputs.firstObject;
    if (o == nil) {
        return 0;
    }
    NSString *t = o.portType;
    if ([t isEqualToString:AVAudioSessionPortBuiltInSpeaker]) {
        return 1;
    }
    if ([t isEqualToString:AVAudioSessionPortBuiltInReceiver]) {
        return 2;
    }
    if ([t isEqualToString:AVAudioSessionPortHeadphones] || [t isEqualToString:AVAudioSessionPortHeadsetMic] ||
        [t isEqualToString:AVAudioSessionPortUSBAudio]) {
        return 3;
    }
    if ([t isEqualToString:AVAudioSessionPortBluetoothHFP] || [t isEqualToString:AVAudioSessionPortBluetoothA2DP] ||
        [t isEqualToString:AVAudioSessionPortBluetoothLE]) {
        return 4;
    }
    return 0;
}
