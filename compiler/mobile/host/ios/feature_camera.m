/* camera: live frames through AVCaptureSession. See docs/design/DEVICE_APIS.md. */

#include "salam_host_ios.h"

#if SALAM_HOST_CAMERA
#include "../common/camera_frames.h"

@interface SalamCameraOutput : NSObject <AVCaptureVideoDataOutputSampleBufferDelegate>
@end

static AVCaptureSession *camera_session;
static AVCaptureDevice *camera_device;
static SalamCameraOutput *camera_delegate;
static dispatch_queue_t camera_queue;
static dispatch_queue_t camera_frames_queue;
static int camera_generation;
static int camera_session_generation;
static int camera_front_lens;
static int camera_orientation = 1;
static int camera_watching;

static int camera_facing_of(AVCaptureDevice *d)
{
    if (d.position == AVCaptureDevicePositionFront) {
        return 1;
    }
    if (d.position == AVCaptureDevicePositionBack) {
        return 0;
    }
    return 2;
}

static NSArray<AVCaptureDevice *> *camera_devices(void)
{
    AVCaptureDeviceDiscoverySession *s =
        [AVCaptureDeviceDiscoverySession discoverySessionWithDeviceTypes:@[ AVCaptureDeviceTypeBuiltInWideAngleCamera ]
                                                               mediaType:AVMediaTypeVideo
                                                                position:AVCaptureDevicePositionUnspecified];
    return s.devices;
}

/* Degrees to turn a frame clockwise so it is upright, from the interface orientation. */
static int camera_rotation(void)
{
    int o = __atomic_load_n(&camera_orientation, __ATOMIC_RELAXED);
    int front = __atomic_load_n(&camera_front_lens, __ATOMIC_RELAXED);
    switch (o) {
    case 2:
        return front ? 90 : 270;
    case 3:
        return front ? 180 : 0;
    case 4:
        return front ? 0 : 180;
    default:
        return front ? 270 : 90;
    }
}

static void camera_read_orientation(void)
{
    UIWindowScene *scene = top_controller().view.window.windowScene;
    int o = 1;
    if (scene != nil) {
        switch (scene.interfaceOrientation) {
        case UIInterfaceOrientationPortraitUpsideDown:
            o = 2;
            break;
        case UIInterfaceOrientationLandscapeRight:
            o = 3;
            break;
        case UIInterfaceOrientationLandscapeLeft:
            o = 4;
            break;
        default:
            o = 1;
            break;
        }
    }
    __atomic_store_n(&camera_orientation, o, __ATOMIC_RELAXED);
}

/* Open and Close take a new number first, so work for an older one cannot change the state any more. */
static int camera_next_generation(void)
{
    pthread_mutex_lock(&camera_mu);
    int gen = __atomic_add_fetch(&camera_generation, 1, __ATOMIC_SEQ_CST);
    pthread_mutex_unlock(&camera_mu);
    return gen;
}

static BOOL camera_enter_state(int gen, int s)
{
    pthread_mutex_lock(&camera_mu);
    BOOL current = gen == __atomic_load_n(&camera_generation, __ATOMIC_SEQ_CST);
    if (current) {
        camera_live = s == 1 || s == 2;
        camera_state_now = s;
    }
    pthread_mutex_unlock(&camera_mu);
    return current;
}

static void camera_post_state(int gen, int s)
{
    if (!camera_enter_state(gen, s)) {
        return;
    }
    salam_host_post(SALAM_EV_DEVICE, CAMERA_EV_STATE, 0, 0, 0, 0, NULL);
}

/* Runs on camera_queue. */
static void camera_stop_now(void)
{
    if (camera_session != nil) {
        [camera_session stopRunning];
        /* Wait for a frame that is still being copied. */
        dispatch_sync(camera_frames_queue, ^{
        });
    }
    camera_session = nil;
    camera_device = nil;
}

