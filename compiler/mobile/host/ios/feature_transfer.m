/* transfer: background downloads with a background URLSession, so iOS goes on with them while
 * the app is suspended or closed, and wakes the app when they end. See docs/design/DEVICE_APIS.md.
 * A resumable upload speaks tus 1.0 (https://tus.io/protocols/resumable-upload). Each of its steps
 * is a task of the background session: "create" posts an empty body, "ask" is a HEAD for the
 * offset, "send" uploads the rest of the file. */

#include "salam_host_ios.h"

#if SALAM_HOST_TRANSFER

#define TRANSFER_CHANGED 260
#define TRANSFER_MAX 100
#define TRANSFER_TRIES 5

enum {
    TRANSFER_QUEUED = 1,
    TRANSFER_RUNNING,
    TRANSFER_PAUSED,
    TRANSFER_WAITING,
    TRANSFER_DONE,
    TRANSFER_FAILED,
    TRANSFER_CANCELLED
};

@interface SalamTransfer : NSObject <NSURLSessionDownloadDelegate>
@end

static NSURLSession *transfer_session;
static NSMutableDictionary<NSString *, NSMutableDictionary *> *transfer_records;
static NSObject *transfer_lock;
static void (^transfer_wake_done)(void);
static double transfer_posted;

static NSString *transfer_root(void)
{
    NSString *dir = NSSearchPathForDirectoriesInDomains(NSApplicationSupportDirectory, NSUserDomainMask, YES).firstObject;
    [NSFileManager.defaultManager createDirectoryAtPath:dir withIntermediateDirectories:YES attributes:nil error:nil];
    return dir.stringByStandardizingPath;
}

/* Kept in Library, outside the folder that downloads go to, and out of backups as it may hold request headers. */
static NSString *transfer_store_dir(void)
{
    NSString *lib = NSSearchPathForDirectoriesInDomains(NSLibraryDirectory, NSUserDomainMask, YES).firstObject;
    NSString *dir = [lib stringByAppendingPathComponent:@"Salam Transfer"];
    if (![NSFileManager.defaultManager fileExistsAtPath:dir]) {
        [NSFileManager.defaultManager createDirectoryAtPath:dir withIntermediateDirectories:YES attributes:nil error:nil];
        [[NSURL fileURLWithPath:dir] setResourceValue:@YES forKey:@"NSURLIsExcludedFromBackupKey" error:nil];
    }
    return dir;
}

static NSString *transfer_store_file(void)
{
    return [transfer_store_dir() stringByAppendingPathComponent:@"records.plist"];
}

static NSString *transfer_resume_file(NSString *tid)
{
    return [transfer_store_dir() stringByAppendingPathComponent:[tid stringByAppendingString:@".resume"]];
}

/* The place of a download inside the app's own folder, or nil when the path leaves it. */
static NSString *transfer_target(NSString *path)
{
    if (path.length == 0 || path.length > 512 || [path hasPrefix:@"/"] || [path containsString:@"\\"]) {
        return nil;
    }
    for (NSString *part in [path componentsSeparatedByString:@"/"]) {
        if (part.length == 0 || part.length > 255 || [part isEqualToString:@"."] || [part isEqualToString:@".."]) {
            return nil;
        }
    }
    for (NSUInteger i = 0; i < path.length; i++) {
        unichar c = [path characterAtIndex:i];
        if (c < 32 || c == 127) {
            return nil;
        }
    }
    NSString *root = transfer_root();
    NSString *file = [root stringByAppendingPathComponent:path].stringByStandardizingPath;
    return [file hasPrefix:[root stringByAppendingString:@"/"]] ? file : nil;
}

static NSString *transfer_staging(NSString *file, NSString *tid)
{
    return [file.stringByDeletingLastPathComponent
        stringByAppendingPathComponent:[NSString stringWithFormat:@".salam-%@.part", tid]];
}

static int transfer_finished(int state)
{
    return state == TRANSFER_DONE || state == TRANSFER_FAILED || state == TRANSFER_CANCELLED;
}

/* Call with transfer_lock held. */
static void transfer_save(void)
{
    [transfer_records writeToFile:transfer_store_file() atomically:YES];
}

static void transfer_post(int always)
{
    double now = [NSDate timeIntervalSinceReferenceDate];
    if (!always && now - transfer_posted < 0.25) {
        return;
    }
    transfer_posted = now;
    salam_host_post(SALAM_EV_DEVICE, TRANSFER_CHANGED, 0, 0, 0, 0, NULL);
}

/* A callback of the system may still finish a download that the launch check marked as failed. */
static int transfer_closed(int state)
{
    return state == TRANSFER_DONE || state == TRANSFER_CANCELLED;
}

static NSString *transfer_slice_file(NSString *tid)
{
    return [transfer_store_dir() stringByAppendingPathComponent:[tid stringByAppendingString:@".slice"]];
}

static void transfer_set(NSMutableDictionary *r, int state, NSString *error)
{
    r[@"state"] = @(state);
    r[@"error"] = error != nil ? error : @"";
    if (transfer_closed(state)) {
        [r removeObjectForKey:@"headers"];
    }
}

