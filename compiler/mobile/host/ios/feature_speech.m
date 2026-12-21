/* speech: text to speech and dictation (see docs/design/DEVICE_APIS.md).
 * Events 210 to 213. Strings returned here are heap memory the Salam side frees.
 * The app calls from its own thread, so every call that touches the objects goes through run_main_sync. */

#include "salam_host_ios.h"

#if SALAM_HOST_SPEECH
#import <Speech/Speech.h>
#include <math.h>

static _Atomic int speech_say_state, speech_spoken, speech_broken, speech_ear_state, speech_ear, speech_begun, speech_holds;

@interface SalamSpeech : NSObject <AVSpeechSynthesizerDelegate>
@property(nonatomic, strong) AVSpeechSynthesizer *synth;
@property(nonatomic, strong) AVSpeechUtterance *now;
@property(nonatomic, strong) SFSpeechRecognizer *recognizer;
@property(nonatomic, strong) SFSpeechAudioBufferRecognitionRequest *request;
@property(nonatomic, strong) SFSpeechRecognitionTask *task;
@property(nonatomic, strong) AVAudioEngine *engine;
@property(nonatomic, strong) NSMutableString *texts;
@end

static void speech_changed(int kind)
{
    salam_host_post(SALAM_EV_DEVICE, kind, 0, 0, 0, 0, NULL);
}

static void speech_ear_to(int mine, int state)
{
    if (mine != speech_ear || speech_ear_state == 3 || speech_ear_state == 4) {
        return;
    }
    speech_ear_state = state;
    speech_changed(212);
}

@implementation SalamSpeech
- (instancetype)init
{
    self = [super init];
    if (self) {
        _synth = [[AVSpeechSynthesizer alloc] init];
        _synth.delegate = self;
        _texts = [NSMutableString string];
    }
    return self;
}

- (void)speechSynthesizer:(AVSpeechSynthesizer *)s didStartSpeechUtterance:(AVSpeechUtterance *)u
{
    if (u != self.now) {
        return;
    }
    speech_begun = 1;
    if (speech_say_state == 1) {
        speech_say_state = 2;
        speech_changed(210);
    }
}

- (void)finish:(AVSpeechUtterance *)u ok:(BOOL)ok
{
    if (u != self.now) {
        return;
    }
    self.now = nil;
    speech_say_state = ok ? 0 : 4;
    if (ok) {
        speech_spoken++;
    } else {
        speech_broken++;
    }
    speech_changed(210);
}

- (void)speechSynthesizer:(AVSpeechSynthesizer *)s didFinishSpeechUtterance:(AVSpeechUtterance *)u
{
    [self finish:u ok:YES];
}

- (void)speechSynthesizer:(AVSpeechSynthesizer *)s didCancelSpeechUtterance:(AVSpeechUtterance *)u
{
    [self finish:u ok:NO];
}

- (void)closeEar
{
    if (self.engine != nil) {
        [self.engine.inputNode removeTapOnBus:0];
        [self.engine stop];
        self.engine = nil;
    }
    [self.request endAudio];
    self.request = nil;
}
@end

static SalamSpeech *speech_get(void)
{
    static SalamSpeech *one;
    if (one == nil) {
        one = [[SalamSpeech alloc] init];
    }
    return one;
}

static NSString *speech_ns(const char *s)
{
    NSString *t = s != NULL ? [NSString stringWithUTF8String:s] : nil;
    return t != nil ? t : @"";
}

/* Gives the audio session back to the audio feature, or lets other apps play again. An app with media
 * elements keeps the session, because switching it off would stop its players. */
static void speech_release(void)
{
    speech_holds = 0;
    if (salam_ios_audio_running()) {
        salam_ios_audio_session();
    } else if (!salam_ios_media_built() && speech_say_state != 1 && speech_say_state != 2) {
        AVAudioSession *s = [AVAudioSession sharedInstance];
        [s setCategory:AVAudioSessionCategoryPlayback mode:AVAudioSessionModeDefault options:0 error:nil];
        [s setActive:NO withOptions:AVAudioSessionSetActiveOptionNotifyOthersOnDeactivation error:nil];
    } else {
        [[AVAudioSession sharedInstance] setCategory:AVAudioSessionCategoryPlayback mode:AVAudioSessionModeDefault options:0 error:nil];
    }
}

