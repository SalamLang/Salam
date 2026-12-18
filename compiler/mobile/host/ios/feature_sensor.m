/* sensor: motion and environment sensors (see docs/design/DEVICE_APIS.md).
 * Values use the Android units and axes: m/s^2 with +z up when lying face up,
 * rad/s, uT, hPa, and a rotation quaternion in an east-north-up frame.
 * build-ios-app.sh sets SALAM_HOST_SENSOR and links CoreMotion when the app
 * calls these functions. */

#include "salam_host_ios.h"

#if SALAM_HOST_SENSOR
#import <CoreMotion/CoreMotion.h>

#define SENSOR_KINDS 10
#define SENSOR_EVENT 100
#define SENSOR_FRAME_NS (16 * NSEC_PER_MSEC)
#define SENSOR_G 9.80665

static pthread_mutex_t sensor_mu = PTHREAD_MUTEX_INITIALIZER;
static double sensor_values[SENSOR_KINDS][6];
static int sensor_seq[SENSOR_KINDS];
static int sensor_posted;
static int sensor_flushing;
static double sensor_altitude_base;
static int sensor_rates[SENSOR_KINDS];
static int sensor_paused;
static int sensor_watching;
static CMMotionManager *sensor_motion;
static CMPedometer *sensor_pedometer;
static CMAltimeter *sensor_altimeter;
static NSOperationQueue *sensor_queue;
static id sensor_proximity_observer;

static void sensor_flush(void)
{
    pthread_mutex_lock(&sensor_mu);
    sensor_flushing = 0;
    int post = !sensor_posted;
    sensor_posted = 1;
    pthread_mutex_unlock(&sensor_mu);
    if (post) {
        salam_host_post(SALAM_EV_DEVICE, SENSOR_EVENT, 0, 0, 0, 0, NULL);
    }
}

static void sensor_put(int kind, double x, double y, double z, double w, int accuracy, double t)
{
    pthread_mutex_lock(&sensor_mu);
    double *v = sensor_values[kind];
    v[0] = x;
    v[1] = y;
    v[2] = z;
    v[3] = w;
    v[4] = accuracy;
    v[5] = t;
    sensor_seq[kind]++;
    int schedule = !sensor_flushing;
    sensor_flushing = 1;
    pthread_mutex_unlock(&sensor_mu);
    if (schedule) {
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)SENSOR_FRAME_NS), dispatch_get_main_queue(), ^{
            sensor_flush();
        });
    }
}

static CMMotionManager *sensor_manager(void)
{
    if (sensor_motion == nil) {
        sensor_motion = [CMMotionManager new];
        sensor_queue = [NSOperationQueue new];
        sensor_queue.maxConcurrentOperationCount = 1;
    }
    return sensor_motion;
}

static int sensor_field_accuracy(CMMagneticFieldCalibrationAccuracy a)
{
    switch (a) {
    case CMMagneticFieldCalibrationAccuracyLow:
        return 1;
    case CMMagneticFieldCalibrationAccuracyMedium:
        return 2;
    case CMMagneticFieldCalibrationAccuracyHigh:
        return 3;
    default:
        return 0;
    }
}

static int sensor_available_main(int kind)
{
    CMMotionManager *m = sensor_manager();
    switch (kind) {
    case 0:
        return m.accelerometerAvailable ? 1 : 0;
    case 1:
        return m.gyroAvailable ? 1 : 0;
    case 2:
        return m.magnetometerAvailable ? 1 : 0;
    case 3:
    case 4:
    case 5:
        return m.deviceMotionAvailable ? 1 : 0;
    case 6:
        return [CMAltimeter isRelativeAltitudeAvailable] ? 1 : 0;
    case 8: {
        UIDevice *d = [UIDevice currentDevice];
        BOOL was = d.proximityMonitoringEnabled;
        d.proximityMonitoringEnabled = YES;
        BOOL ok = d.proximityMonitoringEnabled;
        d.proximityMonitoringEnabled = was;
        return ok ? 1 : 0;
    }
    case 9:
        return [CMPedometer isStepCountingAvailable] ? 1 : 0;
    default:
        return 0;
    }
}

static int sensor_motion_hz(void)
{
    int hz = sensor_rates[3];
    if (sensor_rates[4] > hz) {
        hz = sensor_rates[4];
    }
    if (sensor_rates[5] > hz) {
        hz = sensor_rates[5];
    }
    return hz;
}

