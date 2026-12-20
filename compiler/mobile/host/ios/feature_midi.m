/* midi: ports through CoreMIDI (see docs/design/DEVICE_APIS.md). Received bytes
 * wait here as "id \x1f seconds \x1f hex" records, and one SALAM_EV_DEVICE is
 * posted until the app reads them. The app tool sets SALAM_HOST_MIDI and links
 * CoreMIDI when the app calls these functions. */

#include "salam_host_ios.h"

#if SALAM_HOST_MIDI
#import <CoreMIDI/CoreMIDI.h>
#import <mach/mach_time.h>

#define MIDI_EVENT 200
#define MIDI_QUEUE_MAX (4 * 1024 * 1024)
#define MIDI_PACKET_MAX 1024

struct midi_port {
    char *id;
    uintptr_t tag;
    MIDIEndpointRef item;
    struct midi_port *next;
};

static pthread_mutex_t midi_mu = PTHREAD_MUTEX_INITIALIZER;
static char *midi_records;
static char *midi_handed;
static char *midi_queue;
static size_t midi_used;
static size_t midi_room;
static char *midi_taken;
static struct midi_port *midi_opened;
static uintptr_t midi_tags;
static int midi_flags;
static int midi_posted;
static int midi_session;
static int midi_running;
static double midi_tick;
static MIDIClientRef midi_client;
static MIDIPortRef midi_in;
static MIDIPortRef midi_out;

static void midi_raise(void)
{
    salam_host_post(SALAM_EV_DEVICE, MIDI_EVENT, 0, 0, 0, 0, NULL);
}

static int midi_mark_locked(int flag)
{
    midi_flags |= flag;
    int post = !midi_posted;
    midi_posted = 1;
    return post;
}

static struct midi_port *midi_find_locked(const char *id)
{
    for (struct midi_port *p = midi_opened; p != NULL; p = p->next) {
        if (strcmp(p->id, id) == 0) {
            return p;
        }
    }
    return NULL;
}

/* Removes one port, or every port when id is NULL, and stops its input. The
 * id may be the text of the port itself, so it is not read after the free. */
static void midi_forget_locked(const char *id)
{
    struct midi_port **at = &midi_opened;
    while (*at != NULL) {
        struct midi_port *p = *at;
        if (id != NULL && strcmp(p->id, id) != 0) {
            at = &p->next;
            continue;
        }
        *at = p->next;
        MIDIEndpointRef item = p->item;
        if (item != 0 && strncmp(p->id, "in:", 3) == 0) {
            dispatch_async(dispatch_get_main_queue(), ^{
                MIDIPortDisconnectSource(midi_in, item);
            });
        }
        free(p->id);
        free(p);
        if (id != NULL) {
            return;
        }
    }
}

static int midi_is_current(int session)
{
    pthread_mutex_lock(&midi_mu);
    int ok = midi_running && session == midi_session;
    pthread_mutex_unlock(&midi_mu);
    return ok;
}

static int midi_room_locked(size_t more)
{
    size_t need = midi_used + more;
    if (need > MIDI_QUEUE_MAX) {
        return 0;
    }
    if (need > midi_room) {
        size_t room = midi_room > 0 ? midi_room : 1024;
        while (room < need) {
            room *= 2;
        }
        char *grown = realloc(midi_queue, room);
        if (grown == NULL) {
            return 0;
        }
        midi_queue = grown;
        midi_room = room;
    }
    return 1;
}

static void midi_hear(uintptr_t tag, const Byte *bytes, int count, MIDITimeStamp when)
{
    static const char digits[] = "0123456789abcdef";
    char stamp[40];
    int n = snprintf(stamp, sizeof(stamp), "\x1f%.6f\x1f", (double)(when != 0 ? when : mach_absolute_time()) * midi_tick);
    if (count <= 0 || n <= 0 || n >= (int)sizeof(stamp)) {
        return;
    }
    int post = 0;
    pthread_mutex_lock(&midi_mu);
    struct midi_port *port = midi_opened;
    while (port != NULL && port->tag != tag) {
        port = port->next;
    }
    size_t len = port != NULL ? strlen(port->id) : 0;
    if (port != NULL && midi_room_locked(len + (size_t)n + (size_t)count * 2 + 2)) {
        char *p = midi_queue + midi_used;
        if (midi_used > 0) {
            *p++ = '\x1e';
        }
        memcpy(p, port->id, len);
        p += len;
        memcpy(p, stamp, (size_t)n);
        p += n;
        for (int i = 0; i < count; i++) {
            *p++ = digits[bytes[i] >> 4];
            *p++ = digits[bytes[i] & 15];
        }
        *p = 0;
        midi_used = (size_t)(p - midi_queue);
        post = midi_mark_locked(1);
    }
    pthread_mutex_unlock(&midi_mu);
    if (post) {
        midi_raise();
    }
}

