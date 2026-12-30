/* files: document and media pickers, saving to a document or Photos. See docs/design/DEVICE_APIS.md. */

#include "salam_host_ios.h"

#if SALAM_HOST_FILES
#import <Photos/Photos.h>
#import <UniformTypeIdentifiers/UniformTypeIdentifiers.h>

#define FILES_EVENT 170

enum { FILES_IDLE, FILES_WAITING, FILES_READY, FILES_CANCELLED, FILES_DENIED, FILES_FAILED };

static pthread_mutex_t files_mu = PTHREAD_MUTEX_INITIALIZER;
static int files_pick_gen;
static int files_pick_state;
static NSString *files_records;
static int files_save_gen;
static int files_save_state;
static NSString *files_export_dir;

static NSString *files_picked_dir(void)
{
    NSString *cache = NSSearchPathForDirectoriesInDomains(NSCachesDirectory, NSUserDomainMask, YES).firstObject;
    return [cache stringByAppendingPathComponent:@"picked"];
}

static BOOL files_finish_pick(int gen, int state, NSString *records)
{
    pthread_mutex_lock(&files_mu);
    BOOL live = files_pick_gen == gen && files_pick_state == FILES_WAITING;
    if (live) {
        files_pick_state = state;
        files_records = records;
    }
    pthread_mutex_unlock(&files_mu);
    if (live) {
        salam_host_post(SALAM_EV_DEVICE, FILES_EVENT, 0, 0, 0, 0, NULL);
    }
    return live;
}

static void files_finish_save(int gen, int state)
{
    pthread_mutex_lock(&files_mu);
    BOOL live = files_save_gen == gen && files_save_state == FILES_WAITING;
    NSString *dir = live ? files_export_dir : nil;
    if (live) {
        files_save_state = state;
        files_export_dir = nil;
    }
    pthread_mutex_unlock(&files_mu);
    if (dir != nil) {
        [NSFileManager.defaultManager removeItemAtPath:dir error:nil];
    }
    if (live) {
        salam_host_post(SALAM_EV_DEVICE, FILES_EVENT, 0, 0, 0, 0, NULL);
    }
}

static BOOL files_live(int gen, BOOL save)
{
    pthread_mutex_lock(&files_mu);
    BOOL live = save ? files_save_gen == gen && files_save_state == FILES_WAITING : files_pick_gen == gen && files_pick_state == FILES_WAITING;
    pthread_mutex_unlock(&files_mu);
    return live;
}

static int files_begin_save(void)
{
    pthread_mutex_lock(&files_mu);
    int gen = 0;
    if (files_save_state != FILES_WAITING) {
        files_save_state = FILES_WAITING;
        gen = ++files_save_gen;
    }
    pthread_mutex_unlock(&files_mu);
    return gen;
}

static NSString *files_plain(NSString *text)
{
    NSMutableString *out = [NSMutableString string];
    NSUInteger n = text.length;
    for (NSUInteger i = n > 1000 ? n - 1000 : 0; i < n; i++) {
        unichar c = [text characterAtIndex:i];
        if (c >= ' ' && c != 0x7f) {
            [out appendFormat:@"%C", c];
        }
    }
    return out;
}

static NSString *files_extension(NSString *name)
{
    NSString *ext = name.pathExtension.lowercaseString;
    if (ext.length < 1 || ext.length > 8) {
        return @"";
    }
    for (NSUInteger i = 0; i < ext.length; i++) {
        unichar c = [ext characterAtIndex:i];
        if (!((c >= 'a' && c <= 'z') || (c >= '0' && c <= '9'))) {
            return @"";
        }
    }
    return [@"." stringByAppendingString:ext];
}

/* UTType is looked up at run time: UIKit loads it, and iOS 12 and 13 do not have the framework. */
static UTType *files_type(NSString *identifier) API_AVAILABLE(ios(14.0))
{
    return [NSClassFromString(@"UTType") typeWithIdentifier:identifier];
}

static NSString *files_mime(NSString *name)
{
    if (@available(iOS 14.0, *)) {
        UTType *t = [NSClassFromString(@"UTType") typeWithFilenameExtension:name.pathExtension];
        NSString *mime = t.preferredMIMEType;
        return mime != nil ? mime : @"";
    }
    return @"";
}