static NSURLSession *transfer_get_session(void);
static void transfer_tus_go(NSString *tid, double delay);

/* Only the downloads saved by an earlier launch are checked: a download started now is not in the answer yet. */
static void transfer_check_tasks(NSArray<NSString *> *earlier)
{
    [transfer_session getAllTasksWithCompletionHandler:^(NSArray<__kindof NSURLSessionTask *> *tasks) {
        NSMutableSet *alive = [NSMutableSet set];
        for (NSURLSessionTask *t in tasks) {
            if (t.taskDescription != nil) {
                [alive addObject:t.taskDescription];
            }
        }
        int changed = 0;
        NSMutableArray<NSString *> *again = [NSMutableArray array];
        @synchronized(transfer_lock) {
            for (NSString *tid in earlier) {
                NSMutableDictionary *r = transfer_records[tid];
                int state = [r[@"state"] intValue];
                if (r != nil && !transfer_finished(state) && state != TRANSFER_PAUSED && ![alive containsObject:tid]) {
                    if ([r[@"res"] boolValue]) {
                        [again addObject:tid];
                        continue;
                    }
                    transfer_set(r, TRANSFER_FAILED, @"the system stopped the download");
                    changed = 1;
                }
            }
            if (changed) {
                transfer_save();
            }
        }
        if (changed) {
            transfer_post(1);
        }
        for (NSString *tid in again) {
            transfer_tus_go(tid, 0);
        }
    }];
}

static NSURLSession *transfer_get_session(void)
{
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        transfer_lock = [NSObject new];
        transfer_records = [NSMutableDictionary dictionary];
        NSDictionary *saved = [NSDictionary dictionaryWithContentsOfFile:transfer_store_file()];
        for (NSString *tid in saved) {
            if ([saved[tid] isKindOfClass:NSDictionary.class]) {
                transfer_records[tid] = [saved[tid] mutableCopy];
            }
        }
        NSString *name = [NSBundle.mainBundle.bundleIdentifier stringByAppendingString:@".salam.transfer"];
        NSURLSessionConfiguration *c = [NSURLSessionConfiguration backgroundSessionConfigurationWithIdentifier:name];
        c.sessionSendsLaunchEvents = YES;
        c.discretionary = NO;
        NSOperationQueue *q = [NSOperationQueue new];
        q.maxConcurrentOperationCount = 1;
        NSArray<NSString *> *earlier = transfer_records.allKeys;
        transfer_session = [NSURLSession sessionWithConfiguration:c delegate:[SalamTransfer new] delegateQueue:q];
        transfer_check_tasks(earlier);
    });
    return transfer_session;
}

static NSMutableURLRequest *transfer_request(NSDictionary *r)
{
    NSMutableURLRequest *q = [NSMutableURLRequest requestWithURL:[NSURL URLWithString:r[@"url"]]];
    int typed = 0;
    for (NSString *line in [r[@"headers"] componentsSeparatedByString:@"\n"]) {
        NSRange at = [line rangeOfString:@":"];
        if (at.location != NSNotFound && at.location > 0) {
            NSString *name = [line substringToIndex:at.location];
            if ([name caseInsensitiveCompare:@"Content-Length"] == NSOrderedSame) {
                continue;
            }
            if ([name caseInsensitiveCompare:@"Content-Type"] == NSOrderedSame) {
                typed = 1;
            }
            NSString *value = [[line substringFromIndex:at.location + 1]
                stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceCharacterSet];
            [q setValue:value forHTTPHeaderField:name];
        }
    }
    if ([r[@"up"] boolValue]) {
        q.HTTPMethod = r[@"method"];
        if (!typed) {
            [q setValue:@"application/octet-stream" forHTTPHeaderField:@"Content-Type"];
        }
    }
    if ([r[@"wifi"] boolValue]) {
        q.allowsCellularAccess = NO;
        if (@available(iOS 13.0, *)) {
            q.allowsExpensiveNetworkAccess = NO;
            q.allowsConstrainedNetworkAccess = NO;
        }
    }
    return q;
}

static NSString *transfer_stamp(NSString *file)
{
    NSDictionary *a = [NSFileManager.defaultManager attributesOfItemAtPath:file error:nil];
    return [NSString stringWithFormat:@"%llu:%.0f", a.fileSize, a.fileModificationDate.timeIntervalSince1970 * 1000];
}

static long long transfer_port(NSURL *u)
{
    if (u.port != nil) {
        return u.port.longLongValue;
    }
    return [u.scheme.lowercaseString isEqualToString:@"https"] ? 443 : 80;
}

static BOOL transfer_same_origin(NSURL *a, NSURL *b)
{
    return a.scheme != nil && b.host != nil && [a.scheme caseInsensitiveCompare:b.scheme] == NSOrderedSame &&
           [a.host caseInsensitiveCompare:b.host] == NSOrderedSame && transfer_port(a) == transfer_port(b);
}