static NSString *midi_key(MIDIEndpointRef item, int incoming)
{
    SInt32 uid = 0;
    if (item == 0 || MIDIObjectGetIntegerProperty(item, kMIDIPropertyUniqueID, &uid) != noErr) {
        return nil;
    }
    return [NSString stringWithFormat:@"%@%d", incoming ? @"in:" : @"out:", (int)uid];
}

static NSString *midi_title(MIDIEndpointRef item)
{
    CFStringRef text = NULL;
    if (MIDIObjectGetStringProperty(item, kMIDIPropertyDisplayName, &text) != noErr || text == NULL) {
        return @"MIDI";
    }
    NSString *name = CFBridgingRelease(text);
    return [[name componentsSeparatedByCharactersInSet:[NSCharacterSet controlCharacterSet]]
        componentsJoinedByString:@" "];
}

static MIDIEndpointRef midi_look(NSString *key)
{
    int incoming = [key hasPrefix:@"in:"];
    ItemCount n = incoming ? MIDIGetNumberOfSources() : MIDIGetNumberOfDestinations();
    for (ItemCount i = 0; i < n; i++) {
        MIDIEndpointRef item = incoming ? MIDIGetSource(i) : MIDIGetDestination(i);
        if ([midi_key(item, incoming) isEqualToString:key]) {
            return item;
        }
    }
    return 0;
}

static void midi_tell(void)
{
    NSMutableArray<NSString *> *rows = [NSMutableArray array];
    NSMutableSet<NSString *> *here = [NSMutableSet set];
    for (int incoming = 1; incoming >= 0; incoming--) {
        ItemCount n = incoming ? MIDIGetNumberOfSources() : MIDIGetNumberOfDestinations();
        for (ItemCount i = 0; i < n; i++) {
            MIDIEndpointRef item = incoming ? MIDIGetSource(i) : MIDIGetDestination(i);
            NSString *key = midi_key(item, incoming);
            if (key != nil) {
                [here addObject:key];
                [rows addObject:[@[ key, midi_title(item), incoming ? @"1" : @"0" ] componentsJoinedByString:@"\x1f"]];
            }
        }
    }
    const char *text = [rows componentsJoinedByString:@"\x1e"].UTF8String;
    int post = 0;
    pthread_mutex_lock(&midi_mu);
    if (midi_running) {
        free(midi_records);
        midi_records = strdup(text != NULL ? text : "");
        struct midi_port *p = midi_opened;
        while (p != NULL) {
            struct midi_port *next = p->next;
            if (![here containsObject:@(p->id)]) {
                midi_forget_locked(p->id);
            }
            p = next;
        }
        post = midi_mark_locked(2);
    }
    pthread_mutex_unlock(&midi_mu);
    if (post) {
        midi_raise();
    }
}

static int midi_connect_client(void)
{
    if (midi_client != 0) {
        return 1;
    }
    mach_timebase_info_data_t base;
    mach_timebase_info(&base);
    midi_tick = (double)base.numer / (double)base.denom / 1e9;
    OSStatus r = MIDIClientCreateWithBlock(CFSTR("Salam"), &midi_client, ^(const MIDINotification *note) {
        if (note->messageID == kMIDIMsgSetupChanged) {
            midi_tell();
        }
    });
    if (r == noErr) {
        r = MIDIInputPortCreateWithBlock(midi_client, CFSTR("Salam in"), &midi_in,
                                         ^(const MIDIPacketList *list, void *source) {
                                             const MIDIPacket *p = &list->packet[0];
                                             for (UInt32 i = 0; i < list->numPackets; i++) {
                                                 midi_hear((uintptr_t)source, p->data, p->length, p->timeStamp);
                                                 p = MIDIPacketNext(p);
                                             }
                                         });
    }
    if (r == noErr) {
        r = MIDIOutputPortCreate(midi_client, CFSTR("Salam out"), &midi_out);
    }
    if (r != noErr) {
        NSLog(@"salam: MIDI is not available (%d)", (int)r);
        if (midi_client != 0) {
            MIDIClientDispose(midi_client);
            midi_client = 0;
        }
        return 0;
    }
    return 1;
}