static void sensor_start_motion(void)
{
    CMMotionManager *m = sensor_manager();
    int hz = sensor_motion_hz();
    if (hz <= 0) {
        [m stopDeviceMotionUpdates];
        return;
    }
    m.deviceMotionUpdateInterval = 1.0 / hz;
    if (m.deviceMotionActive) {
        return;
    }
    BOOL north = ([CMMotionManager availableAttitudeReferenceFrames] & CMAttitudeReferenceFrameXMagneticNorthZVertical) != 0;
    CMAttitudeReferenceFrame frame = north ? CMAttitudeReferenceFrameXMagneticNorthZVertical : CMAttitudeReferenceFrameXArbitraryCorrectedZVertical;
    [m startDeviceMotionUpdatesUsingReferenceFrame:frame
                                           toQueue:sensor_queue
                                       withHandler:^(CMDeviceMotion *d, NSError *err) {
                                           if (d == nil) {
                                               return;
                                           }
                                           double t = d.timestamp;
                                           CMAcceleration g = d.gravity;
                                           CMAcceleration u = d.userAcceleration;
                                           sensor_put(3, -g.x * SENSOR_G, -g.y * SENSOR_G, -g.z * SENSOR_G, 0, 3, t);
                                           sensor_put(4, -u.x * SENSOR_G, -u.y * SENSOR_G, -u.z * SENSOR_G, 0, 3, t);
                                           CMQuaternion q = d.attitude.quaternion;
                                           double x = q.x, y = q.y, z = q.z, w = q.w;
                                           if (north) {
                                               double r = M_SQRT1_2;
                                               x = r * q.x - r * q.y;
                                               y = r * q.y + r * q.x;
                                               z = r * q.z + r * q.w;
                                               w = r * q.w - r * q.z;
                                           }
                                           int acc = north ? sensor_field_accuracy(d.magneticField.accuracy) : 0;
                                           sensor_put(5, x, y, z, w, acc, t);
                                       }];
}

static int sensor_hw_start(int kind)
{
    CMMotionManager *m = sensor_manager();
    int hz = sensor_rates[kind];
    switch (kind) {
    case 0:
        m.accelerometerUpdateInterval = 1.0 / hz;
        if (!m.accelerometerActive) {
            [m startAccelerometerUpdatesToQueue:sensor_queue
                                    withHandler:^(CMAccelerometerData *d, NSError *err) {
                                        if (d != nil) {
                                            CMAcceleration a = d.acceleration;
                                            sensor_put(0, -a.x * SENSOR_G, -a.y * SENSOR_G, -a.z * SENSOR_G, 0, 3, d.timestamp);
                                        }
                                    }];
        }
        return 1;
    case 1:
        m.gyroUpdateInterval = 1.0 / hz;
        if (!m.gyroActive) {
            [m startGyroUpdatesToQueue:sensor_queue
                           withHandler:^(CMGyroData *d, NSError *err) {
                               if (d != nil) {
                                   CMRotationRate r = d.rotationRate;
                                   sensor_put(1, r.x, r.y, r.z, 0, 3, d.timestamp);
                               }
                           }];
        }
        return 1;
    case 2:
        m.magnetometerUpdateInterval = 1.0 / hz;
        if (!m.magnetometerActive) {
            [m startMagnetometerUpdatesToQueue:sensor_queue
                                   withHandler:^(CMMagnetometerData *d, NSError *err) {
                                       if (d != nil) {
                                           CMMagneticField f = d.magneticField;
                                           sensor_put(2, f.x, f.y, f.z, 0, 3, d.timestamp);
                                       }
                                   }];
        }
        return 1;
    case 3:
    case 4:
    case 5:
        sensor_start_motion();
        return 1;
    case 6:
        if (sensor_altimeter == nil) {
            double base = sensor_altitude_base;
            sensor_altimeter = [CMAltimeter new];
            [sensor_altimeter startRelativeAltitudeUpdatesToQueue:sensor_queue
                                                      withHandler:^(CMAltitudeData *d, NSError *err) {
                                                          if (d != nil) {
                                                              sensor_put(6, d.pressure.doubleValue * 10.0, base + d.relativeAltitude.doubleValue, 0, 0, 3, d.timestamp);
                                                          }
                                                      }];
        }
        return 1;
    case 8: {
        UIDevice *dev = [UIDevice currentDevice];
        dev.proximityMonitoringEnabled = YES;
        if (!dev.proximityMonitoringEnabled) {
            return 0;
        }
        if (sensor_proximity_observer == nil) {
            sensor_proximity_observer = [[NSNotificationCenter defaultCenter]
                addObserverForName:UIDeviceProximityStateDidChangeNotification
                            object:nil
                             queue:[NSOperationQueue mainQueue]
                        usingBlock:^(NSNotification *n) {
                            BOOL near = [UIDevice currentDevice].proximityState;
                            sensor_put(8, near ? 0.0 : 5.0, near ? 1.0 : 0.0, 0, 0, 3, [NSProcessInfo processInfo].systemUptime);
                        }];
        }
        return 1;
    }
    case 9:
        if (sensor_pedometer == nil) {
            sensor_pedometer = [CMPedometer new];
            [sensor_pedometer startPedometerUpdatesFromDate:[NSDate date]
                                                withHandler:^(CMPedometerData *d, NSError *err) {
                                                    if (d != nil) {
                                                        sensor_put(9, d.numberOfSteps.doubleValue, 0, 0, 0, 3, [NSProcessInfo processInfo].systemUptime);
                                                    }
                                                }];
        }
        return 1;
    default:
        return 0;
    }
}

