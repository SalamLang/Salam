/* nfc: NDEF tags through CoreNFC. Messages cross as hex. The simulator has no CoreNFC. See docs/design/DEVICE_APIS.md. */

#include "salam_host_ios.h"

#if SALAM_HOST_NFC && !TARGET_OS_SIMULATOR
#import <CoreNFC/CoreNFC.h>

#define NFC_EVENT 150

enum { NFC_IDLE, NFC_RUNNING, NFC_CANCELLED = 3, NFC_DENIED, NFC_FAILED };
enum { NFC_WRITE_IDLE, NFC_WRITE_WAITING, NFC_WRITE_READY, NFC_WRITE_READ_ONLY, NFC_WRITE_TOO_SMALL, NFC_WRITE_FAILED };

static pthread_mutex_t nfc_mu = PTHREAD_MUTEX_INITIALIZER;
static int nfc_gen;
static int nfc_state;
static int nfc_write_state;
static int nfc_seq;
static NSData *nfc_message;
static NSString *nfc_last;
static int nfc_linked;
static int nfc_busy;
static int nfc_answers;
static NSString *nfc_answer;

static void nfc_post(void)
{
    salam_host_post(SALAM_EV_DEVICE, NFC_EVENT, 0, 0, 0, 0, NULL);
}

static NSString *nfc_hex(NSData *data)
{
    const unsigned char *p = data.bytes;
    NSMutableString *out = [NSMutableString stringWithCapacity:data.length * 2];
    for (NSUInteger i = 0; i < data.length; i++) {
        [out appendFormat:@"%02x", p[i]];
    }
    return out;
}

static NSData *nfc_unhex(const char *hex)
{
    size_t n = strlen(hex) / 2;
    NSMutableData *out = [NSMutableData dataWithLength:n];
    unsigned char *p = out.mutableBytes;
    for (size_t i = 0; i < n; i++) {
        char two[3] = {hex[i * 2], hex[i * 2 + 1], 0};
        p[i] = (unsigned char)strtoul(two, NULL, 16);
    }
    return out;
}

/* CoreNFC hands out parsed records, so they are put back into NDEF bytes for the one parser in std/device/nfc. */
static NSData *nfc_encode(NFCNDEFMessage *m)
{
    NSMutableData *out = [NSMutableData data];
    NSUInteger count = m.records.count;
    for (NSUInteger i = 0; i < count; i++) {
        NFCNDEFPayload *r = m.records[i];
        NSData *type = r.type, *ident = r.identifier, *body = r.payload;
        if (type.length > 255 || ident.length > 255 || body.length > UINT32_MAX) {
            return nil;
        }
        BOOL small = body.length < 256;
        unsigned char head = (unsigned char)(r.typeNameFormat & 7);
        head |= (i == 0 ? 0x80 : 0) | (i == count - 1 ? 0x40 : 0) | (small ? 0x10 : 0) | (ident.length > 0 ? 0x08 : 0);
        unsigned char t = (unsigned char)type.length;
        [out appendBytes:&head length:1];
        [out appendBytes:&t length:1];
        uint32_t n = CFSwapInt32HostToBig((uint32_t)body.length);
        [out appendBytes:(small ? (const unsigned char *)&n + 3 : (const unsigned char *)&n) length:small ? 1 : 4];
        if (ident.length > 0) {
            unsigned char l = (unsigned char)ident.length;
            [out appendBytes:&l length:1];
        }
        [out appendData:type];
        [out appendData:ident];
        [out appendData:body];
    }
    return out;
}

static BOOL nfc_live(int gen)
{
    pthread_mutex_lock(&nfc_mu);
    BOOL r = nfc_gen == gen && nfc_state == NFC_RUNNING;
    pthread_mutex_unlock(&nfc_mu);
    return r;
}

static void nfc_found(int gen, NSData *bytes, BOOL writable, NSUInteger capacity)
{
    pthread_mutex_lock(&nfc_mu);
    BOOL live = nfc_gen == gen && nfc_state == NFC_RUNNING;
    if (live) {
        nfc_seq++;
        nfc_last = [NSString stringWithFormat:@"%d\x1f\x1f%d\x1f%lu\x1fNdef\x1f%@", nfc_seq, writable ? 1 : 0, (unsigned long)capacity, bytes != nil ? nfc_hex(bytes) : @""];
    }
    pthread_mutex_unlock(&nfc_mu);
    if (live) {
        nfc_post();
    }
}

