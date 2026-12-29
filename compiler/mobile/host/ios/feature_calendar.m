/* calendar: device.agenda over EventKit (see docs/design/CALENDAR_API.md). EventKit is linked only when
 * the app uses the calendar (SALAM_HOST_CALENDAR). The records are the ones Agenda.kt reads and writes on
 * Android.
 * op: 0 sources, 1 events, 2 save, 3 delete, 4 access, 5 ask. The reply starts with '+' (value) or '-' (error text). */

#include "salam_host_ios.h"

#if SALAM_HOST_CALENDAR
#import <EventKit/EventKit.h>

#define CAL_DAY 86400

static EKEventStore *cal_store(void)
{
    static EKEventStore *store;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        store = [EKEventStore new];
    });
    return store;
}

static int cal_access(void)
{
    NSInteger s = (NSInteger)[EKEventStore authorizationStatusForEntityType:EKEntityTypeEvent];
    if (s == 0) {
        return 0;
    }
    return s == 3 ? 1 : 2;
}

static void cal_answered(void)
{
    [cal_store() reset];
    salam_host_post(SALAM_EV_DEVICE, 1, 0, 0, 0, 0, NULL);
}

static void cal_ask(void)
{
    NSInteger s = (NSInteger)[EKEventStore authorizationStatusForEntityType:EKEntityTypeEvent];
    if (s != 0 && s != 4) {
        salam_host_post(SALAM_EV_DEVICE, 1, 0, 0, 0, 0, NULL);
        return;
    }
    if (@available(iOS 17.0, *)) {
        [cal_store() requestFullAccessToEventsWithCompletion:^(BOOL granted, NSError *err) {
            cal_answered();
        }];
    } else {
        [cal_store() requestAccessToEntityType:EKEntityTypeEvent
                                    completion:^(BOOL granted, NSError *err) {
                                        cal_answered();
                                    }];
    }
}

static NSString *cal_plain(NSString *s)
{
    if (s == nil) {
        return @"";
    }
    s = [s stringByReplacingOccurrencesOfString:@"\x1e" withString:@" "];
    return [s stringByReplacingOccurrencesOfString:@"\x1f" withString:@" "];
}

static NSString *cal_fail(NSString *why)
{
    return [@"-" stringByAppendingString:why];
}

static NSTimeZone *cal_utc(void)
{
    return [NSTimeZone timeZoneForSecondsFromGMT:0];
}

static NSTimeZone *cal_zone(NSString *utc, NSString *name)
{
    if ([utc isEqualToString:@"1"]) {
        return cal_utc();
    }
    NSTimeZone *zone = name.length > 0 ? [NSTimeZone timeZoneWithName:name] : nil;
    return zone != nil ? zone : NSTimeZone.localTimeZone;
}

static NSCalendar *cal_gregorian(NSTimeZone *zone)
{
    NSCalendar *c = [[NSCalendar alloc] initWithCalendarIdentifier:NSCalendarIdentifierGregorian];
    c.timeZone = zone;
    return c;
}

/* A wall clock time, given as if it were UTC, to the instant it names in the zone. */
static NSDate *cal_instant(long long wall, NSTimeZone *zone)
{
    NSCalendarUnit units = NSCalendarUnitYear | NSCalendarUnitMonth | NSCalendarUnitDay | NSCalendarUnitHour |
                           NSCalendarUnitMinute | NSCalendarUnitSecond;
    NSDateComponents *parts = [cal_gregorian(cal_utc()) components:units
                                                          fromDate:[NSDate dateWithTimeIntervalSince1970:(NSTimeInterval)wall]];
    return [cal_gregorian(zone) dateFromComponents:parts];
}

static long long cal_wall(NSDate *date, NSTimeZone *zone)
{
    return (long long)date.timeIntervalSince1970 + [zone secondsFromGMTForDate:date];
}

static long long cal_midnight(long long wall)
{
    return wall - ((wall % CAL_DAY) + CAL_DAY) % CAL_DAY;
}

static int cal_alarm(EKEvent *event)
{
    for (EKAlarm *a in event.alarms) {
        if (a.absoluteDate == nil && a.relativeOffset <= 0) {
            return (int)(-a.relativeOffset / 60);
        }
    }
    return -1;
}

static void cal_numbers(NSMutableString *out, NSString *key, NSArray<NSNumber *> *list)
{
    if (list.count == 0) {
        return;
    }
    [out appendFormat:@";%@=%@", key, [[list valueForKey:@"stringValue"] componentsJoinedByString:@","]];
}

