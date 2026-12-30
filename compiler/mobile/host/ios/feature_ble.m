/* ble: BLE GATT client for device.ble (docs/design/DEVICE_APIS.md).
 * Uses the host's CBCentralManager (g_central, delegate SalamBluetooth); the
 * connection callbacks are added to SalamBluetooth by the category below.
 * Strings returned to Salam are static buffers replaced by the next call of
 * the same function; the Salam side clones them. Event kinds 140 to 149. */

#if SALAM_HOST_BLUETOOTH

#define BLE_US @"\x1f"
#define BLE_RS @"\x1e"
#define BLE_CONNECT_SECONDS 30
#define BLE_QUEUE_MAX 64

@interface SalamBleLink : NSObject
@property(nonatomic, strong) CBPeripheral *peripheral;
@property(nonatomic, copy) NSString *key;
@property(nonatomic) int state;
@property(nonatomic) int pending;
@property(nonatomic) int rssi;
/* Writes waiting for room, each @[ characteristic, data, op, @(response) ]. */
@property(nonatomic, strong) NSMutableArray<NSArray *> *queue;
@property(nonatomic) int stalled;
@end

@implementation SalamBleLink
@end

@interface SalamBlePeripheral : NSObject <CBPeripheralDelegate>
@end

static NSMutableDictionary<NSString *, SalamBleLink *> *ble_links;
static NSMutableDictionary<NSString *, NSNumber *> *ble_ops;
static NSMutableDictionary<NSString *, NSNumber *> *ble_waiting;
static NSMutableDictionary<NSString *, NSString *> *ble_values;
static NSMutableArray<NSString *> *ble_inbox;
static SalamBlePeripheral *ble_delegate;
static int ble_posted;

static void ble_post(int kind)
{
    salam_host_post(SALAM_EV_DEVICE, kind, 0, 0, 0, 0, NULL);
}

static void ble_setup(void)
{
    bt_open();
    if (ble_links == nil) {
        ble_links = [NSMutableDictionary new];
        ble_ops = [NSMutableDictionary new];
        ble_waiting = [NSMutableDictionary new];
        ble_values = [NSMutableDictionary new];
        ble_inbox = [NSMutableArray new];
        ble_delegate = [SalamBlePeripheral new];
    }
}

static NSString *ble_full(CBUUID *u)
{
    NSString *s = u.UUIDString.lowercaseString;
    if (s.length == 4) {
        return [NSString stringWithFormat:@"0000%@-0000-1000-8000-00805f9b34fb", s];
    }
    if (s.length == 8) {
        return [NSString stringWithFormat:@"%@-0000-1000-8000-00805f9b34fb", s];
    }
    return s;
}

static NSString *ble_hex(NSData *data)
{
    static const char digits[] = "0123456789abcdef";
    const unsigned char *p = data.bytes;
    NSMutableString *out = [NSMutableString stringWithCapacity:data.length * 2];
    for (NSUInteger i = 0; i < data.length; i++) {
        [out appendFormat:@"%c%c", digits[p[i] >> 4], digits[p[i] & 15]];
    }
    return out;
}

static int ble_nibble(char c)
{
    if (c >= '0' && c <= '9') {
        return c - '0';
    }
    if (c >= 'a' && c <= 'f') {
        return c - 'a' + 10;
    }
    if (c >= 'A' && c <= 'F') {
        return c - 'A' + 10;
    }
    return -1;
}

static NSData *ble_bytes(const char *hex)
{
    size_t n = strlen(hex);
    if (n % 2 != 0) {
        return nil;
    }
    NSMutableData *out = [NSMutableData dataWithLength:n / 2];
    unsigned char *p = out.mutableBytes;
    for (size_t i = 0; i < n / 2; i++) {
        int hi = ble_nibble(hex[i * 2]);
        int lo = ble_nibble(hex[i * 2 + 1]);
        if (hi < 0 || lo < 0) {
            return nil;
        }
        p[i] = (unsigned char)((hi << 4) | lo);
    }
    return out;
}

static NSString *ble_str(const char *s)
{
    NSString *r = s != NULL ? [NSString stringWithUTF8String:s] : nil;
    return r != nil ? r : @"";
}

