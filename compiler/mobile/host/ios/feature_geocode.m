/* geocode: CLGeocoder. Newer systems point to MapKit, but CLGeocoder still works
 * everywhere the app runs. See docs/design/DEVICE_APIS.md. */

#include "salam_host_ios.h"
#import <CoreLocation/CoreLocation.h>

#define GEOCODE_SECONDS 15

static NSString *geocode_list(NSArray<CLPlacemark *> *found, int limit)
{
    NSMutableArray *out = [NSMutableArray new];
    for (CLPlacemark *p in found) {
        if (p.location == nil || (int)out.count >= limit) {
            continue;
        }
        NSMutableArray<NSString *> *parts = [NSMutableArray new];
        for (NSString *part in @[ p.name ?: @"", p.locality ?: @"", p.administrativeArea ?: @"", p.country ?: @"" ]) {
            if (part.length > 0 && ![parts containsObject:part]) {
                [parts addObject:part];
            }
        }
        [out addObject:@{
            @"display_name" : [parts componentsJoinedByString:@", "],
            @"lat" : [NSString stringWithFormat:@"%.7f", p.location.coordinate.latitude],
            @"lon" : [NSString stringWithFormat:@"%.7f", p.location.coordinate.longitude],
            @"address" : @{
                @"house_number" : p.subThoroughfare ?: @"",
                @"road" : p.thoroughfare ?: @"",
                @"city" : p.locality ?: @"",
                @"state" : p.administrativeArea ?: @"",
                @"country" : p.country ?: @"",
                @"country_code" : p.ISOcountryCode.lowercaseString ?: @"",
                @"postcode" : p.postalCode ?: @""
            }
        }];
    }
    NSData *json = [NSJSONSerialization dataWithJSONObject:out options:0 error:NULL];
    NSString *text = json != nil ? [[NSString alloc] initWithData:json encoding:NSUTF8StringEncoding] : nil;
    return text ?: @"!the geocoder failed";
}

/* CoreLocation answers on the main queue, so the wait must not block it. */
static const char *geocode_ask(NSString *query, int limit, CLLocation *at, const char *language)
{
    static char *copy;
    NSString *tag = language != NULL ? [NSString stringWithUTF8String:language] : nil;
    NSLocale *locale = tag.length > 0 ? [NSLocale localeWithLocaleIdentifier:tag] : nil;
    __block NSString *answer = nil;
    dispatch_semaphore_t done = dispatch_semaphore_create(0);
    CLGeocoder *geocoder = [CLGeocoder new];
    CLGeocodeCompletionHandler handler = ^(NSArray<CLPlacemark *> *found, NSError *error) {
        if (error != nil && error.code != kCLErrorGeocodeFoundNoResult) {
            answer = [@"!" stringByAppendingString:error.localizedDescription];
        } else {
            answer = geocode_list(found, limit);
        }
        dispatch_semaphore_signal(done);
    };
#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Wdeprecated-declarations"
    if (query != nil) {
        [geocoder geocodeAddressString:query inRegion:nil preferredLocale:locale completionHandler:handler];
    } else {
        [geocoder reverseGeocodeLocation:at preferredLocale:locale completionHandler:handler];
    }
    BOOL answered = NO;
    if (NSThread.isMainThread) {
        NSDate *end = [NSDate dateWithTimeIntervalSinceNow:GEOCODE_SECONDS];
        while (!answered && end.timeIntervalSinceNow > 0) {
            [NSRunLoop.currentRunLoop runMode:NSDefaultRunLoopMode beforeDate:[NSDate dateWithTimeIntervalSinceNow:0.05]];
            answered = dispatch_semaphore_wait(done, DISPATCH_TIME_NOW) == 0;
        }
    } else {
        answered = dispatch_semaphore_wait(done, dispatch_time(DISPATCH_TIME_NOW, (int64_t)(GEOCODE_SECONDS * NSEC_PER_SEC))) == 0;
    }
    if (!answered) {
        [geocoder cancelGeocode];
    }
#pragma clang diagnostic pop
    free(copy);
    copy = strdup(answered && answer != nil ? answer.UTF8String : "!the geocoder did not answer in time");
    return copy;
}

int salam_host_geocode_available(void)
{
    return 1;
}

const char *salam_host_geocode(const char *query, int limit, const char *language)
{
    NSString *text = query != NULL ? [NSString stringWithUTF8String:query] : nil;
    if (text.length == 0) {
        return "[]";
    }
    return geocode_ask(text, limit, nil, language);
}

const char *salam_host_geocode_reverse(double latitude, double longitude, const char *language)
{
    if (!CLLocationCoordinate2DIsValid(CLLocationCoordinate2DMake(latitude, longitude))) {
        return "!that is not a position on earth";
    }
    return geocode_ask(nil, 1, [[CLLocation alloc] initWithLatitude:latitude longitude:longitude], language);
}
