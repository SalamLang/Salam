/* bleserver: GATT server and advertising for device.bleserver
 * (docs/design/DEVICE_APIS.md). iOS does not say that a central connected, so a
 * client counts from its first read, write or subscription and is gone when its
 * last subscription ends, which iOS also reports when the connection drops.
 * Strings returned to Salam are static buffers replaced by the next call of the
 * same function; the Salam side clones them. Event kinds 290 to 299. */

#if SALAM_HOST_BLUETOOTH

#define BLESERVER_US @"\x1f"
#define BLESERVER_RS @"\x1e"
#define BLESERVER_INBOX 4096
#define BLESERVER_QUEUE 256

@interface SalamBleServer : NSObject <CBPeripheralManagerDelegate>
@end

@interface SalamBleClient : NSObject
@property(nonatomic, strong) CBCentral *central;
@property(nonatomic, strong) NSMutableSet<NSString *> *follows;
@end

@implementation SalamBleClient
@end

static CBPeripheralManager *bleserver_manager;
static SalamBleServer *bleserver_delegate;
static NSMutableArray<CBMutableService *> *bleserver_waiting;
static NSMutableDictionary<NSString *, CBMutableCharacteristic *> *bleserver_chars;
static NSMutableDictionary<NSString *, NSData *> *bleserver_values;
static NSMutableArray<NSString *> *bleserver_ids;
static NSMutableDictionary<NSString *, SalamBleClient *> *bleserver_clients;
/* Notifications waiting for room, each @[ characteristic, data, centrals ]. */
static NSMutableArray<NSArray *> *bleserver_notes;
static NSMutableArray<NSString *> *bleserver_inbox;
static CBUUID *bleserver_first;
static NSString *bleserver_name;
static int bleserver_state;
static int bleserver_posted;

static void bleserver_event(void)
{
    ble_post(290);
}

static NSString *bleserver_key(CBCharacteristic *c)
{
    return [NSString stringWithFormat:@"%@|%@", ble_full(c.service.UUID), ble_full(c.UUID)];
}

static void bleserver_tell(NSString *kind, NSString *id, NSString *key, NSString *data)
{
    NSArray<NSString *> *at = [key componentsSeparatedByString:@"|"];
    NSString *svc = at.count == 2 ? at[0] : @"";
    NSString *chr = at.count == 2 ? at[1] : @"";
    [bleserver_inbox addObject:[@[ kind, id, svc, chr, data ] componentsJoinedByString:BLESERVER_US]];
    if (!bleserver_posted) {
        bleserver_posted = 1;
        ble_post(291);
    }
}

static SalamBleClient *bleserver_meet(CBCentral *central)
{
    NSString *id = central.identifier.UUIDString;
    SalamBleClient *c = bleserver_clients[id];
    if (c == nil) {
        c = [SalamBleClient new];
        c.follows = [NSMutableSet new];
        bleserver_clients[id] = c;
        [bleserver_ids addObject:id];
        bleserver_tell(@"c", id, @"", @"");
    }
    c.central = central;
    return c;
}

static void bleserver_leave(NSString *id)
{
    if (bleserver_clients[id] != nil) {
        [bleserver_clients removeObjectForKey:id];
        [bleserver_ids removeObject:id];
        bleserver_tell(@"d", id, @"", @"");
    }
}

static void bleserver_setup(void)
{
    if (bleserver_chars == nil) {
        bleserver_waiting = [NSMutableArray new];
        bleserver_chars = [NSMutableDictionary new];
        bleserver_values = [NSMutableDictionary new];
        bleserver_ids = [NSMutableArray new];
        bleserver_clients = [NSMutableDictionary new];
        bleserver_notes = [NSMutableArray new];
        bleserver_inbox = [NSMutableArray new];
        bleserver_delegate = [SalamBleServer new];
    }
}

static void bleserver_close(int next)
{
    if (bleserver_manager.state == CBManagerStatePoweredOn) {
        [bleserver_manager stopAdvertising];
        [bleserver_manager removeAllServices];
    }
    [bleserver_waiting removeAllObjects];
    [bleserver_chars removeAllObjects];
    [bleserver_notes removeAllObjects];
    for (NSString *id in [bleserver_ids copy]) {
        bleserver_leave(id);
    }
    bleserver_state = next;
}