/* The user's headers go to the server they named, not to another one an upload address points at. */
static NSMutableURLRequest *transfer_tus_request(NSDictionary *r, NSString *method, NSURL *url)
{
    NSMutableURLRequest *q = [NSMutableURLRequest requestWithURL:url];
    q.HTTPMethod = method;
    if (transfer_same_origin([NSURL URLWithString:r[@"url"]], url)) {
        for (NSString *line in [r[@"headers"] componentsSeparatedByString:@"\n"]) {
            NSRange at = [line rangeOfString:@":"];
            if (at.location == NSNotFound || at.location == 0) {
                continue;
            }
            NSString *name = [line substringToIndex:at.location];
            NSString *low = name.lowercaseString;
            if ([low hasPrefix:@"content-"] || [low isEqualToString:@"tus-resumable"] ||
                [low isEqualToString:@"upload-offset"] || [low isEqualToString:@"upload-length"]) {
                continue;
            }
            [q setValue:[[line substringFromIndex:at.location + 1]
                            stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceCharacterSet]
                forHTTPHeaderField:name];
        }
    }
    [q setValue:@"1.0.0" forHTTPHeaderField:@"Tus-Resumable"];
    if ([r[@"wifi"] boolValue]) {
        q.allowsCellularAccess = NO;
        if (@available(iOS 13.0, *)) {
            q.allowsExpensiveNetworkAccess = NO;
            q.allowsConstrainedNetworkAccess = NO;
        }
    }
    return q;
}

/* A background upload reads a whole file, so the rest of a broken one is copied out first. */
static NSURL *transfer_slice(NSString *tid, NSString *file, unsigned long long offset)
{
    if (offset == 0) {
        return [NSURL fileURLWithPath:file];
    }
    NSString *slice = transfer_slice_file(tid);
    NSFileHandle *in = [NSFileHandle fileHandleForReadingAtPath:file];
    [NSFileManager.defaultManager createFileAtPath:slice contents:nil attributes:nil];
    NSFileHandle *out = [NSFileHandle fileHandleForWritingAtPath:slice];
    BOOL good = in != nil && out != nil;
    if (good) {
        @try {
            [in seekToFileOffset:offset];
            while (good) {
                @autoreleasepool {
                    NSData *chunk = [in readDataOfLength:1048576];
                    if (chunk.length == 0) {
                        break;
                    }
                    [out writeData:chunk];
                }
            }
        } @catch (NSException *e) {
            good = NO;
        }
    }
    [in closeFile];
    [out closeFile];
    return good ? [NSURL fileURLWithPath:slice] : nil;
}

/* Starts the next step of a resumable upload. r[@"send"] holds the offset when the server has just
 * named it; without one the step is a question, or a new upload when there is no address. */
static void transfer_tus_go(NSString *tid, double delay)
{
    NSDictionary *seen = nil;
    @synchronized(transfer_lock) {
        NSMutableDictionary *r = transfer_records[tid];
        int state = [r[@"state"] intValue];
        if (r == nil || transfer_finished(state) || state == TRANSFER_PAUSED) {
            return;
        }
        r[@"turn"] = @([r[@"turn"] intValue] + 1);
        r[@"task"] = @0;
        seen = [r copy];
    }
    NSString *file = transfer_target(seen[@"path"]);
    BOOL dir = NO;
    BOOL there = file != nil && [NSFileManager.defaultManager fileExistsAtPath:file isDirectory:&dir] && !dir;
    NSString *stamp = there ? transfer_stamp(file) : @"";
    NSString *location = [stamp isEqualToString:seen[@"stamp"]] ? seen[@"location"] : nil;
    unsigned long long size = there ? [[NSFileManager.defaultManager attributesOfItemAtPath:file error:nil] fileSize] : 0;
    NSNumber *send = location != nil ? seen[@"send"] : nil;
    NSString *stage = location == nil ? @"create" : (send != nil ? @"send" : @"ask");
    NSURL *body = nil;
    if (there && send != nil) {
        body = transfer_slice(tid, file, send.unsignedLongLongValue);
    } else if (there && location == nil) {
        NSString *empty = [transfer_store_dir() stringByAppendingPathComponent:@"empty"];
        [NSData.data writeToFile:empty atomically:YES];
        body = [NSURL fileURLWithPath:empty];
    }
    @synchronized(transfer_lock) {
        NSMutableDictionary *r = transfer_records[tid];
        int state = [r[@"state"] intValue];
        if (r == nil || ![r[@"turn"] isEqual:seen[@"turn"]] || transfer_finished(state) || state == TRANSFER_PAUSED) {
            return;
        }
        NSURLSessionTask *t = nil;
        if (there && [stage isEqualToString:@"create"]) {
            NSMutableURLRequest *q = transfer_tus_request(r, @"POST", [NSURL URLWithString:r[@"url"]]);
            [q setValue:[NSString stringWithFormat:@"%llu", size] forHTTPHeaderField:@"Upload-Length"];
            if ([q valueForHTTPHeaderField:@"Upload-Metadata"] == nil) {
                NSString *name = [[file.lastPathComponent dataUsingEncoding:NSUTF8StringEncoding] base64EncodedStringWithOptions:0];
                [q setValue:[@"filename " stringByAppendingString:name] forHTTPHeaderField:@"Upload-Metadata"];
            }
            [r removeObjectForKey:@"location"];
            t = [transfer_session uploadTaskWithRequest:q fromFile:body];
        } else if (there && [stage isEqualToString:@"ask"]) {
            t = [transfer_session downloadTaskWithRequest:transfer_tus_request(r, @"HEAD", [NSURL URLWithString:location])];
        } else if (there && body != nil) {
            NSMutableURLRequest *q = transfer_tus_request(r, @"PATCH", [NSURL URLWithString:location]);
            [q setValue:@"application/offset+octet-stream" forHTTPHeaderField:@"Content-Type"];
            [q setValue:send.stringValue forHTTPHeaderField:@"Upload-Offset"];
            t = [transfer_session uploadTaskWithRequest:q fromFile:body];
        }
        if (t == nil) {
            transfer_set(r, TRANSFER_FAILED, @"the file to upload could not be read");
        } else {
            r[@"stage"] = stage;
            r[@"stamp"] = stamp;
            r[@"total"] = @(size);
            r[@"base"] = send != nil ? send : @0;
            [r removeObjectForKey:@"send"];
            t.taskDescription = tid;
            r[@"task"] = @(t.taskIdentifier);
            if (delay > 0) {
                if (@available(iOS 11.0, *)) {
                    t.earliestBeginDate = [NSDate dateWithTimeIntervalSinceNow:delay];
                }
            }
            [t resume];
        }
        transfer_save();
    }
    transfer_post(1);
}