/* Copies (or moves) one picked file to a name this host chose; nil when that fails. */
static NSString *files_take(NSURL *url, NSString *shown, NSString *dir, NSUInteger index, BOOL move)
{
    NSFileManager *fm = NSFileManager.defaultManager;
    NSString *name = files_plain(shown.length > 0 ? shown : url.lastPathComponent);
    NSString *path = [dir stringByAppendingPathComponent:[NSString stringWithFormat:@"%lu%@", (unsigned long)index, files_extension(url.lastPathComponent)]];
    NSURL *to = [NSURL fileURLWithPath:path];
    BOOL folder = NO;
    if (![fm fileExistsAtPath:url.path isDirectory:&folder] || folder) {
        return nil;
    }
    if (!(move && [fm moveItemAtURL:url toURL:to error:nil]) && ![fm copyItemAtURL:url toURL:to error:nil]) {
        return nil;
    }
    unsigned long long size = [[fm attributesOfItemAtPath:path error:nil] fileSize];
    return [@[ path, name, files_mime(url.lastPathComponent), [NSString stringWithFormat:@"%llu", size] ] componentsJoinedByString:@"\x1f"];
}

static NSString *files_new_dir(int gen)
{
    NSString *dir = [files_picked_dir()
        stringByAppendingPathComponent:[NSString stringWithFormat:@"%lld_%d", (long long)(NSDate.date.timeIntervalSince1970 * 1000), gen]];
    return [NSFileManager.defaultManager createDirectoryAtPath:dir withIntermediateDirectories:YES attributes:nil error:nil] ? dir : nil;
}

/* All files or none. */
static void files_deliver(int gen, NSString *dir, NSArray *records)
{
    BOOL ok = dir != nil && records.count > 0;
    for (id r in records) {
        ok = ok && [r isKindOfClass:NSString.class];
    }
    BOOL kept = files_finish_pick(gen, ok ? FILES_READY : FILES_FAILED, ok ? [records componentsJoinedByString:@"\x1e"] : @"");
    if (dir != nil && (!ok || !kept)) {
        [NSFileManager.defaultManager removeItemAtPath:dir error:nil];
    }
}

@interface SalamFilesDelegate : NSObject <UIDocumentPickerDelegate, PHPickerViewControllerDelegate, UIImagePickerControllerDelegate, UINavigationControllerDelegate, UIPopoverPresentationControllerDelegate>
@property(nonatomic) int gen;
@property(nonatomic) BOOL saving;
@property(nonatomic) BOOL folder;
@property(nonatomic, weak) UIViewController *shown;
@end

static SalamFilesDelegate *files_pick_delegate;
static SalamFilesDelegate *files_save_delegate;

@implementation SalamFilesDelegate

- (void)cancelled
{
    if (self.saving) {
        files_finish_save(self.gen, FILES_CANCELLED);
    } else {
        files_finish_pick(self.gen, FILES_CANCELLED, @"");
    }
}

- (void)documentPicker:(UIDocumentPickerViewController *)picker didPickDocumentsAtURLs:(NSArray<NSURL *> *)urls
{
    int gen = self.gen;
    if (self.saving) {
        files_finish_save(gen, urls.count > 0 ? FILES_READY : FILES_CANCELLED);
        return;
    }
    if (urls.count == 0) {
        [self cancelled];
        return;
    }
    if (self.folder) {
        /* Access to the granted folder is held until the app ends, so its files are ordinary paths. */
        NSURL *url = urls.firstObject;
        [url startAccessingSecurityScopedResource];
        NSString *name = files_plain(url.lastPathComponent);
        files_finish_pick(gen, FILES_READY, [@[ url.path, name, @"inode/directory", @"0" ] componentsJoinedByString:@"\x1f"]);
        return;
    }
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
        NSString *dir = files_new_dir(gen);
        NSMutableArray *records = [NSMutableArray array];
        for (NSURL *u in urls) {
            NSString *r = dir != nil ? files_take(u, nil, dir, records.count, YES) : nil;
            [records addObject:r != nil ? r : (id)NSNull.null];
        }
        files_deliver(gen, dir, records);
    });
}