static NSString *cal_rule(EKEvent *event)
{
    EKRecurrenceRule *rule = event.recurrenceRules.firstObject;
    if (rule == nil) {
        return @"";
    }
    NSString *freq = @"DAILY";
    if (rule.frequency == EKRecurrenceFrequencyWeekly) {
        freq = @"WEEKLY";
    } else if (rule.frequency == EKRecurrenceFrequencyMonthly) {
        freq = @"MONTHLY";
    } else if (rule.frequency == EKRecurrenceFrequencyYearly) {
        freq = @"YEARLY";
    }
    NSMutableString *out = [NSMutableString stringWithFormat:@"FREQ=%@", freq];
    if (rule.interval > 1) {
        [out appendFormat:@";INTERVAL=%ld", (long)rule.interval];
    }
    if (rule.recurrenceEnd.occurrenceCount > 0) {
        [out appendFormat:@";COUNT=%lu", (unsigned long)rule.recurrenceEnd.occurrenceCount];
    } else if (rule.recurrenceEnd.endDate != nil) {
        NSCalendarUnit units = NSCalendarUnitYear | NSCalendarUnitMonth | NSCalendarUnitDay | NSCalendarUnitHour |
                               NSCalendarUnitMinute | NSCalendarUnitSecond;
        NSTimeZone *zone = event.allDay ? NSTimeZone.localTimeZone : cal_utc();
        NSDateComponents *p = [cal_gregorian(zone) components:units fromDate:rule.recurrenceEnd.endDate];
        [out appendFormat:@";UNTIL=%04ld%02ld%02ld", (long)p.year, (long)p.month, (long)p.day];
        if (!event.allDay) {
            [out appendFormat:@"T%02ld%02ld%02ldZ", (long)p.hour, (long)p.minute, (long)p.second];
        }
    }
    if (rule.daysOfTheWeek.count > 0) {
        NSArray<NSString *> *names = @[ @"SU", @"MO", @"TU", @"WE", @"TH", @"FR", @"SA" ];
        NSMutableArray<NSString *> *days = [NSMutableArray new];
        for (EKRecurrenceDayOfWeek *d in rule.daysOfTheWeek) {
            NSString *name = names[(NSUInteger)(d.dayOfTheWeek - 1) % 7];
            [days addObject:d.weekNumber != 0 ? [NSString stringWithFormat:@"%ld%@", (long)d.weekNumber, name] : name];
        }
        [out appendFormat:@";BYDAY=%@", [days componentsJoinedByString:@","]];
    }
    cal_numbers(out, @"BYMONTHDAY", rule.daysOfTheMonth);
    cal_numbers(out, @"BYMONTH", rule.monthsOfTheYear);
    cal_numbers(out, @"BYWEEKNO", rule.weeksOfTheYear);
    cal_numbers(out, @"BYYEARDAY", rule.daysOfTheYear);
    cal_numbers(out, @"BYSETPOS", rule.setPositions);
    return out;
}

static NSString *cal_sources(void)
{
    NSMutableArray<NSString *> *out = [NSMutableArray new];
    for (EKCalendar *c in [cal_store() calendarsForEntityType:EKEntityTypeEvent]) {
        CGFloat r = 0, g = 0, b = 0, a = 1;
        uint32_t color = 0;
        if (c.CGColor != NULL && [[UIColor colorWithCGColor:c.CGColor] getRed:&r green:&g blue:&b alpha:&a]) {
            color = ((uint32_t)(a * 255) << 24) | ((uint32_t)(r * 255) << 16) | ((uint32_t)(g * 255) << 8) | (uint32_t)(b * 255);
        }
        [out addObject:[NSString stringWithFormat:@"%@\x1f%@\x1f%@\x1f%d\x1f%d", cal_plain(c.calendarIdentifier), cal_plain(c.title),
                                                  cal_plain(c.source.title), c.allowsContentModifications ? 1 : 0, (int32_t)color]];
    }
    return [@"+" stringByAppendingString:[out componentsJoinedByString:@"\x1e"]];
}

static NSString *cal_events(NSArray<NSString *> *part)
{
    if (part.count < 8) {
        return cal_fail(@"the range is not complete");
    }
    NSDate *begin = cal_instant(part[0].longLongValue, cal_zone(part[1], part[2]));
    NSDate *end = cal_instant(part[3].longLongValue, cal_zone(part[4], part[5]));
    NSInteger limit = part[7].integerValue;
    NSArray<EKCalendar *> *only = nil;
    if (part[6].length > 0) {
        EKCalendar *c = [cal_store() calendarWithIdentifier:part[6]];
        if (c == nil) {
            return @"+";
        }
        only = @[ c ];
    }
    if ([end compare:begin] != NSOrderedDescending) {
        return @"+";
    }
    NSPredicate *range = [cal_store() predicateForEventsWithStartDate:begin endDate:end calendars:only];
    NSArray<EKEvent *> *found = [[cal_store() eventsMatchingPredicate:range] sortedArrayUsingSelector:@selector(compareStartDateWithEvent:)];
    NSMutableArray<NSString *> *out = [NSMutableArray new];
    for (EKEvent *e in found) {
        if ((NSInteger)out.count >= limit) {
            break;
        }
        NSTimeZone *zone = e.timeZone != nil && !e.allDay ? e.timeZone : NSTimeZone.localTimeZone;
        long long start = cal_wall(e.startDate, zone);
        long long finish = cal_wall(e.endDate, zone);
        if (e.allDay) {
            long long last = cal_midnight(finish);
            start = cal_midnight(start);
            if (last == finish && last > start) {
                last -= CAL_DAY;
            }
            finish = (last > start ? last : start) + CAL_DAY;
        }
        [out addObject:[NSString stringWithFormat:@"%@\x1f%@\x1f%@\x1f%@\x1f%lld\x1f%lld\x1f%d\x1f%@\x1f%@\x1f%d",
                                                  cal_plain(e.eventIdentifier), cal_plain(e.title), cal_plain(e.notes),
                                                  cal_plain(e.location), start, finish, e.allDay ? 1 : 0,
                                                  e.allDay ? @"" : cal_plain(zone.name), cal_rule(e), cal_alarm(e)]];
    }
    return [@"+" stringByAppendingString:[out componentsJoinedByString:@"\x1e"]];
}