static void nfc_written(int gen, int state)
{
    pthread_mutex_lock(&nfc_mu);
    BOOL live = nfc_gen == gen && nfc_write_state == NFC_WRITE_WAITING;
    if (live) {
        nfc_write_state = state;
        nfc_message = nil;
    }
    pthread_mutex_unlock(&nfc_mu);
    if (live) {
        nfc_post();
    }
}

static void nfc_ended(int gen, int state)
{
    pthread_mutex_lock(&nfc_mu);
    BOOL live = nfc_gen == gen && nfc_state == NFC_RUNNING;
    if (live) {
        nfc_state = state;
        nfc_message = nil;
        nfc_linked = 0;
        nfc_busy = 0;
        if (nfc_write_state == NFC_WRITE_WAITING) {
            nfc_write_state = state == NFC_CANCELLED ? NFC_WRITE_IDLE : NFC_WRITE_FAILED;
        }
    }
    pthread_mutex_unlock(&nfc_mu);
    if (live) {
        nfc_post();
    }
}

API_AVAILABLE(ios(11.0))
@interface SalamNfc : NSObject <NFCNDEFReaderSessionDelegate>
@property(nonatomic) int gen;
@property(nonatomic, strong) NFCNDEFReaderSession *session;
@end

API_AVAILABLE(ios(11.0))
static SalamNfc *nfc_reader;

@implementation SalamNfc

- (void)readerSessionDidBecomeActive:(NFCNDEFReaderSession *)session API_AVAILABLE(ios(13.0))
{
}

- (void)readerSession:(NFCNDEFReaderSession *)session didInvalidateWithError:(NSError *)error
{
    BOOL closed = error.code == NFCReaderSessionInvalidationErrorUserCanceled || error.code == NFCReaderSessionInvalidationErrorSessionTimeout;
    nfc_ended(self.gen, closed ? NFC_CANCELLED : (error.code == NFCReaderErrorSecurityViolation ? NFC_DENIED : NFC_FAILED));
}

- (void)readerSession:(NFCNDEFReaderSession *)session didDetectNDEFs:(NSArray<NFCNDEFMessage *> *)messages
{
    for (NFCNDEFMessage *m in messages) {
        nfc_found(self.gen, nfc_encode(m), NO, 0);
    }
}

- (void)readerSession:(NFCNDEFReaderSession *)session didDetectTags:(NSArray<__kindof id<NFCNDEFTag>> *)tags API_AVAILABLE(ios(13.0))
{
    int gen = self.gen;
    id<NFCNDEFTag> tag = tags.firstObject;
    if (tag == nil || !nfc_live(gen)) {
        return;
    }
    [session connectToTag:tag
        completionHandler:^(NSError *err) {
            if (err != nil) {
                [session restartPolling];
                return;
            }
            [tag queryNDEFStatusWithCompletionHandler:^(NFCNDEFStatus status, NSUInteger capacity, NSError *e) {
                [self handle:tag status:e == nil ? status : NFCNDEFStatusNotSupported capacity:capacity session:session];
            }];
        }];
}