- (void)documentPickerWasCancelled:(UIDocumentPickerViewController *)picker
{
    [self cancelled];
}

- (void)presentationControllerDidDismiss:(UIPresentationController *)controller
{
    [self cancelled];
}

/* iOS 12; later versions call presentationControllerDidDismiss. */
- (void)popoverPresentationControllerDidDismissPopover:(UIPopoverPresentationController *)controller
{
    [self cancelled];
}

- (void)picker:(PHPickerViewController *)picker didFinishPicking:(NSArray<PHPickerResult *> *)results API_AVAILABLE(ios(14.0))
{
    int gen = self.gen;
    [picker dismissViewControllerAnimated:YES completion:nil];
    if (results.count == 0) {
        [self cancelled];
        return;
    }
    NSString *dir = files_new_dir(gen);
    NSMutableArray *records = [NSMutableArray array];
    dispatch_group_t group = dispatch_group_create();
    for (NSUInteger i = 0; i < results.count; i++) {
        [records addObject:NSNull.null];
    }
    for (NSUInteger at = 0; at < results.count; at++) {
        PHPickerResult *r = results[at];
        NSString *type = nil;
        for (NSString *name in r.itemProvider.registeredTypeIdentifiers) {
            UTType *t = files_type(name);
            if ([t conformsToType:files_type(@"public.image")] || [t conformsToType:files_type(@"public.movie")]) {
                type = name;
                break;
            }
        }
        if (type == nil || dir == nil) {
            continue;
        }
        NSString *shown = r.itemProvider.suggestedName;
        dispatch_group_enter(group);
        [r.itemProvider loadFileRepresentationForTypeIdentifier:type
                                              completionHandler:^(NSURL *url, NSError *err) {
                                                  if (url != nil) {
                                                      NSString *ext = url.pathExtension;
                                                      NSString *name = shown.length > 0 && ext.length > 0 ? [shown stringByAppendingPathExtension:ext] : nil;
                                                      NSString *record = files_take(url, name, dir, at, NO);
                                                      if (record != nil) {
                                                          @synchronized(records) {
                                                              records[at] = record;
                                                          }
                                                      }
                                                  }
                                                  dispatch_group_leave(group);
                                              }];
    }
    dispatch_group_notify(group, dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
        files_deliver(gen, dir, records);
    });
}

- (void)imagePickerController:(UIImagePickerController *)picker didFinishPickingMediaWithInfo:(NSDictionary<UIImagePickerControllerInfoKey, id> *)info
{
    int gen = self.gen;
    NSURL *url = info[UIImagePickerControllerMediaURL] != nil ? info[UIImagePickerControllerMediaURL] : info[UIImagePickerControllerImageURL];
    [picker dismissViewControllerAnimated:YES completion:nil];
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
        NSString *dir = files_new_dir(gen);
        NSString *r = dir != nil && url != nil ? files_take(url, nil, dir, 0, NO) : nil;
        files_deliver(gen, dir, r != nil ? @[ r ] : @[]);
    });
}

- (void)imagePickerControllerDidCancel:(UIImagePickerController *)picker
{
    [picker dismissViewControllerAnimated:YES completion:nil];
    [self cancelled];
}

@end

static BOOL files_present(UIViewController *c, SalamFilesDelegate *d)
{
    UIViewController *top = top_controller();
    if (top == nil) {
        return NO;
    }
    d.shown = c;
    if (UIDevice.currentDevice.userInterfaceIdiom == UIUserInterfaceIdiomPad && [c isKindOfClass:UIImagePickerController.class]) {
        c.modalPresentationStyle = UIModalPresentationPopover;
        c.popoverPresentationController.sourceView = top.view;
        c.popoverPresentationController.sourceRect = CGRectMake(CGRectGetMidX(top.view.bounds), CGRectGetMidY(top.view.bounds), 1, 1);
        c.popoverPresentationController.permittedArrowDirections = 0;
    }
    [top presentViewController:c animated:YES completion:nil];
    c.presentationController.delegate = d;
    return YES;
}