/* Reads the answer to a step and decides what comes next. */
static void transfer_tus_done(NSString *tid, NSURLSessionTask *task, NSError *error)
{
    double delay = 0;
    @synchronized(transfer_lock) {
        NSMutableDictionary *r = transfer_records[tid];
        int state = [r[@"state"] intValue];
        if (r == nil || transfer_closed(state) || state == TRANSFER_PAUSED ||
            [r[@"task"] unsignedIntegerValue] != task.taskIdentifier) {
            return;
        }
        r[@"task"] = @0;
        NSHTTPURLResponse *answer =
            [task.response isKindOfClass:NSHTTPURLResponse.class] ? (NSHTTPURLResponse *)task.response : nil;
        NSInteger code = error == nil ? answer.statusCode : 0;
        NSString *stage = r[@"stage"];
        long long size = [r[@"total"] longLongValue];
        NSString *told = nil;
        NSString *place = nil;
        for (NSString *name in answer.allHeaderFields) {
            if ([name caseInsensitiveCompare:@"Upload-Offset"] == NSOrderedSame) {
                told = answer.allHeaderFields[name];
            } else if ([name caseInsensitiveCompare:@"Location"] == NSOrderedSame) {
                place = answer.allHeaderFields[name];
            }
        }
        long long offset = told != nil ? told.longLongValue : -1;
        BOOL ok = code == 200 || code == 204;
        BOOL passing = code == 0 || code == 408 || code == 409 || code == 423 || code == 429 || code >= 500;
        BOOL gone = code == 404 || code == 410 || (code == 403 && [stage isEqualToString:@"ask"]);
        BOOL done = NO;
        BOOL failed = NO;
        NSString *why = error != nil ? error.localizedDescription
                                     : [NSString stringWithFormat:@"the server answered %ld", (long)code];
        if ([stage isEqualToString:@"create"] && code == 201) {
            NSURL *base = [NSURL URLWithString:r[@"url"]];
            NSURL *url = place != nil ? [NSURL URLWithString:place relativeToURL:base].absoluteURL : nil;
            NSString *scheme = url.scheme.lowercaseString;
            BOOL usable = url.host.length > 0 && ([scheme isEqualToString:@"https"] ||
                          ([scheme isEqualToString:@"http"] && [base.scheme.lowercaseString isEqualToString:@"http"]));
            if (usable) {
                r[@"location"] = url.absoluteString;
                r[@"confirmed"] = @0;
                r[@"done"] = @0;
                done = size == 0;
                if (!done) {
                    r[@"send"] = @0;
                }
            } else {
                failed = YES;
                why = @"the server gave no usable upload address";
            }
        } else if (![stage isEqualToString:@"create"] && ok && offset >= 0 && offset <= size &&
                   ([stage isEqualToString:@"ask"] || offset > [r[@"base"] longLongValue])) {
            if (offset > [r[@"confirmed"] longLongValue]) {
                r[@"tries"] = @0;
                r[@"confirmed"] = @(offset);
            }
            r[@"done"] = @(offset);
            done = offset >= size;
            if (!done) {
                r[@"send"] = @(offset);
            }
        } else if (![stage isEqualToString:@"create"] && gone) {
            r[@"restarts"] = @([r[@"restarts"] intValue] + 1);
            failed = [r[@"restarts"] intValue] > 3;
            [r removeObjectForKey:@"location"];
        } else if (passing) {
            r[@"tries"] = @([r[@"tries"] intValue] + 1);
            failed = [r[@"tries"] intValue] >= TRANSFER_TRIES;
            delay = 5 * [r[@"tries"] intValue];
        } else {
            failed = YES;
        }
        if (done) {
            transfer_set(r, TRANSFER_DONE, nil);
            r[@"done"] = @(size);
        } else if (failed) {
            transfer_set(r, TRANSFER_FAILED, why);
        }
        if (done || failed) {
            [NSFileManager.defaultManager removeItemAtPath:transfer_slice_file(tid) error:nil];
        }
        transfer_save();
        if (done || failed) {
            dispatch_async(dispatch_get_main_queue(), ^{
                transfer_post(1);
            });
            return;
        }
    }
    transfer_tus_go(tid, delay);
}