/* A notification about a session: only the current one may change the state, from `from` (0 for any) to `to`. */
static void camera_session_news(AVCaptureSession *s, int from, int to)
{
    dispatch_async(camera_queue, ^{
        if (s == nil || s != camera_session ||
            camera_session_generation != __atomic_load_n(&camera_generation, __ATOMIC_SEQ_CST)) {
            return;
        }
        if (from != 0 && camera_get_state() != from) {
            return;
        }
        if (to == 4) {
            camera_stop_now();
        }
        camera_post_state(camera_session_generation, to);
    });
}

static void camera_watch(void)
{
    if (camera_watching) {
        return;
    }
    camera_watching = 1;
    NSNotificationCenter *c = NSNotificationCenter.defaultCenter;
    [[UIDevice currentDevice] beginGeneratingDeviceOrientationNotifications];
    [c addObserverForName:UIDeviceOrientationDidChangeNotification
                   object:nil
                    queue:NSOperationQueue.mainQueue
               usingBlock:^(NSNotification *n) {
                   dispatch_async(dispatch_get_main_queue(), ^{
                       camera_read_orientation();
                   });
               }];
    [c addObserverForName:AVCaptureSessionWasInterruptedNotification
                   object:nil
                    queue:nil
               usingBlock:^(NSNotification *n) {
                   camera_session_news(n.object, 2, 1);
               }];
    [c addObserverForName:AVCaptureSessionInterruptionEndedNotification
                   object:nil
                    queue:nil
               usingBlock:^(NSNotification *n) {
                   camera_session_news(n.object, 1, 2);
               }];
    [c addObserverForName:AVCaptureSessionRuntimeErrorNotification
                   object:nil
                    queue:nil
               usingBlock:^(NSNotification *n) {
                   camera_session_news(n.object, 0, 4);
               }];
}

static void camera_init_queues(void)
{
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        camera_queue = dispatch_queue_create("ir.salamlang.camera", DISPATCH_QUEUE_SERIAL);
        camera_frames_queue = dispatch_queue_create("ir.salamlang.camera.frames", DISPATCH_QUEUE_SERIAL);
        camera_delegate = [SalamCameraOutput new];
    });
}

static NSString *camera_preset(int w, int h)
{
    long px = (long)w * (long)h;
    if (px <= 352L * 288L) {
        return AVCaptureSessionPreset352x288;
    }
    if (px <= 640L * 480L) {
        return AVCaptureSessionPreset640x480;
    }
    if (px <= 1280L * 720L) {
        return AVCaptureSessionPreset1280x720;
    }
    if (px <= 1920L * 1080L) {
        return AVCaptureSessionPreset1920x1080;
    }
    return AVCaptureSessionPreset3840x2160;
}