static SalamBleLink *ble_link_of(CBPeripheral *p)
{
    for (SalamBleLink *link in ble_links.allValues) {
        if (link.peripheral == p) {
            return link;
        }
    }
    return nil;
}

static NSString *ble_key(SalamBleLink *link, CBCharacteristic *c)
{
    return [NSString stringWithFormat:@"%@|%@|%@", link.key, ble_full(c.service.UUID), ble_full(c.UUID)];
}

static int ble_status(NSError *error)
{
    if (error == nil) {
        return 2;
    }
    if ([error.domain isEqualToString:CBATTErrorDomain]) {
        switch (error.code) {
        case CBATTErrorReadNotPermitted:
        case CBATTErrorWriteNotPermitted:
        case CBATTErrorInsufficientAuthentication:
        case CBATTErrorInsufficientAuthorization:
        case CBATTErrorInsufficientEncryption:
            return 3;
        default:
            break;
        }
    }
    return 4;
}

static void ble_asked(NSString *op)
{
    ble_waiting[op] = @(ble_waiting[op].intValue + 1);
    ble_ops[op] = @1;
}

/* The state of a characteristic is the state of its last request. Returns 0 when none was waiting. */
static int ble_answered(NSString *op, NSError *error)
{
    int n = ble_waiting[op].intValue;
    if (n <= 0) {
        return 0;
    }
    ble_waiting[op] = @(n - 1);
    if (n == 1) {
        ble_ops[op] = @(ble_status(error));
    }
    return 1;
}

static void ble_fail_ops(SalamBleLink *link)
{
    [link.queue removeAllObjects];
    NSString *prefix0 = [NSString stringWithFormat:@"0|%@|", link.key];
    NSString *prefix1 = [NSString stringWithFormat:@"1|%@|", link.key];
    for (NSString *k in ble_ops.allKeys) {
        if (ble_ops[k].intValue == 1 && ([k hasPrefix:prefix0] || [k hasPrefix:prefix1])) {
            ble_ops[k] = @4;
            ble_waiting[k] = @0;
        }
    }
}

static CBCharacteristic *ble_find(SalamBleLink *link, NSString *svc, NSString *chr)
{
    if (link == nil || link.state != 2) {
        return nil;
    }
    for (CBService *s in link.peripheral.services) {
        if (![ble_full(s.UUID) isEqualToString:svc]) {
            continue;
        }
        for (CBCharacteristic *c in s.characteristics) {
            if ([ble_full(c.UUID) isEqualToString:chr]) {
                return c;
            }
        }
    }
    return nil;
}

static void ble_send(SalamBleLink *link)
{
    NSArray *item = link.queue.firstObject;
    [link.queue removeObjectAtIndex:0];
    int response = [item[3] intValue];
    [link.peripheral writeValue:item[1]
              forCharacteristic:item[0]
                           type:response ? CBCharacteristicWriteWithResponse : CBCharacteristicWriteWithoutResponse];
    if (!response) {
        ble_answered(item[2], nil);
        ble_post(143);
    }
}

/* iOS drops a write without a response that is given while it has no room for it. */
static void ble_drain(SalamBleLink *link)
{
    while (link.state == 2 && link.queue.count > 0) {
        NSArray *head = link.queue.firstObject;
        if (![head[3] intValue] && !link.peripheral.canSendWriteWithoutResponse) {
            if (!link.stalled) {
                link.stalled = 1;
                /* Some iOS versions never call back before the first write, so do not wait forever. */
                dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)NSEC_PER_SEC), dispatch_get_main_queue(), ^{
                    link.stalled = 0;
                    if (link.state == 2 && link.queue.firstObject == head) {
                        ble_send(link);
                    }
                    ble_drain(link);
                });
            }
            return;
        }
        ble_send(link);
    }
}

static void ble_ready(SalamBleLink *link)
{
    link.state = 2;
    ble_post(140);
    ble_post(141);
}