- (void)handle:(id<NFCNDEFTag>)tag status:(NFCNDEFStatus)status capacity:(NSUInteger)capacity session:(NFCNDEFReaderSession *)session API_AVAILABLE(ios(13.0))
{
    int gen = self.gen;
    BOOL writable = status == NFCNDEFStatusReadWrite;
    pthread_mutex_lock(&nfc_mu);
    NSData *bytes = nfc_gen == gen && nfc_write_state == NFC_WRITE_WAITING ? nfc_message : nil;
    pthread_mutex_unlock(&nfc_mu);
    if (bytes != nil) {
        if (!writable || bytes.length > capacity) {
            nfc_written(gen, writable ? NFC_WRITE_TOO_SMALL : (status == NFCNDEFStatusReadOnly ? NFC_WRITE_READ_ONLY : NFC_WRITE_FAILED));
            [session restartPolling];
            return;
        }
        NFCNDEFMessage *m = [NFCNDEFMessage ndefMessageWithData:bytes];
        if (m == nil) {
            nfc_written(gen, NFC_WRITE_FAILED);
            [session restartPolling];
            return;
        }
        [tag writeNDEF:m
            completionHandler:^(NSError *err) {
                if (err == nil) {
                    nfc_found(gen, bytes, writable, capacity);
                }
                nfc_written(gen, err == nil ? NFC_WRITE_READY : NFC_WRITE_FAILED);
                [session restartPolling];
            }];
        return;
    }
    if (status == NFCNDEFStatusNotSupported) {
        nfc_found(gen, nil, NO, 0);
        [session restartPolling];
        return;
    }
    [tag readNDEFWithCompletionHandler:^(NFCNDEFMessage *m, NSError *err) {
        if (err == nil || err.code == NFCNdefReaderSessionErrorZeroLengthMessage) {
            nfc_found(gen, m != nil ? nfc_encode(m) : nil, writable, capacity);
        }
        [session restartPolling];
    }];
}

@end

static void nfc_answered(int gen, NSData *reply)
{
    pthread_mutex_lock(&nfc_mu);
    BOOL live = nfc_gen == gen && nfc_state == NFC_RUNNING;
    if (live) {
        nfc_busy = 0;
        nfc_answers++;
        nfc_answer = [NSString stringWithFormat:@"%d\x1f%d\x1f%@", nfc_answers, reply != nil ? 1 : 0, reply != nil ? nfc_hex(reply) : @""];
    }
    pthread_mutex_unlock(&nfc_mu);
    if (live) {
        nfc_post();
    }
}

/* Raw access: a tag reader session that stays connected to the tag it found. */
API_AVAILABLE(ios(13.0))
@interface SalamNfcRaw : NSObject <NFCTagReaderSessionDelegate>
@property(nonatomic) int gen;
@property(nonatomic, strong) NFCTagReaderSession *session;
@property(nonatomic, strong) id<NFCTag> tag;
@end

API_AVAILABLE(ios(13.0))
static SalamNfcRaw *nfc_raw;

@implementation SalamNfcRaw

- (void)tagReaderSessionDidBecomeActive:(NFCTagReaderSession *)session
{
}

- (void)tagReaderSession:(NFCTagReaderSession *)session didInvalidateWithError:(NSError *)error
{
    BOOL closed = error.code == NFCReaderSessionInvalidationErrorUserCanceled || error.code == NFCReaderSessionInvalidationErrorSessionTimeout;
    nfc_ended(self.gen, closed ? NFC_CANCELLED : (error.code == NFCReaderErrorSecurityViolation ? NFC_DENIED : NFC_FAILED));
}

- (void)tagReaderSession:(NFCTagReaderSession *)session didDetectTags:(NSArray<__kindof id<NFCTag>> *)tags
{
    int gen = self.gen;
    id<NFCTag> tag = tags.firstObject;
    if (tag == nil || !nfc_live(gen)) {
        return;
    }
    [session connectToTag:tag
        completionHandler:^(NSError *err) {
            if (err != nil) {
                [session restartPolling];
                return;
            }
            NSData *ident = nil;
            NSString *kinds = @"";
            if (tag.type == NFCTagTypeISO7816Compatible) {
                ident = [tag asNFCISO7816Tag].identifier;
                kinds = @"IsoDep";
            } else if (tag.type == NFCTagTypeMiFare) {
                ident = [tag asNFCMiFareTag].identifier;
                kinds = @"NfcA,MiFare";
            }
            self.tag = tag;
            pthread_mutex_lock(&nfc_mu);
            BOOL live = nfc_gen == gen && nfc_state == NFC_RUNNING;
            if (live) {
                nfc_linked = kinds.length > 0;
                nfc_busy = 0;
                nfc_seq++;
                nfc_last = [NSString stringWithFormat:@"%d\x1f%@\x1f" "0\x1f" "0\x1f%@\x1f", nfc_seq, ident != nil ? nfc_hex(ident) : @"", kinds];
            }
            pthread_mutex_unlock(&nfc_mu);
            if (live) {
                nfc_post();
            }
        }];
}