static void bleserver_next(void)
{
    CBMutableService *s = bleserver_waiting.firstObject;
    if (s != nil) {
        [bleserver_waiting removeObjectAtIndex:0];
        [bleserver_manager addService:s];
        return;
    }
    NSMutableDictionary<NSString *, id> *ad = [NSMutableDictionary new];
    ad[CBAdvertisementDataServiceUUIDsKey] = @[ bleserver_first ];
    if (bleserver_name.length > 0) {
        ad[CBAdvertisementDataLocalNameKey] = bleserver_name;
    }
    [bleserver_manager startAdvertising:ad];
}

/* iOS has a short queue of its own and calls back when it has room again. */
static void bleserver_pump(void)
{
    while (bleserver_notes.count > 0) {
        NSArray *n = bleserver_notes.firstObject;
        if (![bleserver_manager updateValue:n[1] forCharacteristic:n[0] onSubscribedCentrals:n[2]]) {
            return;
        }
        [bleserver_notes removeObjectAtIndex:0];
    }
}

@implementation SalamBleServer

- (void)peripheralManagerDidUpdateState:(CBPeripheralManager *)manager
{
    if (bleserver_state != 1 && bleserver_state != 2) {
        return;
    }
    switch (manager.state) {
    case CBManagerStatePoweredOn:
        if (bleserver_state == 1) {
            bleserver_next();
        }
        return;
    case CBManagerStateUnknown:
    case CBManagerStateResetting:
        return;
    default:
        bleserver_close(manager.state == CBManagerStateUnauthorized ? 3 : 4);
        bleserver_event();
    }
}

- (void)peripheralManager:(CBPeripheralManager *)manager didAddService:(CBService *)service error:(NSError *)error
{
    if (bleserver_state != 1) {
        return;
    }
    if (error != nil) {
        bleserver_close(4);
        bleserver_event();
        return;
    }
    bleserver_next();
}

- (void)peripheralManagerDidStartAdvertising:(CBPeripheralManager *)manager error:(NSError *)error
{
    if (bleserver_state != 1) {
        return;
    }
    if (error != nil) {
        bleserver_close(4);
    } else {
        bleserver_state = 2;
    }
    bleserver_event();
}

- (void)peripheralManager:(CBPeripheralManager *)manager central:(CBCentral *)central didSubscribeToCharacteristic:(CBCharacteristic *)c
{
    SalamBleClient *client = bleserver_meet(central);
    NSString *key = bleserver_key(c);
    if (![client.follows containsObject:key]) {
        [client.follows addObject:key];
        bleserver_tell(@"s", central.identifier.UUIDString, key, @"");
    }
}

- (void)peripheralManager:(CBPeripheralManager *)manager central:(CBCentral *)central didUnsubscribeFromCharacteristic:(CBCharacteristic *)c
{
    NSString *id = central.identifier.UUIDString;
    SalamBleClient *client = bleserver_clients[id];
    NSString *key = bleserver_key(c);
    if (client == nil || ![client.follows containsObject:key]) {
        return;
    }
    [client.follows removeObject:key];
    bleserver_tell(@"u", id, key, @"");
    if (client.follows.count == 0) {
        bleserver_leave(id);
    }
}

- (void)peripheralManager:(CBPeripheralManager *)manager didReceiveReadRequest:(CBATTRequest *)request
{
    bleserver_meet(request.central);
    NSData *value = bleserver_values[bleserver_key(request.characteristic)];
    if (value == nil) {
        value = [NSData data];
    }
    if (request.offset > value.length) {
        [manager respondToRequest:request withResult:CBATTErrorInvalidOffset];
        return;
    }
    request.value = [value subdataWithRange:NSMakeRange(request.offset, value.length - request.offset)];
    [manager respondToRequest:request withResult:CBATTErrorSuccess];
}

/* A long write comes in parts, one request each, and a part that starts at 0 begins a new write. The
 * first request is answered for all, and nothing is delivered when one of them is wrong. */