/* Runs on camera_queue. */
static void camera_start(int gen, AVCaptureDevice *d, int w, int h, int fps)
{
    NSError *err = nil;
    if (gen != __atomic_load_n(&camera_generation, __ATOMIC_SEQ_CST)) {
        return;
    }
    camera_stop_now();
    if (!camera_enter_state(gen, 1)) {
        return;
    }
    AVCaptureSession *s = [AVCaptureSession new];
    [s beginConfiguration];
    NSString *preset = camera_preset(w, h);
    if ([s canSetSessionPreset:preset]) {
        s.sessionPreset = preset;
    } else if ([s canSetSessionPreset:AVCaptureSessionPresetHigh]) {
        s.sessionPreset = AVCaptureSessionPresetHigh;
    }
    AVCaptureDeviceInput *input = [AVCaptureDeviceInput deviceInputWithDevice:d error:&err];
    AVCaptureVideoDataOutput *output = [AVCaptureVideoDataOutput new];
    output.videoSettings = @{(id)kCVPixelBufferPixelFormatTypeKey : @(kCVPixelFormatType_420YpCbCr8BiPlanarFullRange)};
    output.alwaysDiscardsLateVideoFrames = YES;
    [output setSampleBufferDelegate:camera_delegate queue:camera_frames_queue];
    if (input == nil || ![s canAddInput:input] || ![s canAddOutput:output]) {
        [s commitConfiguration];
        camera_post_state(gen, 4);
        return;
    }
    [s addInput:input];
    [s addOutput:output];
    [s commitConfiguration];
    if (fps > 0 && [d lockForConfiguration:&err]) {
        for (AVFrameRateRange *r in d.activeFormat.videoSupportedFrameRateRanges) {
            if (fps >= r.minFrameRate && fps <= r.maxFrameRate) {
                d.activeVideoMinFrameDuration = CMTimeMake(1, fps);
                d.activeVideoMaxFrameDuration = CMTimeMake(1, fps);
                break;
            }
        }
        [d unlockForConfiguration];
    }
    camera_session = s;
    camera_session_generation = gen;
    camera_device = d;
    __atomic_store_n(&camera_front_lens, camera_facing_of(d) == 1 ? 1 : 0, __ATOMIC_RELAXED);
    [s startRunning];
    if (gen != __atomic_load_n(&camera_generation, __ATOMIC_SEQ_CST)) {
        camera_stop_now();
        return;
    }
    if (!s.isRunning && !s.isInterrupted) {
        camera_stop_now();
        camera_post_state(gen, 4);
        return;
    }
    /* Started while another app holds the camera: iOS runs the session when that ends. */
    camera_post_state(gen, s.isRunning ? 2 : 1);
}

@implementation SalamCameraOutput
- (void)captureOutput:(AVCaptureOutput *)output
    didOutputSampleBuffer:(CMSampleBufferRef)sample
           fromConnection:(AVCaptureConnection *)connection
{
    CVImageBufferRef pb = CMSampleBufferGetImageBuffer(sample);
    if (pb == NULL || CVPixelBufferGetPlaneCount(pb) < 2) {
        return;
    }
    if (CVPixelBufferLockBaseAddress(pb, kCVPixelBufferLock_ReadOnly) != kCVReturnSuccess) {
        return;
    }
    int w = (int)CVPixelBufferGetWidth(pb);
    int h = (int)CVPixelBufferGetHeight(pb);
    int cw = (w + 1) / 2;
    int ch = (h + 1) / 2;
    const unsigned char *y = (const unsigned char *)CVPixelBufferGetBaseAddressOfPlane(pb, 0);
    const unsigned char *uv = (const unsigned char *)CVPixelBufferGetBaseAddressOfPlane(pb, 1);
    size_t yrow = CVPixelBufferGetBytesPerRowOfPlane(pb, 0);
    size_t uvrow = CVPixelBufferGetBytesPerRowOfPlane(pb, 1);
    unsigned char *dst = NULL;
    if (y != NULL && uv != NULL && yrow >= (size_t)w && uvrow >= (size_t)cw * 2 &&
        CVPixelBufferGetHeightOfPlane(pb, 0) >= (size_t)h && CVPixelBufferGetHeightOfPlane(pb, 1) >= (size_t)ch) {
        dst = camera_begin(w, h);
    }
    if (dst != NULL) {
        unsigned char *duv = dst + (size_t)w * (size_t)h;
        for (int j = 0; j < h; j++) {
            memcpy(dst + (size_t)j * (size_t)w, y + (size_t)j * yrow, (size_t)w);
        }
        for (int j = 0; j < ch; j++) {
            memcpy(duv + (size_t)j * (size_t)cw * 2, uv + (size_t)j * uvrow, (size_t)cw * 2);
        }
    }
    CVPixelBufferUnlockBaseAddress(pb, kCVPixelBufferLock_ReadOnly);
    if (dst == NULL) {
        return;
    }
    CMTime t = CMSampleBufferGetPresentationTimeStamp(sample);
    double ns = CMTIME_IS_VALID(t) ? CMTimeGetSeconds(t) * 1e9 : 0;
    if (camera_commit(camera_rotation(), ns)) {
        salam_host_post(SALAM_EV_DEVICE, CAMERA_EV_FRAME, 0, 0, 0, 0, NULL);
    }
}
@end