/* An upload starts again from the first byte; a download goes on from its resume data when there is some. */
static NSURLSessionTask *transfer_task(NSString *tid, NSMutableDictionary *r)
{
    NSURLSessionTask *t = nil;
    if ([r[@"up"] boolValue]) {
        NSString *file = transfer_target(r[@"path"]);
        BOOL dir = NO;
        if (file == nil || ![NSFileManager.defaultManager fileExistsAtPath:file isDirectory:&dir] || dir) {
            return nil;
        }
        t = [transfer_session uploadTaskWithRequest:transfer_request(r) fromFile:[NSURL fileURLWithPath:file]];
    } else {
        NSData *resume = [NSData dataWithContentsOfFile:transfer_resume_file(tid)];
        [NSFileManager.defaultManager removeItemAtPath:transfer_resume_file(tid) error:nil];
        if (resume != nil) {
            t = [transfer_session downloadTaskWithResumeData:resume];
        }
        if (t == nil) {
            t = [transfer_session downloadTaskWithRequest:transfer_request(r)];
        }
    }
    t.taskDescription = tid;
    return t;
}

static void transfer_find(NSString *tid, void (^fn)(NSURLSessionTask *t))
{
    [transfer_session getAllTasksWithCompletionHandler:^(NSArray<__kindof NSURLSessionTask *> *tasks) {
        for (NSURLSessionTask *t in tasks) {
            if ([t.taskDescription isEqualToString:tid]) {
                fn(t);
            }
        }
    }];
}

static NSString *transfer_clean(NSString *text)
{
    NSMutableString *s = [NSMutableString stringWithString:text != nil ? text : @""];
    for (NSUInteger i = 0; i < s.length; i++) {
        unichar c = [s characterAtIndex:i];
        if (c < 32 || c == 127) {
            [s replaceCharactersInRange:NSMakeRange(i, 1) withString:@" "];
        }
    }
    return s;
}

static NSString *transfer_line(NSString *tid, NSDictionary *r)
{
    return [NSString stringWithFormat:@"%@\x1f%@\x1f%@\x1f%d\x1f%lld\x1f%lld\x1f%@\x1f%d", tid, transfer_clean(r[@"url"]),
                                      transfer_clean(r[@"path"]), [r[@"state"] intValue], [r[@"done"] longLongValue],
                                      [r[@"total"] longLongValue], transfer_clean(r[@"error"]), [r[@"up"] boolValue] ? 1 : 0];
}

static const char *transfer_keep(NSString *s, char **copy)
{
    free(*copy);
    *copy = strdup(s != nil ? s.UTF8String : "");
    return *copy != NULL ? *copy : "";
}

static NSString *transfer_string(const char *s)
{
    NSString *r = s != NULL ? [NSString stringWithUTF8String:s] : nil;
    return r != nil ? r : @"";
}

@implementation SalamTransfer

- (void)URLSession:(NSURLSession *)session
                 downloadTask:(NSURLSessionDownloadTask *)task
                 didWriteData:(int64_t)bytes
            totalBytesWritten:(int64_t)written
    totalBytesExpectedToWrite:(int64_t)expected
{
    int first = 0;
    @synchronized(transfer_lock) {
        NSMutableDictionary *r = task.taskDescription != nil ? transfer_records[task.taskDescription] : nil;
        int state = [r[@"state"] intValue];
        if (r == nil || [r[@"up"] boolValue] || transfer_closed(state) || state == TRANSFER_PAUSED) {
            return;
        }
        first = state != TRANSFER_RUNNING;
        r[@"state"] = @(TRANSFER_RUNNING);
        r[@"done"] = @(written);
        r[@"total"] = @(expected > 0 ? expected : -1);
        if (first) {
            transfer_save();
        }
    }
    transfer_post(first);
}

- (void)URLSession:(NSURLSession *)session
                        task:(NSURLSessionTask *)task
             didSendBodyData:(int64_t)bytes
              totalBytesSent:(int64_t)sent
    totalBytesExpectedToSend:(int64_t)expected
{
    int first = 0;
    @synchronized(transfer_lock) {
        NSMutableDictionary *r = task.taskDescription != nil ? transfer_records[task.taskDescription] : nil;
        int state = [r[@"state"] intValue];
        if (r == nil || transfer_closed(state)) {
            return;
        }
        long long base = 0;
        if ([r[@"res"] boolValue]) {
            if (![r[@"stage"] isEqualToString:@"send"] || state == TRANSFER_PAUSED ||
                [r[@"task"] unsignedIntegerValue] != task.taskIdentifier) {
                return;
            }
            base = [r[@"base"] longLongValue];
        }
        first = state != TRANSFER_RUNNING;
        r[@"state"] = @(TRANSFER_RUNNING);
        r[@"done"] = @(base + sent);
        if (expected > 0 && ![r[@"res"] boolValue]) {
            r[@"total"] = @(expected);
        }
        if (first) {
            transfer_save();
        }
    }
    transfer_post(first);
}