static void speech_close(BOOL drop)
{
    SalamSpeech *me = speech_get();
    if (me.engine != nil) {
        [me closeEar];
        speech_release();
    }
    if (drop) {
        [me.task cancel];
        me.task = nil;
    }
}

int salam_host_speech_info(int what)
{
    switch (what) {
    case 0:
        return 1;
    case 1:
        return [SFSpeechRecognizer supportedLocales].count > 0 ? 1 : 0;
    case 2:
        return speech_say_state;
    case 3:
        return speech_spoken;
    case 4:
        return speech_broken;
    case 5:
        return speech_ear_state;
    default:
        return 0;
    }
}

static int speech_say(const char *text, const char *language, const char *voice, double rate, double pitch, double volume)
{
    SalamSpeech *me = speech_get();
    me.now = nil;
    [me.synth stopSpeakingAtBoundary:AVSpeechBoundaryImmediate];
    AVSpeechUtterance *u = [AVSpeechUtterance speechUtteranceWithString:speech_ns(text)];
    NSString *lang = speech_ns(language);
    NSString *name = speech_ns(voice);
    AVSpeechSynthesisVoice *v = name.length > 0 ? [AVSpeechSynthesisVoice voiceWithIdentifier:name] : nil;
    if (v == nil && lang.length > 0) {
        v = [AVSpeechSynthesisVoice voiceWithLanguage:lang];
    }
    if (v != nil) {
        u.voice = v;
    }
    double speed = rate < 1.0 ? 0.5 * rate : 0.5 + (rate - 1.0) * 0.1;
    u.rate = (float)fmin(fmax(speed, AVSpeechUtteranceMinimumSpeechRate), AVSpeechUtteranceMaximumSpeechRate);
    u.pitchMultiplier = (float)fmin(fmax(pitch, 0.5), 2.0);
    u.volume = (float)volume;
    me.now = u;
    speech_say_state = 1;
    speech_begun = 0;
    [me.synth speakUtterance:u];
    return 1;
}

int salam_host_speech_speak(const char *text, const char *language, const char *voice, double rate, double pitch, double volume)
{
    __block int r = 0;
    run_main_sync(^{
        r = speech_say(text, language, voice, rate, pitch, volume);
    });
    return r;
}

static void speech_run(int mine, NSString *lang)
{
    SalamSpeech *me = speech_get();
    if (mine != speech_ear) {
        return;
    }
    SFSpeechRecognizer *r = lang.length > 0 ? [[SFSpeechRecognizer alloc] initWithLocale:[NSLocale localeWithLocaleIdentifier:lang]] : [[SFSpeechRecognizer alloc] init];
    AVAudioSession *session = [AVAudioSession sharedInstance];
    if (r == nil || !r.available) {
        speech_ear_to(mine, 4);
        return;
    }
    if (![session setCategory:AVAudioSessionCategoryPlayAndRecord mode:AVAudioSessionModeMeasurement options:AVAudioSessionCategoryOptionDefaultToSpeaker error:NULL] || ![session setActive:YES error:NULL]) {
        speech_release();
        speech_ear_to(mine, 4);
        return;
    }
    speech_holds = 1;
    SFSpeechAudioBufferRecognitionRequest *ask = [[SFSpeechAudioBufferRecognitionRequest alloc] init];
    ask.shouldReportPartialResults = YES;
    AVAudioEngine *engine = [[AVAudioEngine alloc] init];
    AVAudioFormat *format = [engine.inputNode outputFormatForBus:0];
    if (format.sampleRate <= 0 || format.channelCount == 0) {
        speech_release();
        speech_ear_to(mine, 4);
        return;
    }
    [engine.inputNode installTapOnBus:0 bufferSize:1024 format:format block:^(AVAudioPCMBuffer *buffer, AVAudioTime *when) {
        (void)when;
        [ask appendAudioPCMBuffer:buffer];
    }];
    me.recognizer = r;
    me.request = ask;
    me.engine = engine;
    me.task = [r recognitionTaskWithRequest:ask resultHandler:^(SFSpeechRecognitionResult *result, NSError *error) {
        dispatch_async(dispatch_get_main_queue(), ^{
            if (mine != speech_ear) {
                return;
            }
            NSString *text = result.bestTranscription.formattedString;
            if (text.length > 0) {
                [me.texts appendFormat:@"%@%@\x1e", result.isFinal ? @"1" : @"0", text];
                speech_changed(213);
            }
            if (error != nil || result.isFinal) {
                BOOL stopping = me.engine == nil;
                speech_close(NO);
                me.task = nil;
                speech_ear_to(mine, error != nil && !stopping ? 4 : 0);
            }
        });
    }];
    [engine prepare];
    if (![engine startAndReturnError:NULL]) {
        speech_close(YES);
        speech_ear_to(mine, 4);
        return;
    }
    speech_ear_to(mine, 2);
}