static int midi_reset(int running)
{
    pthread_mutex_lock(&midi_mu);
    free(midi_records);
    midi_records = NULL;
    midi_forget_locked(NULL);
    midi_used = 0;
    midi_flags = 0;
    midi_posted = 0;
    midi_running = running;
    int session = ++midi_session;
    pthread_mutex_unlock(&midi_mu);
    return session;
}

int salam_host_midi_supported(void)
{
    return 1;
}

int salam_host_midi_start(void)
{
    int session = midi_reset(1);
    dispatch_async(dispatch_get_main_queue(), ^{
        if (!midi_is_current(session)) {
            return;
        }
        if (midi_connect_client()) {
            midi_tell();
            return;
        }
        /* Flag 4 tells the program that MIDI could not start. */
        pthread_mutex_lock(&midi_mu);
        int post = midi_running && session == midi_session ? midi_mark_locked(4) : 0;
        pthread_mutex_unlock(&midi_mu);
        if (post) {
            midi_raise();
        }
    });
    return 1;
}

int salam_host_midi_stop(void)
{
    midi_reset(0);
    return 1;
}

int salam_host_midi_poll(void)
{
    pthread_mutex_lock(&midi_mu);
    int flags = midi_flags;
    midi_flags = 0;
    midi_posted = 0;
    pthread_mutex_unlock(&midi_mu);
    return flags;
}

/* Valid until the next call. */
const char *salam_host_midi_ports(void)
{
    pthread_mutex_lock(&midi_mu);
    free(midi_handed);
    midi_handed = midi_records != NULL ? strdup(midi_records) : NULL;
    const char *out = midi_handed != NULL ? midi_handed : "";
    pthread_mutex_unlock(&midi_mu);
    return out;
}

/* Valid until the next call. */
const char *salam_host_midi_take(void)
{
    pthread_mutex_lock(&midi_mu);
    free(midi_taken);
    midi_taken = midi_used > 0 ? midi_queue : NULL;
    if (midi_taken != NULL) {
        midi_queue = NULL;
        midi_used = 0;
        midi_room = 0;
    }
    const char *out = midi_taken != NULL ? midi_taken : "";
    pthread_mutex_unlock(&midi_mu);
    return out;
}

static int midi_listed_locked(const char *id)
{
    size_t n = strlen(id);
    const char *p = midi_records;
    while (n > 0 && p != NULL && *p != 0) {
        if (strncmp(p, id, n) == 0 && p[n] == '\x1f') {
            return 1;
        }
        p = strchr(p, '\x1e');
        p = p != NULL ? p + 1 : NULL;
    }
    return 0;
}

static void midi_join(NSString *key, uintptr_t tag)
{
    MIDIEndpointRef item = midi_look(key);
    OSStatus r = item != 0 ? noErr : kMIDIUnknownEndpoint;
    pthread_mutex_lock(&midi_mu);
    struct midi_port *p = midi_find_locked(key.UTF8String);
    int wanted = p != NULL && p->tag == tag;
    if (wanted) {
        p->item = item;
    }
    pthread_mutex_unlock(&midi_mu);
    if (!wanted) {
        return;
    }
    if (r == noErr && [key hasPrefix:@"in:"]) {
        r = MIDIPortConnectSource(midi_in, item, (void *)tag);
    }
    if (r == noErr) {
        return;
    }
    int post = 0;
    pthread_mutex_lock(&midi_mu);
    p = midi_find_locked(key.UTF8String);
    if (p != NULL && p->tag == tag) {
        p->item = 0;
        midi_forget_locked(key.UTF8String);
        post = midi_mark_locked(2);
    }
    pthread_mutex_unlock(&midi_mu);
    if (post) {
        midi_raise();
    }
}