- (void)URLSession:(NSURLSession *)session taskIsWaitingForConnectivity:(NSURLSessionTask *)task API_AVAILABLE(ios(11.0))
{
    @synchronized(transfer_lock) {
        NSMutableDictionary *r = task.taskDescription != nil ? transfer_records[task.taskDescription] : nil;
        int state = [r[@"state"] intValue];
        if (r == nil || transfer_closed(state) || state == TRANSFER_PAUSED) {
            return;
        }
        r[@"state"] = @(TRANSFER_WAITING);
        transfer_save();
    }
    transfer_post(1);
}

/* The file at location is gone when this returns, so it is moved here, before anything else. */
- (void)URLSession:(NSURLSession *)session
                 downloadTask:(NSURLSessionDownloadTask *)task
    didFinishDownloadingToURL:(NSURL *)location
{
    NSString *tid = task.taskDescription;
    NSFileManager *fm = NSFileManager.defaultManager;
    @synchronized(transfer_lock) {
        NSMutableDictionary *r = tid != nil ? transfer_records[tid] : nil;
        if (r == nil || [r[@"up"] boolValue] || transfer_closed([r[@"state"] intValue])) {
            return;
        }
        NSInteger code = [task.response isKindOfClass:NSHTTPURLResponse.class] ? ((NSHTTPURLResponse *)task.response).statusCode
                                                                                : 200;
        NSString *file = transfer_target(r[@"path"]);
        if (code >= 400) {
            transfer_set(r, TRANSFER_FAILED, [NSString stringWithFormat:@"the server answered %ld", (long)code]);
        } else if (file == nil) {
            transfer_set(r, TRANSFER_FAILED, @"the path is not inside the app's folder");
        } else {
            NSString *part = transfer_staging(file, tid);
            [fm createDirectoryAtPath:file.stringByDeletingLastPathComponent withIntermediateDirectories:YES attributes:nil
                                error:nil];
            [fm removeItemAtPath:part error:nil];
            if ([fm moveItemAtPath:location.path toPath:part error:nil] &&
                rename(part.fileSystemRepresentation, file.fileSystemRepresentation) == 0) {
                long long size = [[fm attributesOfItemAtPath:file error:nil] fileSize];
                transfer_set(r, TRANSFER_DONE, nil);
                r[@"done"] = @(size);
                r[@"total"] = @(size);
            } else {
                [fm removeItemAtPath:part error:nil];
                transfer_set(r, TRANSFER_FAILED, @"the file could not be moved into place");
            }
        }
        transfer_save();
    }
    transfer_post(1);
}

- (void)URLSession:(NSURLSession *)session task:(NSURLSessionTask *)task didCompleteWithError:(NSError *)error
{
    NSString *tid = task.taskDescription;
    if (tid == nil) {
        return;
    }
    BOOL resumable = NO;
    @synchronized(transfer_lock) {
        resumable = [transfer_records[tid][@"res"] boolValue];
    }
    if (resumable) {
        transfer_tus_done(tid, task, error);
        return;
    }
    @synchronized(transfer_lock) {
        NSMutableDictionary *r = transfer_records[tid];
        int state = [r[@"state"] intValue];
        if (r == nil || transfer_closed(state) || state == TRANSFER_PAUSED) {
            return;
        }
        if (error == nil) {
            if (![r[@"up"] boolValue]) {
                return;
            }
            NSInteger code = [task.response isKindOfClass:NSHTTPURLResponse.class]
                                 ? ((NSHTTPURLResponse *)task.response).statusCode
                                 : 0;
            if (code >= 200 && code < 300) {
                transfer_set(r, TRANSFER_DONE, nil);
                r[@"done"] = r[@"total"];
            } else {
                transfer_set(r, TRANSFER_FAILED, [NSString stringWithFormat:@"the server answered %ld", (long)code]);
            }
            transfer_save();
            dispatch_async(dispatch_get_main_queue(), ^{
                transfer_post(1);
            });
            return;
        }
        NSData *resume = error.userInfo[@"NSURLSessionDownloadTaskResumeData"];
        if ([resume isKindOfClass:NSData.class]) {
            [resume writeToFile:transfer_resume_file(tid) atomically:YES];
        }
        transfer_set(r, TRANSFER_FAILED, error.localizedDescription);
        transfer_save();
    }
    transfer_post(1);
}

- (void)URLSessionDidFinishEventsForBackgroundURLSession:(NSURLSession *)session
{
    dispatch_async(dispatch_get_main_queue(), ^{
        void (^done)(void) = transfer_wake_done;
        transfer_wake_done = nil;
        if (done != nil) {
            done();
        }
    });
}

@end

int salam_host_transfer_supported(void)
{
    return 1;
}

int salam_host_transfer_can_pause(void)
{
    return 1;
}

void salam_host_transfer_events(NSString *identifier, void (^done)(void))
{
    NSString *name = [NSBundle.mainBundle.bundleIdentifier stringByAppendingString:@".salam.transfer"];
    if (![identifier isEqualToString:name]) {
        done();
        return;
    }
    transfer_wake_done = done;
    transfer_get_session();
}