int salam_host_speech_listen(const char *language)
{
    NSString *lang = speech_ns(language);
    __block int mine = 0;
    run_main_sync(^{
        mine = ++speech_ear;
        speech_close(YES);
        [speech_get().texts setString:@""];
        speech_ear_state = 1;
    });
    int turn = mine;
    [SFSpeechRecognizer requestAuthorization:^(SFSpeechRecognizerAuthorizationStatus status) {
        dispatch_async(dispatch_get_main_queue(), ^{
            if (turn != speech_ear) {
                return;
            }
            if (status != SFSpeechRecognizerAuthorizationStatusAuthorized) {
                speech_ear_to(turn, 3);
                return;
            }
            [[AVAudioSession sharedInstance] requestRecordPermission:^(BOOL granted) {
                dispatch_async(dispatch_get_main_queue(), ^{
                    if (!granted) {
                        speech_ear_to(turn, 3);
                    } else {
                        speech_run(turn, lang);
                    }
                });
            }];
        });
    }];
    return 1;
}

static int speech_control(int op)
{
    SalamSpeech *me = speech_get();
    int was = speech_say_state;
    int ear = speech_ear_state;
    BOOL live = was == 1 || was == 2;
    switch (op) {
    case 0:
        me.now = nil;
        speech_say_state = 0;
        [me.synth stopSpeakingAtBoundary:AVSpeechBoundaryImmediate];
        return live || was == 5;
    case 1:
        if (!live || ![me.synth pauseSpeakingAtBoundary:AVSpeechBoundaryImmediate]) {
            return 0;
        }
        speech_say_state = 5;
        return 1;
    case 2:
        if (was != 5 || ![me.synth continueSpeaking]) {
            return 0;
        }
        speech_say_state = speech_begun ? 2 : 1;
        return 1;
    case 3:
        if (ear != 1 && ear != 2) {
            return 0;
        }
        if (me.task == nil) {
            speech_ear++;
            speech_ear_state = 0;
        } else {
            int mine = speech_ear;
            speech_ear_state = 1;
            speech_close(NO);
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(6 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
                if (mine == speech_ear && speech_ear_state == 1) {
                    speech_close(YES);
                    speech_ear_to(mine, 0);
                    speech_ear++;
                }
            });
        }
        return 1;
    case 4:
        speech_ear++;
        speech_ear_state = 0;
        [me.texts setString:@""];
        speech_close(YES);
        return ear == 1 || ear == 2;
    default:
        return 0;
    }
}

int salam_host_speech_control(int op)
{
    __block int r = 0;
    run_main_sync(^{
        r = speech_control(op);
    });
    return r;
}

char *salam_host_speech_text(int what)
{
    NSMutableString *out = [NSMutableString string];
    if (what == 1) {
        run_main_sync(^{
            NSMutableString *texts = speech_get().texts;
            [out appendString:texts];
            [texts setString:@""];
        });
    } else {
        for (AVSpeechSynthesisVoice *v in [AVSpeechSynthesisVoice speechVoices]) {
            [out appendFormat:@"%@\x1f%@\x1f%@\x1e", v.identifier, v.name, v.language];
        }
    }
    const char *raw = out.UTF8String;
    return raw != NULL && raw[0] != 0 ? strdup(raw) : NULL;
}

int salam_ios_speech_running(void)
{
    return speech_holds;
}
#else
int salam_ios_speech_running(void)
{
    return 0;
}
#endif