static void sensor_hw_stop(int kind)
{
    CMMotionManager *m = sensor_manager();
    switch (kind) {
    case 0:
        [m stopAccelerometerUpdates];
        break;
    case 1:
        [m stopGyroUpdates];
        break;
    case 2:
        [m stopMagnetometerUpdates];
        break;
    case 3:
    case 4:
    case 5:
        if (sensor_motion_hz() <= 0 || sensor_paused) {
            [m stopDeviceMotionUpdates];
        } else {
            m.deviceMotionUpdateInterval = 1.0 / sensor_motion_hz();
        }
        break;
    case 6:
        [sensor_altimeter stopRelativeAltitudeUpdates];
        sensor_altimeter = nil;
        break;
    case 8:
        if (sensor_proximity_observer != nil) {
            [[NSNotificationCenter defaultCenter] removeObserver:sensor_proximity_observer];
            sensor_proximity_observer = nil;
        }
        [UIDevice currentDevice].proximityMonitoringEnabled = NO;
        break;
    case 9:
        [sensor_pedometer stopPedometerUpdates];
        sensor_pedometer = nil;
        break;
    default:
        break;
    }
}

static void sensor_watch(void)
{
    if (sensor_watching) {
        return;
    }
    sensor_watching = 1;
    sensor_paused = [UIApplication sharedApplication].applicationState == UIApplicationStateBackground ? 1 : 0;
    NSNotificationCenter *c = [NSNotificationCenter defaultCenter];
    [c addObserverForName:UIApplicationDidEnterBackgroundNotification
                   object:nil
                    queue:[NSOperationQueue mainQueue]
               usingBlock:^(NSNotification *n) {
                   sensor_paused = 1;
                   pthread_mutex_lock(&sensor_mu);
                   sensor_altitude_base = sensor_values[6][1];
                   pthread_mutex_unlock(&sensor_mu);
                   for (int k = 0; k < SENSOR_KINDS; k++) {
                       if (sensor_rates[k] > 0 && k != 9) {
                           sensor_hw_stop(k);
                       }
                   }
               }];
    [c addObserverForName:UIApplicationWillEnterForegroundNotification
                   object:nil
                    queue:[NSOperationQueue mainQueue]
               usingBlock:^(NSNotification *n) {
                   sensor_paused = 0;
                   for (int k = 0; k < SENSOR_KINDS; k++) {
                       if (sensor_rates[k] > 0) {
                           sensor_hw_start(k);
                       }
                   }
               }];
}

int salam_host_sensor_available(int kind)
{
    if (kind < 0 || kind >= SENSOR_KINDS) {
        return 0;
    }
    __block int r = 0;
    run_main_sync(^{
        r = sensor_available_main(kind);
    });
    return r;
}

int salam_host_sensor_start(int kind, int hz)
{
    if (kind < 0 || kind >= SENSOR_KINDS) {
        return 0;
    }
    if (hz < 1) {
        hz = 1;
    }
    if (hz > 1000) {
        hz = 1000;
    }
    __block int r = 0;
    run_main_sync(^{
        if (!sensor_available_main(kind)) {
            return;
        }
        sensor_watch();
        if (kind == 6 || kind == 9) {
            sensor_hw_stop(kind);
        }
        if (kind == 6) {
            pthread_mutex_lock(&sensor_mu);
            sensor_values[6][1] = 0;
            sensor_altitude_base = 0;
            pthread_mutex_unlock(&sensor_mu);
        }
        sensor_rates[kind] = hz;
        if (sensor_paused) {
            r = 1;
            return;
        }
        r = sensor_hw_start(kind);
        if (!r) {
            sensor_rates[kind] = 0;
        }
    });
    return r;
}

int salam_host_sensor_stop(int kind)
{
    if (kind < 0 || kind >= SENSOR_KINDS) {
        return 0;
    }
    run_main_sync(^{
        sensor_rates[kind] = 0;
        sensor_hw_stop(kind);
    });
    return 1;
}

int salam_host_sensor_read(int kind, double *out)
{
    if (kind < 0 || kind >= SENSOR_KINDS) {
        return 0;
    }
    pthread_mutex_lock(&sensor_mu);
    sensor_posted = 0;
    int n = sensor_seq[kind];
    if (out != NULL) {
        for (int i = 0; i < 6; i++) {
            out[i] = sensor_values[kind][i];
        }
    }
    pthread_mutex_unlock(&sensor_mu);
    return n;
}

#else

int salam_host_sensor_available(int kind)
{
    return 0;
}

int salam_host_sensor_start(int kind, int hz)
{
    return 0;
}

int salam_host_sensor_stop(int kind)
{
    return 0;
}

int salam_host_sensor_read(int kind, double *out)
{
    return 0;
}

#endif