static UIViewController *files_media_picker(NSArray<NSString *> *types, int multiple, SalamFilesDelegate *d)
{
    BOOL image = NO, video = NO;
    for (NSString *t in types) {
        image = image || [t hasPrefix:@"image/"];
        video = video || [t hasPrefix:@"video/"];
    }
    if (@available(iOS 14.0, *)) {
        PHPickerConfiguration *cfg = [PHPickerConfiguration new];
        if (image != video) {
            cfg.filter = image ? PHPickerFilter.imagesFilter : PHPickerFilter.videosFilter;
        } else {
            cfg.filter = [PHPickerFilter anyFilterMatchingSubfilters:@[ PHPickerFilter.imagesFilter, PHPickerFilter.videosFilter ]];
        }
        cfg.selectionLimit = multiple ? 0 : 1;
        PHPickerViewController *p = [[PHPickerViewController alloc] initWithConfiguration:cfg];
        p.delegate = d;
        return p;
    }
    UIImagePickerController *p = [UIImagePickerController new];
    p.sourceType = UIImagePickerControllerSourceTypePhotoLibrary;
    p.mediaTypes = image == video ? @[ @"public.image", @"public.movie" ] : @[ image ? @"public.image" : @"public.movie" ];
    p.delegate = d;
    return p;
}

static NSString *files_identifier(NSString *mime)
{
    NSDictionary *wide = @{
        @"image/*" : @"public.image",
        @"video/*" : @"public.movie",
        @"audio/*" : @"public.audio",
        @"text/*" : @"public.text",
        @"application/pdf" : @"com.adobe.pdf",
    };
    return wide[mime];
}

static UIViewController *files_document_picker(NSArray<NSString *> *types, int multiple, SalamFilesDelegate *d)
{
    UIDocumentPickerViewController *p = nil;
    if (@available(iOS 14.0, *)) {
        NSMutableArray<UTType *> *list = [NSMutableArray array];
        for (NSString *mime in types) {
            NSString *known = files_identifier(mime);
            UTType *t = known != nil ? files_type(known) : [NSClassFromString(@"UTType") typeWithMIMEType:mime];
            [list addObject:t != nil ? t : files_type(@"public.item")];
        }
        p = [[UIDocumentPickerViewController alloc] initForOpeningContentTypes:list asCopy:YES];
    } else {
        NSMutableArray<NSString *> *list = [NSMutableArray array];
        for (NSString *mime in types) {
            NSString *known = files_identifier(mime);
            [list addObject:known != nil ? known : @"public.item"];
        }
#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Wdeprecated-declarations"
        p = [[UIDocumentPickerViewController alloc] initWithDocumentTypes:list inMode:UIDocumentPickerModeImport];
#pragma clang diagnostic pop
    }
    p.allowsMultipleSelection = multiple != 0;
    p.delegate = d;
    return p;
}

int salam_host_files_folder(void)
{
    pthread_mutex_lock(&files_mu);
    int gen = 0;
    if (files_pick_state != FILES_WAITING) {
        files_pick_state = FILES_WAITING;
        files_records = @"";
        gen = ++files_pick_gen;
    }
    pthread_mutex_unlock(&files_mu);
    if (gen == 0) {
        return 0;
    }
    dispatch_async(dispatch_get_main_queue(), ^{
        if (!files_live(gen, NO)) {
            return;
        }
        UIDocumentPickerViewController *p = nil;
        if (@available(iOS 14.0, *)) {
            p = [[UIDocumentPickerViewController alloc] initForOpeningContentTypes:@[ files_type(@"public.folder") ]];
        } else {
#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Wdeprecated-declarations"
            if (@available(iOS 13.0, *)) {
                p = [[UIDocumentPickerViewController alloc] initWithDocumentTypes:@[ @"public.folder" ]
                                                                           inMode:UIDocumentPickerModeOpen];
            }
#pragma clang diagnostic pop
        }
        SalamFilesDelegate *d = [SalamFilesDelegate new];
        d.gen = gen;
        d.folder = YES;
        files_pick_delegate = d;
        p.delegate = d;
        if (p == nil || !files_present(p, d)) {
            files_finish_pick(gen, FILES_FAILED, @"");
        }
    });
    return 1;
}