/* The texts below are static buffers, valid until the next call of the same function. */
const char *salam_host_transfer_download(const char *url, const char *path, const char *headers, const char *title,
                                         int wifi, int charging)
{
    static char *copy;
    (void)title;
    (void)charging;
    transfer_get_session();
    NSString *u = transfer_string(url);
    NSString *p = transfer_string(path);
    NSURL *link = [NSURL URLWithString:u];
    NSString *scheme = link.scheme.lowercaseString;
    if (link == nil || link.host.length == 0 || !([scheme isEqualToString:@"http"] || [scheme isEqualToString:@"https"]) ||
        transfer_target(p) == nil) {
        return transfer_keep(@"", &copy);
    }
    NSString *tid = NSUUID.UUID.UUIDString;
    NSMutableDictionary *r = [@{
        @"url" : u,
        @"path" : p,
        @"headers" : transfer_string(headers),
        @"wifi" : @(wifi != 0),
        @"up" : @NO,
        @"state" : @(TRANSFER_QUEUED),
        @"done" : @0,
        @"total" : @(-1),
        @"error" : @""
    } mutableCopy];
    @synchronized(transfer_lock) {
        if (transfer_records.count >= TRANSFER_MAX) {
            return transfer_keep(@"", &copy);
        }
        for (NSString *other in transfer_records) {
            NSDictionary *o = transfer_records[other];
            if ([o[@"path"] isEqualToString:p] && !transfer_finished([o[@"state"] intValue])) {
                return transfer_keep(@"", &copy);
            }
        }
        NSURLSessionTask *t = transfer_task(tid, r);
        if (t == nil) {
            return transfer_keep(@"", &copy);
        }
        transfer_records[tid] = r;
        transfer_save();
        [t resume];
    }
    transfer_post(1);
    return transfer_keep(tid, &copy);
}

/* Sends the file at path, inside the app's own folder, as the body of a PUT or POST. */
const char *salam_host_transfer_upload(const char *path, const char *url, const char *headers, const char *title,
                                       const char *method, int wifi, int charging, int resumable)
{
    static char *copy;
    (void)title;
    (void)charging;
    transfer_get_session();
    NSString *u = transfer_string(url);
    NSString *p = transfer_string(path);
    NSString *m = transfer_string(method);
    NSURL *link = [NSURL URLWithString:u];
    NSString *scheme = link.scheme.lowercaseString;
    NSString *file = transfer_target(p);
    if (link == nil || link.host.length == 0 || !([scheme isEqualToString:@"http"] || [scheme isEqualToString:@"https"]) ||
        file == nil || ![NSFileManager.defaultManager fileExistsAtPath:file] ||
        !([m isEqualToString:@"PUT"] || [m isEqualToString:@"POST"])) {
        return transfer_keep(@"", &copy);
    }
    long long size = [[NSFileManager.defaultManager attributesOfItemAtPath:file error:nil] fileSize];
    NSString *tid = NSUUID.UUID.UUIDString;
    NSMutableDictionary *r = [@{
        @"url" : u,
        @"path" : p,
        @"headers" : transfer_string(headers),
        @"method" : m,
        @"wifi" : @(wifi != 0),
        @"up" : @YES,
        @"res" : @(resumable != 0),
        @"state" : @(TRANSFER_QUEUED),
        @"done" : @0,
        @"total" : @(size),
        @"error" : @""
    } mutableCopy];
    @synchronized(transfer_lock) {
        if (transfer_records.count >= TRANSFER_MAX) {
            return transfer_keep(@"", &copy);
        }
        for (NSString *other in transfer_records) {
            NSDictionary *o = transfer_records[other];
            if ([o[@"path"] isEqualToString:p] && !transfer_finished([o[@"state"] intValue])) {
                return transfer_keep(@"", &copy);
            }
        }
        NSURLSessionTask *t = resumable != 0 ? nil : transfer_task(tid, r);
        if (t == nil && resumable == 0) {
            return transfer_keep(@"", &copy);
        }
        transfer_records[tid] = r;
        transfer_save();
        [t resume];
    }
    if (resumable != 0) {
        transfer_tus_go(tid, 0);
    }
    transfer_post(1);
    return transfer_keep(tid, &copy);
}

/* A download can pause, and so can a resumable upload. */
int salam_host_transfer_pause(const char *id)
{
    transfer_get_session();
    NSString *tid = transfer_string(id);
    @synchronized(transfer_lock) {
        NSMutableDictionary *r = transfer_records[tid];
        int state = [r[@"state"] intValue];
        if (r == nil || ([r[@"up"] boolValue] && ![r[@"res"] boolValue]) || transfer_finished(state) ||
            state == TRANSFER_PAUSED) {
            return 0;
        }
        r[@"task"] = @0;
        [r removeObjectForKey:@"send"];
        transfer_set(r, TRANSFER_PAUSED, nil);
        transfer_save();
    }
    transfer_find(tid, ^(NSURLSessionTask *t) {
        if ([t isKindOfClass:NSURLSessionDownloadTask.class]) {
            [(NSURLSessionDownloadTask *)t cancelByProducingResumeData:^(NSData *data) {
                @synchronized(transfer_lock) {
                    NSMutableDictionary *r = transfer_records[tid];
                    if (data != nil && [r[@"state"] intValue] == TRANSFER_PAUSED) {
                        [data writeToFile:transfer_resume_file(tid) atomically:YES];
                    }
                }
            }];
        } else {
            [t cancel];
        }
    });
    transfer_post(1);
    return 1;
}