- (void)peripheralManager:(CBPeripheralManager *)manager didReceiveWriteRequests:(NSArray<CBATTRequest *> *)requests
{
    CBATTRequest *first = requests.firstObject;
    if (first == nil) {
        return;
    }
    if (bleserver_inbox.count >= BLESERVER_INBOX) {
        [manager respondToRequest:first withResult:CBATTErrorInsufficientResources];
        return;
    }
    NSMutableArray<NSString *> *keys = [NSMutableArray new];
    NSMutableArray<NSMutableData *> *parts = [NSMutableArray new];
    for (CBATTRequest *r in requests) {
        NSString *key = bleserver_key(r.characteristic);
        NSData *data = r.value != nil ? r.value : [NSData data];
        NSInteger at = (NSInteger)keys.count - 1;
        while (at >= 0 && ![keys[(NSUInteger)at] isEqualToString:key]) {
            at--;
        }
        if (r.offset == 0) {
            [parts addObject:[data mutableCopy]];
            [keys addObject:key];
            at = (NSInteger)keys.count - 1;
        } else if (at >= 0 && r.offset == parts[(NSUInteger)at].length) {
            [parts[(NSUInteger)at] appendData:data];
        } else {
            [manager respondToRequest:first withResult:CBATTErrorInvalidOffset];
            return;
        }
        if (parts[(NSUInteger)at].length > 512) {
            [manager respondToRequest:first withResult:CBATTErrorInvalidAttributeValueLength];
            return;
        }
    }
    bleserver_meet(first.central);
    for (NSUInteger i = 0; i < keys.count; i++) {
        bleserver_tell(@"w", first.central.identifier.UUIDString, keys[i], ble_hex(parts[i]));
    }
    [manager respondToRequest:first withResult:CBATTErrorSuccess];
}

- (void)peripheralManagerIsReadyToUpdateSubscribers:(CBPeripheralManager *)manager
{
    bleserver_pump();
}

@end

static void bleserver_plan(NSString *plan)
{
    CBMutableService *service = nil;
    NSMutableArray<CBCharacteristic *> *list = nil;
    bleserver_first = nil;
    for (NSString *record in [plan componentsSeparatedByString:BLESERVER_RS]) {
        NSArray<NSString *> *f = [record componentsSeparatedByString:BLESERVER_US];
        if (f.count != 3) {
            continue;
        }
        CBUUID *id = [CBUUID UUIDWithString:f[0]];
        if (service == nil || ![service.UUID isEqual:id]) {
            service = [[CBMutableService alloc] initWithType:id primary:YES];
            list = [NSMutableArray new];
            [bleserver_waiting addObject:service];
            if (bleserver_first == nil) {
                bleserver_first = id;
            }
        }
        int bits = f[2].intValue;
        CBAttributePermissions rights = (bits & CBCharacteristicPropertyRead) ? CBAttributePermissionsReadable : 0;
        if (bits & (CBCharacteristicPropertyWrite | CBCharacteristicPropertyWriteWithoutResponse)) {
            rights |= CBAttributePermissionsWriteable;
        }
        CBMutableCharacteristic *c = [[CBMutableCharacteristic alloc] initWithType:[CBUUID UUIDWithString:f[1]]
                                                                        properties:(CBCharacteristicProperties)bits
                                                                             value:nil
                                                                       permissions:rights];
        [list addObject:c];
        service.characteristics = list;
        bleserver_chars[[NSString stringWithFormat:@"%@|%@", f[0], f[1]]] = c;
    }
}

static const char *bleserver_keep(NSArray<NSString *> *list, char **copy)
{
    const char *utf8 = [list componentsJoinedByString:BLESERVER_RS].UTF8String;
    *copy = utf8 != NULL ? strdup(utf8) : NULL;
    return *copy != NULL ? *copy : "";
}
#endif

int salam_host_bleserver_supported(void)
{
    return salam_host_ble_supported();
}

int salam_host_bleserver_start(const char *plan, const char *name)
{
    __block int r = 0;
#if SALAM_HOST_BLUETOOTH
    NSString *text = ble_str(plan);
    NSString *shown = ble_str(name);
    run_main_sync(^{
        if (bleserver_state == 1 || bleserver_state == 2) {
            return;
        }
        if (bt_auth_state() == 2) {
            bleserver_state = 3;
            return;
        }
        bleserver_setup();
        bleserver_close(1);
        bleserver_name = shown;
        bleserver_plan(text);
        if (bleserver_manager == nil) {
            bleserver_manager = [[CBPeripheralManager alloc] initWithDelegate:bleserver_delegate queue:dispatch_get_main_queue()];
        } else if (bleserver_manager.state == CBManagerStatePoweredOn) {
            bleserver_next();
        } else if (bleserver_manager.state != CBManagerStateUnknown && bleserver_manager.state != CBManagerStateResetting) {
            bleserver_close(4);
            return;
        }
        r = 1;
    });
#else
    (void)plan;
    (void)name;
#endif
    return r;
}

int salam_host_bleserver_stop(void)
{
    __block int r = 0;
#if SALAM_HOST_BLUETOOTH
    run_main_sync(^{
        r = bleserver_state != 0 ? 1 : 0;
        bleserver_close(0);
        if (r) {
            bleserver_event();
        }
    });
#endif
    return r;
}