static void ble_start(SalamBleLink *link, int tries)
{
    if (link.state != 1 || ble_links[link.key] != link) {
        return;
    }
    if (g_central.state == CBManagerStatePoweredOn) {
        NSUUID *uuid = [[NSUUID alloc] initWithUUIDString:link.key];
        CBPeripheral *p = uuid != nil ? [g_central retrievePeripheralsWithIdentifiers:@[ uuid ]].firstObject : nil;
        if (p == nil) {
            link.state = 3;
            ble_post(140);
            return;
        }
        link.peripheral = p;
        p.delegate = ble_delegate;
        [g_central connectPeripheral:p options:nil];
        /* iOS itself never gives up on a connection. */
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(BLE_CONNECT_SECONDS * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
            if (link.state != 1 || ble_links[link.key] != link) {
                return;
            }
            link.state = 3;
            [g_central cancelPeripheralConnection:p];
            ble_post(140);
        });
        return;
    }
    if ((g_central.state == CBManagerStateUnknown || g_central.state == CBManagerStateResetting) && tries < 20) {
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(NSEC_PER_SEC / 2)), dispatch_get_main_queue(), ^{
            ble_start(link, tries + 1);
        });
        return;
    }
    link.state = 3;
    ble_post(140);
}

/* iOS drops every connection without a didDisconnect call when Bluetooth is switched off. */
static void ble_radio_changed(void)
{
    if (g_central.state == CBManagerStatePoweredOn || g_central.state == CBManagerStateUnknown) {
        return;
    }
    for (SalamBleLink *link in ble_links.allValues) {
        if (link.peripheral == nil || (link.state != 1 && link.state != 2)) {
            continue;
        }
        link.state = link.state == 2 ? 0 : 3;
        link.peripheral = nil;
        ble_fail_ops(link);
        ble_post(140);
    }
}

@interface SalamBluetooth (Ble)
@end

@implementation SalamBluetooth (Ble)

- (void)centralManager:(CBCentralManager *)central didConnectPeripheral:(CBPeripheral *)peripheral
{
    SalamBleLink *link = ble_link_of(peripheral);
    if (link == nil) {
        return;
    }
    peripheral.delegate = ble_delegate;
    [peripheral discoverServices:nil];
}

- (void)centralManager:(CBCentralManager *)central didFailToConnectPeripheral:(CBPeripheral *)peripheral error:(NSError *)error
{
    SalamBleLink *link = ble_link_of(peripheral);
    if (link == nil) {
        return;
    }
    if (link.state != 0) {
        link.state = 3;
    }
    ble_fail_ops(link);
    ble_post(140);
}

- (void)centralManager:(CBCentralManager *)central didDisconnectPeripheral:(CBPeripheral *)peripheral error:(NSError *)error
{
    SalamBleLink *link = ble_link_of(peripheral);
    if (link == nil) {
        return;
    }
    if (link.state == 1 && error == nil) {
        /* The end of an earlier connection, closed by Disconnect just before this Connect. */
        [central connectPeripheral:peripheral options:nil];
        return;
    }
    link.state = link.state == 2 || link.state == 0 ? 0 : 3;
    ble_fail_ops(link);
    ble_post(140);
}

@end

@implementation SalamBlePeripheral

- (void)peripheralIsReadyToSendWriteWithoutResponse:(CBPeripheral *)peripheral
{
    SalamBleLink *link = ble_link_of(peripheral);
    if (link != nil) {
        ble_drain(link);
    }
}

- (void)peripheral:(CBPeripheral *)peripheral didDiscoverServices:(NSError *)error
{
    SalamBleLink *link = ble_link_of(peripheral);
    if (link == nil || link.state != 1) {
        return;
    }
    if (error != nil) {
        link.state = 3;
        [g_central cancelPeripheralConnection:peripheral];
        ble_post(140);
        return;
    }
    link.pending = (int)peripheral.services.count;
    if (link.pending == 0) {
        ble_ready(link);
        return;
    }
    for (CBService *s in peripheral.services) {
        [peripheral discoverCharacteristics:nil forService:s];
    }
}

- (void)peripheral:(CBPeripheral *)peripheral didDiscoverCharacteristicsForService:(CBService *)service error:(NSError *)error
{
    SalamBleLink *link = ble_link_of(peripheral);
    if (link == nil || link.state != 1) {
        return;
    }
    link.pending--;
    if (link.pending <= 0) {
        ble_ready(link);
    }
}