/* Goes on with a paused or failed download, from where it stopped when the server allows it. */
int salam_host_transfer_resume(const char *id)
{
    transfer_get_session();
    NSString *tid = transfer_string(id);
    int resumable = 0;
    @synchronized(transfer_lock) {
        NSMutableDictionary *r = transfer_records[tid];
        int state = [r[@"state"] intValue];
        if (r == nil || (state != TRANSFER_PAUSED && state != TRANSFER_FAILED)) {
            return 0;
        }
        if ([r[@"res"] boolValue]) {
            r[@"tries"] = @0;
            r[@"restarts"] = @0;
            resumable = 1;
        }
        NSURLSessionTask *t = resumable ? nil : transfer_task(tid, r);
        if (t == nil && !resumable) {
            return 0;
        }
        transfer_set(r, TRANSFER_QUEUED, nil);
        transfer_save();
        [t resume];
    }
    if (resumable) {
        transfer_tus_go(tid, 0);
    }
    transfer_post(1);
    return 1;
}

static void transfer_drop(NSString *tid, NSDictionary *r)
{
    transfer_find(tid, ^(NSURLSessionTask *t) {
        [t cancel];
    });
    [NSFileManager.defaultManager removeItemAtPath:transfer_resume_file(tid) error:nil];
    [NSFileManager.defaultManager removeItemAtPath:transfer_slice_file(tid) error:nil];
    NSString *file = transfer_target(r[@"path"]);
    if (file != nil) {
        [NSFileManager.defaultManager removeItemAtPath:transfer_staging(file, tid) error:nil];
    }
}

/* Stops the download and removes what was written so far. */
int salam_host_transfer_cancel(const char *id)
{
    transfer_get_session();
    NSString *tid = transfer_string(id);
    @synchronized(transfer_lock) {
        NSMutableDictionary *r = transfer_records[tid];
        if (r == nil || transfer_finished([r[@"state"] intValue])) {
            return 0;
        }
        transfer_set(r, TRANSFER_CANCELLED, nil);
        transfer_drop(tid, r);
        transfer_save();
    }
    transfer_post(1);
    return 1;
}

/* Drops the record. An unfinished download is stopped and its partial data removed; a finished file stays. */
int salam_host_transfer_forget(const char *id)
{
    transfer_get_session();
    NSString *tid = transfer_string(id);
    @synchronized(transfer_lock) {
        NSMutableDictionary *r = transfer_records[tid];
        if (r == nil) {
            return 0;
        }
        transfer_drop(tid, r);
        [transfer_records removeObjectForKey:tid];
        transfer_save();
    }
    transfer_post(1);
    return 1;
}

const char *salam_host_transfer_get(const char *id)
{
    static char *copy;
    transfer_get_session();
    NSString *tid = transfer_string(id);
    @synchronized(transfer_lock) {
        NSDictionary *r = transfer_records[tid];
        return transfer_keep(r != nil ? transfer_line(tid, r) : @"", &copy);
    }
}

const char *salam_host_transfer_list(void)
{
    static char *copy;
    transfer_get_session();
    NSMutableArray *lines = [NSMutableArray array];
    @synchronized(transfer_lock) {
        for (NSString *tid in transfer_records) {
            [lines addObject:transfer_line(tid, transfer_records[tid])];
        }
    }
    return transfer_keep([lines componentsJoinedByString:@"\x1e"], &copy);
}

#else

int salam_host_transfer_supported(void)
{
    return 0;
}

int salam_host_transfer_can_pause(void)
{
    return 0;
}

void salam_host_transfer_events(NSString *identifier, void (^done)(void))
{
    (void)identifier;
    done();
}

const char *salam_host_transfer_download(const char *url, const char *path, const char *headers, const char *title,
                                         int wifi, int charging)
{
    (void)url;
    (void)path;
    (void)headers;
    (void)title;
    (void)wifi;
    (void)charging;
    return "";
}

const char *salam_host_transfer_upload(const char *path, const char *url, const char *headers, const char *title,
                                       const char *method, int wifi, int charging, int resumable)
{
    (void)resumable;
    (void)path;
    (void)url;
    (void)headers;
    (void)title;
    (void)method;
    (void)wifi;
    (void)charging;
    return "";
}

int salam_host_transfer_pause(const char *id)
{
    (void)id;
    return 0;
}

int salam_host_transfer_resume(const char *id)
{
    (void)id;
    return 0;
}

int salam_host_transfer_cancel(const char *id)
{
    (void)id;
    return 0;
}

int salam_host_transfer_forget(const char *id)
{
    (void)id;
    return 0;
}

const char *salam_host_transfer_get(const char *id)
{
    (void)id;
    return "";
}

const char *salam_host_transfer_list(void)
{
    return "";
}

#endif