int salam_host_bleserver_state(void)
{
    __block int r = 0;
#if SALAM_HOST_BLUETOOTH
    run_main_sync(^{
        r = bleserver_state;
    });
#endif
    return r;
}

int salam_host_bleserver_set_value(const char *service, const char *characteristic, const char *data)
{
    int r = 0;
#if SALAM_HOST_BLUETOOTH
    NSString *key = [NSString stringWithFormat:@"%@|%@", ble_str(service), ble_str(characteristic)];
    NSData *value = ble_bytes(data != NULL ? data : "");
    if (value == nil) {
        return 0;
    }
    run_main_sync(^{
        bleserver_setup();
        bleserver_values[key] = value;
    });
    r = 1;
#else
    (void)service;
    (void)characteristic;
    (void)data;
#endif
    return r;
}

int salam_host_bleserver_notify(const char *id, const char *service, const char *characteristic, const char *data)
{
    __block int r = 0;
#if SALAM_HOST_BLUETOOTH
    NSString *who = ble_str(id);
    NSString *key = [NSString stringWithFormat:@"%@|%@", ble_str(service), ble_str(characteristic)];
    NSData *value = ble_bytes(data != NULL ? data : "");
    if (value == nil) {
        return 0;
    }
    run_main_sync(^{
        CBMutableCharacteristic *c = bleserver_chars[key];
        if (bleserver_state != 2 || c == nil || bleserver_notes.count >= BLESERVER_QUEUE) {
            return;
        }
        NSMutableArray<CBCentral *> *to = [NSMutableArray new];
        for (NSString *k in bleserver_ids) {
            SalamBleClient *client = bleserver_clients[k];
            if ((who.length == 0 || [who isEqualToString:k]) && [client.follows containsObject:key]) {
                if (value.length > client.central.maximumUpdateValueLength) {
                    return;
                }
                [to addObject:client.central];
            }
        }
        if (to.count == 0) {
            return;
        }
        [bleserver_notes addObject:@[ c, value, to ]];
        bleserver_pump();
        r = 1;
    });
#else
    (void)id;
    (void)service;
    (void)characteristic;
    (void)data;
#endif
    return r;
}

const char *salam_host_bleserver_clients(void)
{
    static _Thread_local char *copy;
    free(copy);
    copy = NULL;
#if SALAM_HOST_BLUETOOTH
    /* The block runs on the main thread, which has a copy of its own. */
    char **mine = &copy;
    run_main_sync(^{
        bleserver_keep(bleserver_ids, mine);
    });
#endif
    return copy != NULL ? copy : "";
}

const char *salam_host_bleserver_subscribers(const char *service, const char *characteristic)
{
    static _Thread_local char *copy;
    free(copy);
    copy = NULL;
#if SALAM_HOST_BLUETOOTH
    NSString *key = [NSString stringWithFormat:@"%@|%@", ble_str(service), ble_str(characteristic)];
    char **mine = &copy;
    run_main_sync(^{
        NSMutableArray<NSString *> *list = [NSMutableArray new];
        for (NSString *k in bleserver_ids) {
            if ([bleserver_clients[k].follows containsObject:key]) {
                [list addObject:k];
            }
        }
        bleserver_keep(list, mine);
    });
#else
    (void)service;
    (void)characteristic;
#endif
    return copy != NULL ? copy : "";
}

int salam_host_bleserver_mtu(const char *id)
{
    __block int r = 0;
#if SALAM_HOST_BLUETOOTH
    NSString *who = ble_str(id);
    run_main_sync(^{
        SalamBleClient *client = bleserver_clients[who];
        r = client != nil ? (int)client.central.maximumUpdateValueLength + 3 : 0;
    });
#else
    (void)id;
#endif
    return r;
}

/* iOS has no call to drop a central. */
int salam_host_bleserver_disconnect(const char *id)
{
    (void)id;
    return 0;
}

const char *salam_host_bleserver_take(void)
{
    static _Thread_local char *copy;
    free(copy);
    copy = NULL;
#if SALAM_HOST_BLUETOOTH
    char **mine = &copy;
    run_main_sync(^{
        bleserver_posted = 0;
        if (bleserver_inbox.count > 0) {
            bleserver_keep(bleserver_inbox, mine);
            [bleserver_inbox removeAllObjects];
        }
    });
#endif
    return copy != NULL ? copy : "";
}
