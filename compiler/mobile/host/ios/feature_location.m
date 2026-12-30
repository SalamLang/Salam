/* location: continuous location and compass heading (see docs/design/DEVICE_APIS.md).
 * Event kinds: 130 fix, 131 failed, 132 heading. */

static pthread_mutex_t location_mu = PTHREAD_MUTEX_INITIALIZER;
static int location_state;
static int location_gen;
static int location_posted;
static double location_fix[10];
static double location_min_interval;
static double location_last_time;
static int location_heading_running;
static int location_heading_gen;
static int location_heading_posted;
static double location_heading_val[5];

@interface SalamLocationWatch : NSObject <CLLocationManagerDelegate>
@property(strong, nonatomic) CLLocationManager *manager;
@property(assign, nonatomic) BOOL updating;
@property(assign, nonatomic) BOOL heading;
@property(assign, nonatomic) int gen;
@property(assign, nonatomic) int headingGen;
@end

static SalamLocationWatch *location_watch;

@implementation SalamLocationWatch

- (CLLocationManager *)lm
{
    if (self.manager == nil) {
        self.manager = [CLLocationManager new];
        self.manager.delegate = self;
        self.manager.pausesLocationUpdatesAutomatically = NO;
    }
    return self.manager;
}

- (void)denied
{
    [self.manager stopUpdatingLocation];
    self.updating = NO;
    pthread_mutex_lock(&location_mu);
    int was = self.gen == location_gen && (location_state == 1 || location_state == 2);
    if (was) {
        location_state = 3;
    }
    pthread_mutex_unlock(&location_mu);
    if (was) {
        salam_host_post(SALAM_EV_DEVICE, 131, 0, 0, 0, 0, NULL);
    }
}

- (void)locationManager:(CLLocationManager *)manager didUpdateLocations:(NSArray<CLLocation *> *)locations
{
    CLLocation *l = locations.lastObject;
    if (l == nil || l.horizontalAccuracy < 0) {
        return;
    }
    double t = l.timestamp.timeIntervalSince1970 * 1000.0;
    int post = 0;
    pthread_mutex_lock(&location_mu);
    if (self.gen == location_gen && (location_state == 1 || location_state == 2) && (location_last_time == 0 || t - location_last_time >= location_min_interval)) {
        location_last_time = t;
        location_fix[0] += 1;
        location_fix[1] = l.coordinate.latitude;
        location_fix[2] = l.coordinate.longitude;
        location_fix[3] = l.horizontalAccuracy;
        location_fix[4] = l.verticalAccuracy >= 0 ? l.altitude : 0;
        location_fix[5] = l.verticalAccuracy >= 0 ? l.verticalAccuracy : -1;
        location_fix[6] = l.speed >= 0 ? l.speed : -1;
        location_fix[7] = l.course >= 0 ? l.course : -1;
        location_fix[8] = t;
        location_fix[9] = 0;
        location_state = 2;
        post = !location_posted;
        location_posted = 1;
    }
    pthread_mutex_unlock(&location_mu);
    if (post) {
        salam_host_post(SALAM_EV_DEVICE, 130, 0, 0, 0, 0, NULL);
    }
}

- (void)locationManager:(CLLocationManager *)manager didUpdateHeading:(CLHeading *)h
{
    if (h.headingAccuracy < 0) {
        return;
    }
    int post = 0;
    pthread_mutex_lock(&location_mu);
    if (self.headingGen == location_heading_gen && location_heading_running) {
        location_heading_val[0] += 1;
        location_heading_val[1] = h.magneticHeading;
        location_heading_val[2] = h.trueHeading >= 0 ? h.trueHeading : -1;
        location_heading_val[3] = h.headingAccuracy;
        location_heading_val[4] = h.timestamp.timeIntervalSince1970 * 1000.0;
        post = !location_heading_posted;
        location_heading_posted = 1;
    }
    pthread_mutex_unlock(&location_mu);
    if (post) {
        salam_host_post(SALAM_EV_DEVICE, 132, 0, 0, 0, 0, NULL);
    }
}

- (void)locationManager:(CLLocationManager *)manager didFailWithError:(NSError *)error
{
    if (error.code == kCLErrorDenied) {
        [self denied];
    }
}

- (void)locationManagerDidChangeAuthorization:(CLLocationManager *)manager
{
    CLAuthorizationStatus s = location_status(manager);
    if (self.updating && (s == kCLAuthorizationStatusDenied || s == kCLAuthorizationStatusRestricted)) {
        [self denied];
    }
}

- (BOOL)locationManagerShouldDisplayHeadingCalibration:(CLLocationManager *)manager
{
    return NO;
}

@end