- (void)failed:(NSError *)error
{
    int gen = self.gen;
    if (error.code == NFCReaderTransceiveErrorTagConnectionLost || error.code == NFCReaderTransceiveErrorTagNotConnected) {
        pthread_mutex_lock(&nfc_mu);
        if (nfc_gen == gen) {
            nfc_linked = 0;
        }
        pthread_mutex_unlock(&nfc_mu);
        [self.session restartPolling];
    }
    nfc_answered(gen, nil);
}

- (void)send:(NSData *)data
{
    int gen = self.gen;
    if (self.tag.type == NFCTagTypeMiFare) {
        [[self.tag asNFCMiFareTag] sendMiFareCommand:data
                                   completionHandler:^(NSData *reply, NSError *error) {
                                       if (error != nil) {
                                           [self failed:error];
                                           return;
                                       }
                                       nfc_answered(gen, reply);
                                   }];
        return;
    }
    NFCISO7816APDU *apdu = [[NFCISO7816APDU alloc] initWithData:data];
    id<NFCISO7816Tag> iso = [self.tag asNFCISO7816Tag];
    if (apdu == nil || iso == nil) {
        nfc_answered(gen, nil);
        return;
    }
    [iso sendCommandAPDU:apdu
        completionHandler:^(NSData *reply, uint8_t sw1, uint8_t sw2, NSError *error) {
            if (error != nil) {
                [self failed:error];
                return;
            }
            /* Android hands the status word over at the end of the answer, so do the same. */
            unsigned char status[2] = {sw1, sw2};
            NSMutableData *all = [NSMutableData dataWithData:reply];
            [all appendBytes:status length:2];
            nfc_answered(gen, all);
        }];
}

@end

int salam_host_nfc_start_raw(const char *message)
{
    if (@available(iOS 13.0, *)) {
        if (!NFCTagReaderSession.readingAvailable) {
            return 0;
        }
        NSString *text = [NSString stringWithUTF8String:message];
        pthread_mutex_lock(&nfc_mu);
        nfc_state = NFC_RUNNING;
        nfc_write_state = NFC_WRITE_IDLE;
        nfc_message = nil;
        nfc_linked = 0;
        nfc_busy = 0;
        int gen = ++nfc_gen;
        pthread_mutex_unlock(&nfc_mu);
        dispatch_async(dispatch_get_main_queue(), ^{
            if (!nfc_live(gen)) {
                return;
            }
            SalamNfcRaw *r = [SalamNfcRaw new];
            r.gen = gen;
            r.session = [[NFCTagReaderSession alloc] initWithPollingOption:NFCPollingISO14443 delegate:r queue:dispatch_get_main_queue()];
            if (r.session == nil) {
                nfc_ended(gen, NFC_FAILED);
                return;
            }
            if (text.length > 0) {
                r.session.alertMessage = text;
            }
            nfc_raw = r;
            [r.session beginSession];
        });
        return 1;
    }
    return 0;
}

int salam_host_nfc_transceive(const char *hex)
{
    if (@available(iOS 13.0, *)) {
        NSData *data = nfc_unhex(hex);
        pthread_mutex_lock(&nfc_mu);
        BOOL live = nfc_state == NFC_RUNNING && nfc_linked && !nfc_busy && data.length > 0;
        if (live) {
            nfc_busy = 1;
        }
        int gen = nfc_gen;
        pthread_mutex_unlock(&nfc_mu);
        if (!live) {
            return 0;
        }
        dispatch_async(dispatch_get_main_queue(), ^{
            if (nfc_raw != nil && nfc_raw.gen == gen) {
                [nfc_raw send:data];
            }
        });
        return 1;
    }
    return 0;
}

const char *salam_host_nfc_response(void)
{
    static char *copy;
    pthread_mutex_lock(&nfc_mu);
    NSString *s = nfc_answer;
    pthread_mutex_unlock(&nfc_mu);
    free(copy);
    copy = s.length > 0 ? strdup(s.UTF8String) : NULL;
    return copy != NULL ? copy : "";
}

int salam_host_nfc_status(void)
{
    if (@available(iOS 11.0, *)) {
        return NFCNDEFReaderSession.readingAvailable ? 2 : 0;
    }
    return 0;
}