int salam_host_midi_open(const char *id)
{
    NSString *key = id != NULL ? [NSString stringWithUTF8String:id] : nil;
    if (key == nil) {
        return 0;
    }
    uintptr_t tag = 0;
    pthread_mutex_lock(&midi_mu);
    int known = midi_running && midi_listed_locked(id);
    if (known && midi_find_locked(id) == NULL) {
        struct midi_port *p = calloc(1, sizeof(*p));
        char *name = strdup(id);
        if (p == NULL || name == NULL) {
            free(p);
            free(name);
            known = 0;
        } else {
            tag = ++midi_tags;
            p->id = name;
            p->tag = tag;
            p->next = midi_opened;
            midi_opened = p;
        }
    }
    pthread_mutex_unlock(&midi_mu);
    if (tag != 0) {
        dispatch_async(dispatch_get_main_queue(), ^{
            midi_join(key, tag);
        });
    }
    return known;
}

int salam_host_midi_close(const char *id)
{
    if (id == NULL) {
        return 0;
    }
    pthread_mutex_lock(&midi_mu);
    midi_forget_locked(id);
    pthread_mutex_unlock(&midi_mu);
    return 1;
}

int salam_host_midi_is_open(const char *id)
{
    pthread_mutex_lock(&midi_mu);
    int r = id != NULL && midi_find_locked(id) != NULL;
    pthread_mutex_unlock(&midi_mu);
    return r;
}

/* Where the message that starts at `at` ends. The bytes were checked by the
 * program, so every message starts with its status byte. */
static NSUInteger midi_message_end(const Byte *b, NSUInteger n, NSUInteger at)
{
    Byte s = b[at];
    NSUInteger e = at + 1;
    if (s == 0xF0) {
        while (e < n && b[e] != 0xF7) {
            e++;
        }
        return e < n ? e + 1 : n;
    }
    if (s < 0xF0) {
        e += ((s & 0xF0) == 0xC0 || (s & 0xF0) == 0xD0) ? 1 : 2;
    } else if (s == 0xF2) {
        e += 2;
    } else if (s == 0xF1 || s == 0xF3) {
        e += 1;
    }
    return MIN(e, n);
}

static int midi_packet(MIDIEndpointRef item, const Byte *bytes, NSUInteger n)
{
    Byte room[MIDI_PACKET_MAX + 64] __attribute__((aligned(8)));
    MIDIPacketList *list = (MIDIPacketList *)room;
    MIDIPacket *p = MIDIPacketListInit(list);
    p = MIDIPacketListAdd(list, sizeof(room), p, 0, n, bytes);
    return p != NULL && MIDISend(midi_out, item, list) == noErr;
}

/* Core MIDI wants whole short messages in a packet, and a system exclusive
 * message in packets of its own. */
static void midi_write(MIDIEndpointRef item, NSData *data)
{
    const Byte *bytes = data.bytes;
    NSUInteger n = data.length;
    NSUInteger at = 0;
    while (at < n) {
        NSUInteger stop = midi_message_end(bytes, n, at);
        if (bytes[at] == 0xF0) {
            while (at < stop) {
                NSUInteger piece = MIN(stop - at, (NSUInteger)MIDI_PACKET_MAX);
                if (!midi_packet(item, bytes + at, piece)) {
                    return;
                }
                at += piece;
            }
            continue;
        }
        while (stop < n && bytes[stop] != 0xF0 && midi_message_end(bytes, n, stop) - at <= MIDI_PACKET_MAX) {
            stop = midi_message_end(bytes, n, stop);
        }
        if (!midi_packet(item, bytes + at, stop - at)) {
            return;
        }
        at = stop;
    }
}

int salam_host_midi_send(const char *id, const unsigned char *bytes, int count)
{
    if (id == NULL || bytes == NULL || count <= 0 || strncmp(id, "out:", 4) != 0) {
        return 0;
    }
    pthread_mutex_lock(&midi_mu);
    struct midi_port *p = midi_find_locked(id);
    uintptr_t tag = p != NULL ? p->tag : 0;
    pthread_mutex_unlock(&midi_mu);
    if (tag == 0) {
        return 0;
    }
    NSString *key = [NSString stringWithUTF8String:id];
    NSData *data = [NSData dataWithBytes:bytes length:(NSUInteger)count];
    dispatch_async(dispatch_get_main_queue(), ^{
        pthread_mutex_lock(&midi_mu);
        struct midi_port *now = midi_find_locked(key.UTF8String);
        MIDIEndpointRef item = now != NULL && now->tag == tag ? now->item : 0;
        pthread_mutex_unlock(&midi_mu);
        if (item != 0) {
            midi_write(item, data);
        }
    });
    return 1;
}
#endif