- (void)peripheral:(CBPeripheral *)peripheral didUpdateValueForCharacteristic:(CBCharacteristic *)c error:(NSError *)error
{
    SalamBleLink *link = ble_link_of(peripheral);
    if (link == nil) {
        return;
    }
    NSString *key = ble_key(link, c);
    NSString *op = [@"0|" stringByAppendingString:key];
    NSString *hex = ble_hex(c.value != nil ? c.value : [NSData data]);
    if (ble_answered(op, error)) {
        if (error == nil) {
            ble_values[key] = hex;
        }
        ble_post(142);
        return;
    }
    if (error != nil) {
        return;
    }
    ble_values[key] = hex;
    if (ble_inbox.count >= 256) {
        [ble_inbox removeObjectAtIndex:0];
    }
    [ble_inbox addObject:[@[ link.key, ble_full(c.service.UUID), ble_full(c.UUID), hex ] componentsJoinedByString:BLE_US]];
    if (!ble_posted) {
        ble_posted = 1;
        ble_post(144);
    }
}

- (void)peripheral:(CBPeripheral *)peripheral didWriteValueForCharacteristic:(CBCharacteristic *)c error:(NSError *)error
{
    SalamBleLink *link = ble_link_of(peripheral);
    if (link == nil) {
        return;
    }
    if (ble_answered([@"1|" stringByAppendingString:ble_key(link, c)], error)) {
        ble_post(143);
    }
}

- (void)peripheral:(CBPeripheral *)peripheral didReadRSSI:(NSNumber *)rssi error:(NSError *)error
{
    SalamBleLink *link = ble_link_of(peripheral);
    if (link == nil) {
        return;
    }
    if (error == nil) {
        link.rssi = rssi.intValue;
    }
    ble_post(146);
}

@end

static NSString *ble_op_key(int kind, const char *id, const char *svc, const char *chr)
{
    return [NSString stringWithFormat:@"%d|%@|%@|%@", kind, ble_str(id), ble_str(svc), ble_str(chr)];
}
#endif

int salam_host_ble_supported(void)
{
    __block int r = 0;
#if SALAM_HOST_BLUETOOTH
    run_main_sync(^{
        if (bt_auth_state() == 2) {
            return;
        }
        ble_setup();
        r = g_central.state != CBManagerStateUnsupported ? 1 : 0;
    });
#endif
    return r;
}

int salam_host_ble_scan(const char *filter, int seconds)
{
#if SALAM_HOST_BLUETOOTH
    /* "#company:hex" asks for manufacturer data, "|uuid|uuid|" for services. */
    if (filter != NULL && filter[0] == '#') {
        const char *colon = strchr(filter, ':');
        NSData *prefix = colon != NULL ? ble_bytes(colon + 1) : nil;
        if (prefix == nil) {
            return 0;
        }
        int company = atoi(filter + 1);
        unsigned char id[2] = {(unsigned char)(company & 0xff), (unsigned char)((company >> 8) & 0xff)};
        NSMutableData *maker = [NSMutableData dataWithBytes:id length:2];
        [maker appendData:prefix];
        return bt_start(seconds, nil, maker);
    }
    NSMutableArray<CBUUID *> *services = [NSMutableArray new];
    for (NSString *part in [ble_str(filter) componentsSeparatedByString:@"|"]) {
        if (part.length > 0) {
            [services addObject:[CBUUID UUIDWithString:part]];
        }
    }
    return services.count > 0 ? bt_start(seconds, services, nil) : 0;
#else
    (void)filter;
    (void)seconds;
    return 0;
#endif
}