int salam_host_files_open(const char *types, int multiple, int media)
{
    static int swept;
    NSArray<NSString *> *list = [[NSString stringWithUTF8String:types] componentsSeparatedByString:@","];
    pthread_mutex_lock(&files_mu);
    BOOL busy = files_pick_state == FILES_WAITING;
    int gen = 0;
    if (!busy) {
        files_pick_state = FILES_WAITING;
        files_records = @"";
        gen = ++files_pick_gen;
        if (!swept) {
            swept = 1;
            [NSFileManager.defaultManager removeItemAtPath:files_picked_dir() error:nil];
        }
    }
    pthread_mutex_unlock(&files_mu);
    if (busy) {
        return 0;
    }
    dispatch_async(dispatch_get_main_queue(), ^{
        if (!files_live(gen, NO)) {
            return;
        }
        SalamFilesDelegate *d = [SalamFilesDelegate new];
        d.gen = gen;
        files_pick_delegate = d;
        if (!files_present(media ? files_media_picker(list, multiple, d) : files_document_picker(list, multiple, d), d)) {
            files_finish_pick(gen, FILES_FAILED, @"");
        }
    });
    return 1;
}

int salam_host_files_pick_state(void)
{
    pthread_mutex_lock(&files_mu);
    int s = files_pick_state;
    pthread_mutex_unlock(&files_mu);
    return s;
}

int salam_host_files_save_state(void)
{
    pthread_mutex_lock(&files_mu);
    int s = files_save_state;
    pthread_mutex_unlock(&files_mu);
    return s;
}

/* Static buffer, valid until the next call. */
const char *salam_host_files_picked(void)
{
    static char *copy;
    pthread_mutex_lock(&files_mu);
    NSString *s = files_records;
    pthread_mutex_unlock(&files_mu);
    free(copy);
    copy = s.length > 0 ? strdup(s.UTF8String) : NULL;
    return copy != NULL ? copy : "";
}

/* The exported file is offered under its own name, so it gets a link (or a copy) with the wanted one. */
int salam_host_files_save(const char *path, const char *name, const char *mime)
{
    (void)mime;
    NSFileManager *fm = NSFileManager.defaultManager;
    NSString *from = [NSString stringWithUTF8String:path];
    NSString *wanted = [NSString stringWithUTF8String:name].lastPathComponent;
    if (from == nil || wanted.length == 0 || ![fm isReadableFileAtPath:from]) {
        return 0;
    }
    int gen = files_begin_save();
    if (gen == 0) {
        return 0;
    }
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
        NSString *dir = [NSTemporaryDirectory() stringByAppendingPathComponent:NSUUID.UUID.UUIDString];
        NSString *to = [dir stringByAppendingPathComponent:wanted];
        [fm createDirectoryAtPath:dir withIntermediateDirectories:YES attributes:nil error:nil];
        BOOL ok = [fm linkItemAtPath:from toPath:to error:nil] || [fm copyItemAtPath:from toPath:to error:nil];
        pthread_mutex_lock(&files_mu);
        BOOL live = files_save_gen == gen && files_save_state == FILES_WAITING;
        if (live) {
            files_export_dir = dir;
        }
        pthread_mutex_unlock(&files_mu);
        if (!live) {
            [fm removeItemAtPath:dir error:nil];
            return;
        }
        if (!ok) {
            files_finish_save(gen, FILES_FAILED);
            return;
        }
        dispatch_async(dispatch_get_main_queue(), ^{
            if (!files_live(gen, YES)) {
                return;
            }
            SalamFilesDelegate *d = [SalamFilesDelegate new];
            d.gen = gen;
            d.saving = YES;
            files_save_delegate = d;
            NSURL *url = [NSURL fileURLWithPath:to];
            UIDocumentPickerViewController *p = nil;
            if (@available(iOS 14.0, *)) {
                p = [[UIDocumentPickerViewController alloc] initForExportingURLs:@[ url ] asCopy:YES];
            } else {
#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Wdeprecated-declarations"
                p = [[UIDocumentPickerViewController alloc] initWithURL:url inMode:UIDocumentPickerModeExportToService];
#pragma clang diagnostic pop
            }
            p.delegate = d;
            if (!files_present(p, d)) {
                files_finish_save(gen, FILES_FAILED);
            }
        });
    });
    return 1;
}