int salam_host_camera_supported(void)
{
    return camera_devices().count > 0 ? 1 : 0;
}

/* Static buffer, valid until the next call. */
const char *salam_host_camera_list(void)
{
    static char *copy;
    NSMutableArray<NSString *> *records = [NSMutableArray array];
    for (AVCaptureDevice *d in camera_devices()) {
        NSMutableOrderedSet<NSString *> *sizes = [NSMutableOrderedSet orderedSet];
        double low = 0;
        double high = 0;
        for (AVCaptureDeviceFormat *f in d.formats) {
            CMVideoDimensions dim = CMVideoFormatDescriptionGetDimensions(f.formatDescription);
            [sizes addObject:[NSString stringWithFormat:@"%dx%d", dim.width, dim.height]];
            for (AVFrameRateRange *r in f.videoSupportedFrameRateRanges) {
                if (low == 0 || r.minFrameRate < low) {
                    low = r.minFrameRate;
                }
                if (r.maxFrameRate > high) {
                    high = r.maxFrameRate;
                }
            }
        }
        [records addObject:[NSString stringWithFormat:@"%@\x1f%d\x1f%@\x1f%d\x1f%d", d.uniqueID, camera_facing_of(d),
                                                      [sizes.array componentsJoinedByString:@","], (int)low, (int)high]];
    }
    free(copy);
    copy = strdup([records componentsJoinedByString:@"\x1e"].UTF8String);
    return copy != NULL ? copy : "";
}

int salam_host_camera_open(int facing, int width, int height, int fps)
{
    if ([AVCaptureDevice authorizationStatusForMediaType:AVMediaTypeVideo] != AVAuthorizationStatusAuthorized) {
        camera_set_state(3);
        return 0;
    }
    AVCaptureDevice *pick = nil;
    NSArray<AVCaptureDevice *> *all = camera_devices();
    for (AVCaptureDevice *d in all) {
        if (camera_facing_of(d) == facing) {
            pick = d;
            break;
        }
    }
    if (pick == nil) {
        pick = all.firstObject;
    }
    if (pick == nil) {
        camera_set_state(4);
        return 0;
    }
    camera_init_queues();
    /* camera_start lets frames in once the old session is closed. */
    int gen = camera_next_generation();
    camera_forget();
    camera_set_state(1);
    dispatch_async(dispatch_get_main_queue(), ^{
        camera_watch();
        camera_read_orientation();
    });
    dispatch_async(camera_queue, ^{
        camera_start(gen, pick, width, height, fps);
    });
    return 1;
}

int salam_host_camera_close(void)
{
    camera_next_generation();
    camera_forget();
    if (camera_queue != nil) {
        dispatch_sync(camera_queue, ^{
            camera_stop_now();
        });
    }
    camera_forget();
    camera_set_state(0);
    return 1;
}

int salam_host_camera_state(void)
{
    return camera_get_state();
}

int salam_host_camera_torch(int on)
{
    __block int ok = 0;
    if (camera_queue == nil) {
        return 0;
    }
    dispatch_sync(camera_queue, ^{
        AVCaptureDevice *d = camera_device;
        NSError *err = nil;
        if (d == nil || !d.hasTorch || ![d lockForConfiguration:&err]) {
            return;
        }
        if (on) {
            ok = [d setTorchModeOnWithLevel:AVCaptureMaxAvailableTorchLevel error:&err] ? 1 : 0;
        } else {
            d.torchMode = AVCaptureTorchModeOff;
            ok = 1;
        }
        [d unlockForConfiguration];
    });
    return ok;
}

double salam_host_camera_seq(void)
{
    return camera_newest();
}

int salam_host_camera_read(unsigned char *out, int cap, int format, double *info)
{
    return camera_read(out, cap, format, info);
}
#endif