int salam_host_nfc_settings(void)
{
    return 0;
}

int salam_host_nfc_start(const char *message)
{
    if (salam_host_nfc_status() != 2) {
        return 0;
    }
    NSString *text = [NSString stringWithUTF8String:message];
    pthread_mutex_lock(&nfc_mu);
    nfc_state = NFC_RUNNING;
    nfc_write_state = NFC_WRITE_IDLE;
    nfc_message = nil;
    int gen = ++nfc_gen;
    pthread_mutex_unlock(&nfc_mu);
    dispatch_async(dispatch_get_main_queue(), ^{
        if (!nfc_live(gen)) {
            return;
        }
        if (@available(iOS 11.0, *)) {
            SalamNfc *r = [SalamNfc new];
            r.gen = gen;
            r.session = [[NFCNDEFReaderSession alloc] initWithDelegate:r queue:nil invalidateAfterFirstRead:NO];
            if (text.length > 0) {
                r.session.alertMessage = text;
            }
            nfc_reader = r;
            [r.session beginSession];
        }
    });
    return 1;
}

int salam_host_nfc_stop(void)
{
    pthread_mutex_lock(&nfc_mu);
    nfc_gen++;
    nfc_state = NFC_IDLE;
    nfc_message = nil;
    nfc_linked = 0;
    nfc_busy = 0;
    if (nfc_write_state == NFC_WRITE_WAITING) {
        nfc_write_state = NFC_WRITE_IDLE;
    }
    pthread_mutex_unlock(&nfc_mu);
    dispatch_async(dispatch_get_main_queue(), ^{
        if (@available(iOS 11.0, *)) {
            if (nfc_reader != nil && !nfc_live(nfc_reader.gen)) {
                [nfc_reader.session invalidateSession];
                nfc_reader = nil;
            }
        }
        if (@available(iOS 13.0, *)) {
            if (nfc_raw != nil && !nfc_live(nfc_raw.gen)) {
                [nfc_raw.session invalidateSession];
                nfc_raw = nil;
            }
        }
    });
    return 1;
}

int salam_host_nfc_state(void)
{
    pthread_mutex_lock(&nfc_mu);
    int s = nfc_state;
    pthread_mutex_unlock(&nfc_mu);
    return s;
}

int salam_host_nfc_write_state(void)
{
    pthread_mutex_lock(&nfc_mu);
    int s = nfc_write_state;
    pthread_mutex_unlock(&nfc_mu);
    return s;
}

/* Static buffer, valid until the next call. */
const char *salam_host_nfc_tag(void)
{
    static char *copy;
    pthread_mutex_lock(&nfc_mu);
    NSString *s = nfc_last;
    pthread_mutex_unlock(&nfc_mu);
    free(copy);
    copy = s.length > 0 ? strdup(s.UTF8String) : NULL;
    return copy != NULL ? copy : "";
}

int salam_host_nfc_write(const char *hex)
{
    if (@available(iOS 13.0, *)) {
        NSData *data = nfc_unhex(hex);
        pthread_mutex_lock(&nfc_mu);
        BOOL live = nfc_state == NFC_RUNNING && data.length > 0;
        if (live) {
            nfc_message = data;
            nfc_write_state = NFC_WRITE_WAITING;
        }
        pthread_mutex_unlock(&nfc_mu);
        return live ? 1 : 0;
    }
    return 0;
}
#else
int salam_host_nfc_status(void)
{
    return 0;
}

int salam_host_nfc_settings(void)
{
    return 0;
}

int salam_host_nfc_start(const char *message)
{
    (void)message;
    return 0;
}

int salam_host_nfc_stop(void)
{
    return 0;
}

int salam_host_nfc_state(void)
{
    return 0;
}

int salam_host_nfc_write_state(void)
{
    return 0;
}

const char *salam_host_nfc_tag(void)
{
    return "";
}

int salam_host_nfc_write(const char *hex)
{
    (void)hex;
    return 0;
}

int salam_host_nfc_start_raw(const char *message)
{
    (void)message;
    return 0;
}

int salam_host_nfc_transceive(const char *hex)
{
    (void)hex;
    return 0;
}

const char *salam_host_nfc_response(void)
{
    return "";
}
#endif