static void files_to_photos(int gen, NSURL *url, NSString *name, BOOL video)
{
    [PHPhotoLibrary.sharedPhotoLibrary
        performChanges:^{
            PHAssetResourceCreationOptions *o = [PHAssetResourceCreationOptions new];
            o.originalFilename = name;
            PHAssetCreationRequest *r = [PHAssetCreationRequest creationRequestForAsset];
            [r addResourceWithType:video ? PHAssetResourceTypeVideo : PHAssetResourceTypePhoto fileURL:url options:o];
        }
        completionHandler:^(BOOL ok, NSError *err) {
            BOOL denied = !ok && [PHPhotoLibrary authorizationStatus] == PHAuthorizationStatusDenied;
            files_finish_save(gen, ok ? FILES_READY : (denied ? FILES_DENIED : FILES_FAILED));
        }];
}

int salam_host_files_gallery(const char *path, const char *name, const char *mime)
{
    NSString *from = [NSString stringWithUTF8String:path];
    NSString *wanted = [NSString stringWithUTF8String:name];
    BOOL video = strncmp(mime, "video/", 6) == 0;
    if (from == nil || wanted == nil || ![NSFileManager.defaultManager isReadableFileAtPath:from]) {
        return 0;
    }
    int gen = files_begin_save();
    if (gen == 0) {
        return 0;
    }
    NSURL *url = [NSURL fileURLWithPath:from];
    if (@available(iOS 14.0, *)) {
        [PHPhotoLibrary requestAuthorizationForAccessLevel:PHAccessLevelAddOnly
                                                   handler:^(PHAuthorizationStatus s) {
                                                       if (!files_live(gen, YES)) {
                                                           return;
                                                       }
                                                       if (s == PHAuthorizationStatusAuthorized || s == PHAuthorizationStatusLimited) {
                                                           files_to_photos(gen, url, wanted, video);
                                                       } else {
                                                           files_finish_save(gen, FILES_DENIED);
                                                       }
                                                   }];
    } else {
        files_to_photos(gen, url, wanted, video);
    }
    return 1;
}

void salam_host_files_cancel(void)
{
    pthread_mutex_lock(&files_mu);
    BOOL pick = files_pick_state == FILES_WAITING;
    BOOL save = files_save_state == FILES_WAITING;
    NSString *dir = save ? files_export_dir : nil;
    if (pick) {
        files_pick_gen++;
        files_pick_state = FILES_IDLE;
    }
    if (save) {
        files_save_gen++;
        files_save_state = FILES_IDLE;
        files_export_dir = nil;
    }
    pthread_mutex_unlock(&files_mu);
    dispatch_async(dispatch_get_main_queue(), ^{
        if (pick) {
            [files_pick_delegate.shown dismissViewControllerAnimated:YES completion:nil];
        }
        if (save) {
            [files_save_delegate.shown dismissViewControllerAnimated:YES completion:nil];
        }
        if (dir != nil) {
            [NSFileManager.defaultManager removeItemAtPath:dir error:nil];
        }
    });
}

void salam_host_files_clear(void)
{
    pthread_mutex_lock(&files_mu);
    if (files_pick_state != FILES_WAITING) {
        files_pick_state = FILES_IDLE;
        files_records = @"";
        [NSFileManager.defaultManager removeItemAtPath:files_picked_dir() error:nil];
    }
    pthread_mutex_unlock(&files_mu);
}
#else
int salam_host_files_folder(void)
{
    return 0;
}

int salam_host_files_open(const char *types, int multiple, int media)
{
    (void)types;
    (void)multiple;
    (void)media;
    return 0;
}

int salam_host_files_pick_state(void)
{
    return 0;
}

int salam_host_files_save_state(void)
{
    return 0;
}

const char *salam_host_files_picked(void)
{
    return "";
}

int salam_host_files_save(const char *path, const char *name, const char *mime)
{
    (void)path;
    (void)name;
    (void)mime;
    return 0;
}

int salam_host_files_gallery(const char *path, const char *name, const char *mime)
{
    return salam_host_files_save(path, name, mime);
}

void salam_host_files_cancel(void)
{
}

void salam_host_files_clear(void)
{
}
#endif