static SalamLocationWatch *location_object(void)
{
    if (location_watch == nil) {
        location_watch = [SalamLocationWatch new];
    }
    return location_watch;
}

int salam_host_location_watch(int accuracy, double min_distance, int min_interval_ms)
{
    if (accuracy < 0 || accuracy > 2) {
        return 0;
    }
    if (location_auth_state() != 1) {
        pthread_mutex_lock(&location_mu);
        location_state = 3;
        pthread_mutex_unlock(&location_mu);
        dispatch_async(dispatch_get_main_queue(), ^{
            SalamLocationWatch *w = location_object();
            [[w lm] stopUpdatingLocation];
            w.updating = NO;
        });
        return 0;
    }
    pthread_mutex_lock(&location_mu);
    location_state = 1;
    int gen = ++location_gen;
    location_min_interval = min_interval_ms > 0 ? min_interval_ms : 0;
    location_last_time = 0;
    pthread_mutex_unlock(&location_mu);
    dispatch_async(dispatch_get_main_queue(), ^{
        SalamLocationWatch *w = location_object();
        CLLocationManager *m = [w lm];
        if (accuracy == 0) {
            m.desiredAccuracy = kCLLocationAccuracyBest;
        } else if (accuracy == 1) {
            m.desiredAccuracy = kCLLocationAccuracyNearestTenMeters;
        } else {
            m.desiredAccuracy = kCLLocationAccuracyHundredMeters;
        }
        m.distanceFilter = min_distance > 0 ? min_distance : kCLDistanceFilterNone;
        [m stopUpdatingLocation];
        w.gen = gen;
        [m startUpdatingLocation];
        w.updating = YES;
    });
    return 1;
}

int salam_host_location_unwatch(void)
{
    int was;
    pthread_mutex_lock(&location_mu);
    was = location_state == 1 || location_state == 2;
    if (was) {
        location_state = 0;
    }
    pthread_mutex_unlock(&location_mu);
    dispatch_async(dispatch_get_main_queue(), ^{
        SalamLocationWatch *w = location_object();
        [[w lm] stopUpdatingLocation];
        w.updating = NO;
    });
    return was;
}

int salam_host_location_background(int on, const char *notice)
{
    (void)notice;
    /* Without the background mode in Info.plist CoreLocation raises an exception. */
    NSArray *modes = [NSBundle.mainBundle objectForInfoDictionaryKey:@"UIBackgroundModes"];
    if (![modes containsObject:@"location"]) {
        return 0;
    }
    dispatch_async(dispatch_get_main_queue(), ^{
        CLLocationManager *m = [location_object() lm];
        m.allowsBackgroundLocationUpdates = on != 0;
        m.showsBackgroundLocationIndicator = on != 0;
        if (on && location_status(m) == kCLAuthorizationStatusAuthorizedWhenInUse) {
            [m requestAlwaysAuthorization];
        }
    });
    return 1;
}

int salam_host_location_fix_get(double *out)
{
    pthread_mutex_lock(&location_mu);
    int s = location_state;
    memcpy(out, location_fix, sizeof location_fix);
    location_posted = 0;
    pthread_mutex_unlock(&location_mu);
    return s;
}

int salam_host_heading_available(void)
{
    return [CLLocationManager headingAvailable] ? 1 : 0;
}

int salam_host_heading_watch(double min_degrees)
{
    if (![CLLocationManager headingAvailable]) {
        return 0;
    }
    pthread_mutex_lock(&location_mu);
    location_heading_running = 1;
    int gen = ++location_heading_gen;
    pthread_mutex_unlock(&location_mu);
    dispatch_async(dispatch_get_main_queue(), ^{
        SalamLocationWatch *w = location_object();
        CLLocationManager *m = [w lm];
        m.headingFilter = min_degrees > 0 ? min_degrees : kCLHeadingFilterNone;
        [m stopUpdatingHeading];
        w.headingGen = gen;
        [m startUpdatingHeading];
        w.heading = YES;
    });
    return 1;
}

int salam_host_heading_unwatch(void)
{
    int was;
    pthread_mutex_lock(&location_mu);
    was = location_heading_running;
    location_heading_running = 0;
    pthread_mutex_unlock(&location_mu);
    dispatch_async(dispatch_get_main_queue(), ^{
        SalamLocationWatch *w = location_object();
        [[w lm] stopUpdatingHeading];
        w.heading = NO;
    });
    return was;
}

int salam_host_heading_get(double *out)
{
    pthread_mutex_lock(&location_mu);
    int s = location_heading_running;
    memcpy(out, location_heading_val, sizeof location_heading_val);
    location_heading_posted = 0;
    pthread_mutex_unlock(&location_mu);
    return s;
}