static NSString *cal_save(NSArray<NSString *> *part)
{
    if (part.count < 14) {
        return cal_fail(@"the event is not complete");
    }
    if (part[12].length > 0) {
        return cal_fail(@"a repeating event cannot be saved on iOS yet");
    }
    EKEventStore *store = cal_store();
    BOOL editing = part[0].length > 0;
    EKEvent *event = nil;
    if (editing) {
        event = [store eventWithIdentifier:part[0]];
        if (event == nil) {
            return cal_fail(@"no event has this uid");
        }
        if (event.hasRecurrenceRules || event.isDetached) {
            return cal_fail(@"a repeating event cannot be edited yet");
        }
    } else {
        event = [EKEvent eventWithEventStore:store];
        EKCalendar *c = part[1].length > 0 ? [store calendarWithIdentifier:part[1]] : store.defaultCalendarForNewEvents;
        if (c == nil) {
            return cal_fail(part[1].length > 0 ? @"no calendar has this id" : @"there is no calendar to write to");
        }
        event.calendar = c;
    }
    event.title = part[2];
    event.notes = part[3];
    event.location = part[4];
    long long start = part[5].longLongValue;
    long long finish = part[8].longLongValue;
    if ([part[11] isEqualToString:@"1"]) {
        long long last = finish - CAL_DAY > start ? finish - CAL_DAY : start;
        event.allDay = YES;
        event.timeZone = nil;
        event.startDate = cal_instant(start, NSTimeZone.localTimeZone);
        event.endDate = cal_instant(last, NSTimeZone.localTimeZone);
    } else {
        NSTimeZone *from = cal_zone(part[6], part[7]);
        NSTimeZone *to = cal_zone(part[9], part[10]);
        BOOL same = editing && !event.allDay && [event.timeZone.name isEqualToString:from.name];
        NSDate *first = same && cal_wall(event.startDate, from) == start ? event.startDate : cal_instant(start, from);
        NSDate *second = same && cal_wall(event.endDate, to) == finish ? event.endDate : cal_instant(finish, to);
        event.allDay = NO;
        event.timeZone = from;
        event.startDate = first;
        event.endDate = second;
    }
    int minutes = part[13].intValue;
    if (minutes != cal_alarm(event)) {
        event.alarms = minutes >= 0 ? @[ [EKAlarm alarmWithRelativeOffset:-60.0 * minutes] ] : nil;
    }
    NSError *error = nil;
    if (![store saveEvent:event span:EKSpanThisEvent commit:YES error:&error]) {
        [store reset];
        return cal_fail(error.localizedDescription != nil ? error.localizedDescription : @"the event was not saved");
    }
    return [@"+" stringByAppendingString:cal_plain(event.eventIdentifier)];
}

static NSString *cal_delete(NSString *uid)
{
    EKEventStore *store = cal_store();
    EKEvent *event = uid.length > 0 ? [store eventWithIdentifier:uid] : nil;
    if (event == nil) {
        return cal_fail(@"no event has this uid");
    }
    NSError *error = nil;
    EKSpan span = event.hasRecurrenceRules ? EKSpanFutureEvents : EKSpanThisEvent;
    if (![store removeEvent:event span:span commit:YES error:&error]) {
        [store reset];
        return cal_fail(error.localizedDescription != nil ? error.localizedDescription : @"the event was not deleted");
    }
    return @"+";
}

static NSString *cal_run(int op, NSString *record)
{
    if (op == 4) {
        return [NSString stringWithFormat:@"+%d", cal_access()];
    }
    if (op == 5) {
        cal_ask();
        return @"+";
    }
    if (cal_access() != 1) {
        return cal_fail(@"no calendar permission; call RequestAccess first");
    }
    if (op == 0) {
        return cal_sources();
    }
    if (op == 3) {
        return cal_delete(record);
    }
    NSArray<NSString *> *part = [record componentsSeparatedByString:@"\x1f"];
    return op == 1 ? cal_events(part) : cal_save(part);
}
#endif

const char *salam_host_calendar(int op, const char *record)
{
#if SALAM_HOST_CALENDAR
    static _Thread_local char *reply;
    free(reply);
    reply = NULL;
    @autoreleasepool {
        NSString *text = record != NULL ? [NSString stringWithUTF8String:record] : nil;
        const char *utf8 = cal_run(op, text != nil ? text : @"").UTF8String;
        reply = utf8 != NULL ? strdup(utf8) : NULL;
    }
    return reply != NULL ? reply : "-the calendar call failed";
#else
    (void)op;
    (void)record;
    return "-this app is built without the calendar";
#endif
}