int salam_host_ble_connect(const char *id)
{
    __block int r = 0;
#if SALAM_HOST_BLUETOOTH
    NSString *key = ble_str(id);
    run_main_sync(^{
        if (bt_auth_state() == 2 || [[NSUUID alloc] initWithUUIDString:key] == nil) {
            return;
        }
        ble_setup();
        SalamBleLink *old = ble_links[key];
        if (old != nil && (old.state == 1 || old.state == 2)) {
            r = 1;
            return;
        }
        SalamBleLink *link = [SalamBleLink new];
        link.key = key;
        link.state = 1;
        link.queue = [NSMutableArray new];
        ble_links[key] = link;
        ble_start(link, 0);
        r = link.state == 1 ? 1 : 0;
    });
#else
    (void)id;
#endif
    return r;
}

int salam_host_ble_disconnect(const char *id)
{
    __block int r = 0;
#if SALAM_HOST_BLUETOOTH
    NSString *key = ble_str(id);
    run_main_sync(^{
        SalamBleLink *link = ble_links[key];
        if (link == nil) {
            return;
        }
        r = link.state == 1 || link.state == 2 ? 1 : 0;
        link.state = 0;
        ble_fail_ops(link);
        if (link.peripheral != nil) {
            [g_central cancelPeripheralConnection:link.peripheral];
        }
        if (r) {
            ble_post(140);
        }
    });
#else
    (void)id;
#endif
    return r;
}

int salam_host_ble_state(const char *id)
{
    __block int r = 0;
#if SALAM_HOST_BLUETOOTH
    NSString *key = ble_str(id);
    run_main_sync(^{
        r = ble_links[key].state;
    });
#else
    (void)id;
#endif
    return r;
}

const char *salam_host_ble_services(const char *id)
{
    static char *copy;
    free(copy);
    copy = NULL;
#if SALAM_HOST_BLUETOOTH
    NSString *key = ble_str(id);
    run_main_sync(^{
        SalamBleLink *link = ble_links[key];
        if (link == nil || link.state != 2) {
            return;
        }
        NSMutableArray<NSString *> *records = [NSMutableArray new];
        for (CBService *s in link.peripheral.services) {
            NSString *su = ble_full(s.UUID);
            if (s.characteristics.count == 0) {
                [records addObject:[@[ su, @"", @"0" ] componentsJoinedByString:BLE_US]];
            }
            for (CBCharacteristic *c in s.characteristics) {
                NSString *props = [NSString stringWithFormat:@"%d", (int)(c.properties & 0xff)];
                [records addObject:[@[ su, ble_full(c.UUID), props ] componentsJoinedByString:BLE_US]];
            }
        }
        const char *utf8 = [records componentsJoinedByString:BLE_RS].UTF8String;
        copy = utf8 != NULL ? strdup(utf8) : NULL;
    });
#else
    (void)id;
#endif
    return copy != NULL ? copy : "";
}

int salam_host_ble_read(const char *id, const char *service, const char *characteristic)
{
    __block int r = 0;
#if SALAM_HOST_BLUETOOTH
    NSString *key = ble_str(id);
    NSString *svc = ble_str(service);
    NSString *chr = ble_str(characteristic);
    NSString *op = ble_op_key(0, id, service, characteristic);
    run_main_sync(^{
        SalamBleLink *link = ble_links[key];
        CBCharacteristic *c = ble_find(link, svc, chr);
        if (c == nil) {
            return;
        }
        ble_asked(op);
        [link.peripheral readValueForCharacteristic:c];
        r = 1;
    });
#else
    (void)id;
    (void)service;
    (void)characteristic;
#endif
    return r;
}

int salam_host_ble_write(const char *id, const char *service, const char *characteristic, const char *hex, int response)
{
    __block int r = 0;
#if SALAM_HOST_BLUETOOTH
    NSString *key = ble_str(id);
    NSString *svc = ble_str(service);
    NSString *chr = ble_str(characteristic);
    NSString *op = ble_op_key(1, id, service, characteristic);
    NSData *data = ble_bytes(hex != NULL ? hex : "");
    if (data == nil) {
        return 0;
    }
    run_main_sync(^{
        SalamBleLink *link = ble_links[key];
        CBCharacteristic *c = ble_find(link, svc, chr);
        if (c == nil || link.queue.count >= BLE_QUEUE_MAX) {
            return;
        }
        ble_asked(op);
        [link.queue addObject:@[ c, data, op, @(response ? 1 : 0) ]];
        ble_drain(link);
        r = 1;
    });
#else
    (void)id;
    (void)service;
    (void)characteristic;
    (void)hex;
    (void)response;
#endif
    return r;
}

int salam_host_ble_op_state(const char *id, const char *service, const char *characteristic, int kind)
{
    __block int r = 0;
#if SALAM_HOST_BLUETOOTH
    NSString *op = ble_op_key(kind, id, service, characteristic);
    run_main_sync(^{
        r = ble_ops[op].intValue;
    });
#else
    (void)id;
    (void)service;
    (void)characteristic;
    (void)kind;
#endif
    return r;
}

const char *salam_host_ble_value(const char *id, const char *service, const char *characteristic)
{
    static char *copy;
    free(copy);
    copy = NULL;
#if SALAM_HOST_BLUETOOTH
    NSString *key = [NSString stringWithFormat:@"%@|%@|%@", ble_str(id), ble_str(service), ble_str(characteristic)];
    run_main_sync(^{
        const char *utf8 = ble_values[key].UTF8String;
        copy = utf8 != NULL ? strdup(utf8) : NULL;
    });
#else
    (void)id;
    (void)service;
    (void)characteristic;
#endif
    return copy != NULL ? copy : "";
}

int salam_host_ble_subscribe(const char *id, const char *service, const char *characteristic, int enable)
{
    __block int r = 0;
#if SALAM_HOST_BLUETOOTH
    NSString *key = ble_str(id);
    NSString *svc = ble_str(service);
    NSString *chr = ble_str(characteristic);
    run_main_sync(^{
        SalamBleLink *link = ble_links[key];
        CBCharacteristic *c = ble_find(link, svc, chr);
        if (c == nil || (c.properties & (CBCharacteristicPropertyNotify | CBCharacteristicPropertyIndicate)) == 0) {
            return;
        }
        [link.peripheral setNotifyValue:enable != 0 forCharacteristic:c];
        r = 1;
    });
#else
    (void)id;
    (void)service;
    (void)characteristic;
    (void)enable;
#endif
    return r;
}

const char *salam_host_ble_take(void)
{
    static char *copy;
    free(copy);
    copy = NULL;
#if SALAM_HOST_BLUETOOTH
    run_main_sync(^{
        ble_posted = 0;
        if (ble_inbox.count == 0) {
            return;
        }
        const char *utf8 = [ble_inbox componentsJoinedByString:BLE_RS].UTF8String;
        copy = utf8 != NULL ? strdup(utf8) : NULL;
        [ble_inbox removeAllObjects];
    });
#endif
    return copy != NULL ? copy : "";
}

int salam_host_ble_request_mtu(const char *id, int size)
{
    (void)size;
    __block int r = 0;
#if SALAM_HOST_BLUETOOTH
    NSString *key = ble_str(id);
    run_main_sync(^{
        if (ble_links[key].state == 2) {
            r = 1;
            ble_post(145);
        }
    });
#else
    (void)id;
#endif
    return r;
}

int salam_host_ble_mtu(const char *id)
{
    __block int r = 0;
#if SALAM_HOST_BLUETOOTH
    NSString *key = ble_str(id);
    run_main_sync(^{
        SalamBleLink *link = ble_links[key];
        if (link.state == 2) {
            r = (int)[link.peripheral maximumWriteValueLengthForType:CBCharacteristicWriteWithoutResponse] + 3;
        }
    });
#else
    (void)id;
#endif
    return r;
}

int salam_host_ble_request_rssi(const char *id)
{
    __block int r = 0;
#if SALAM_HOST_BLUETOOTH
    NSString *key = ble_str(id);
    run_main_sync(^{
        SalamBleLink *link = ble_links[key];
        if (link.state == 2) {
            [link.peripheral readRSSI];
            r = 1;
        }
    });
#else
    (void)id;
#endif
    return r;
}

int salam_host_ble_rssi(const char *id)
{
    __block int r = 0;
#if SALAM_HOST_BLUETOOTH
    NSString *key = ble_str(id);
    run_main_sync(^{
        r = ble_links[key].rssi;
    });
#else
    (void)id;
#endif
    return r;
}
