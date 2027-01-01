/* bluetooth: the radio, its permission and the scan. device.ble in feature_ble.m
 * uses the same central manager and device.bleserver in feature_bleserver.m its
 * helpers, so they are always built together.
 * CoreBluetooth is linked only when the app uses it (SALAM_HOST_BLUETOOTH). */

#include "salam_host_ios.h"

#if SALAM_HOST_BLUETOOTH
@interface SalamBluetooth : NSObject <CBCentralManagerDelegate>
@end

static CBCentralManager *g_central;
static SalamBluetooth *g_bt;
static NSMutableArray<NSString *> *g_bt_ids;
static NSMutableDictionary<NSString *, NSString *> *g_bt_records;
static int g_bt_scanning;
static int g_bt_wanted;
static int g_bt_round;
static NSArray<CBUUID *> *g_bt_filter;
/* The company id, little endian, and the first bytes of its data. */
static NSData *g_bt_maker;
static void ble_radio_changed(void);

static void bt_end(void)
{
    if (g_bt_scanning && g_central.state == CBManagerStatePoweredOn) {
        [g_central stopScan];
    }
    g_bt_scanning = 0;
    g_bt_wanted = 0;
    g_bt_round++;
    salam_host_post(SALAM_EV_DEVICE, 7, 0, 0, 0, 0, NULL);
}

static void bt_begin(void)
{
    int round = ++g_bt_round;
    g_bt_scanning = 1;
    /* A later packet may be the first one with the data, so ask for repeats. */
    NSDictionary *options = g_bt_maker != nil ? @{CBCentralManagerScanOptionAllowDuplicatesKey : @YES} : nil;
    [g_central scanForPeripheralsWithServices:g_bt_filter options:options];
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(g_bt_wanted * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        if (round == g_bt_round) {
            bt_end();
        }
    });
}

static void bt_open(void)
{
    if (g_central == nil) {
        g_bt = [SalamBluetooth new];
        g_bt_ids = [NSMutableArray new];
        g_bt_records = [NSMutableDictionary new];
        g_central = [[CBCentralManager alloc] initWithDelegate:g_bt queue:dispatch_get_main_queue()];
    }
}

@implementation SalamBluetooth

- (void)centralManagerDidUpdateState:(CBCentralManager *)central
{
    if (central.state == CBManagerStatePoweredOn) {
        if (g_bt_wanted > 0 && !g_bt_scanning) {
            bt_begin();
        }
    } else if (central.state != CBManagerStateUnknown && central.state != CBManagerStateResetting && (g_bt_wanted > 0 || g_bt_scanning)) {
        bt_end();
    }
    ble_radio_changed();
    salam_host_post(SALAM_EV_DEVICE, 1, 0, 0, 0, 0, NULL);
}

- (void)centralManager:(CBCentralManager *)central didDiscoverPeripheral:(CBPeripheral *)peripheral advertisementData:(NSDictionary<NSString *, id> *)advertisement RSSI:(NSNumber *)rssi
{
    NSString *key = peripheral.identifier.UUIDString;
    if (g_bt_maker != nil && g_bt_records[key] == nil) {
        NSData *data = advertisement[CBAdvertisementDataManufacturerDataKey];
        if (data.length < g_bt_maker.length || memcmp(data.bytes, g_bt_maker.bytes, g_bt_maker.length) != 0) {
            return;
        }
    }
    NSString *name = advertisement[CBAdvertisementDataLocalNameKey];
    if (name == nil) {
        name = peripheral.name != nil ? peripheral.name : @"";
    }
    name = [[name stringByReplacingOccurrencesOfString:@"\x1e" withString:@" "] stringByReplacingOccurrencesOfString:@"\x1f" withString:@" "];
    if (g_bt_records[key] == nil) {
        if (g_bt_ids.count >= 200) {
            return;
        }
        [g_bt_ids addObject:key];
    }
    int signal = rssi.intValue == 127 ? 0 : rssi.intValue;
    NSString *record = [NSString stringWithFormat:@"%@\x1f%@\x1f%d\x1f" "0", key, name, signal];
    if (g_bt_maker != nil && [record isEqualToString:g_bt_records[key]]) {
        return;
    }
    g_bt_records[key] = record;
    salam_host_post(SALAM_EV_DEVICE, 7, 0, 0, 0, 0, NULL);
}

@end

static int bt_auth_state(void)
{
    if (@available(iOS 13.1, *)) {
        switch (CBManager.authorization) {
        case CBManagerAuthorizationNotDetermined:
            return 0;
        case CBManagerAuthorizationAllowedAlways:
            return 1;
        default:
            return 2;
        }
    }
#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Wdeprecated-declarations"
    switch (CBPeripheralManager.authorizationStatus) {
    case CBPeripheralManagerAuthorizationStatusDenied:
    case CBPeripheralManagerAuthorizationStatusRestricted:
        return 2;
    case CBPeripheralManagerAuthorizationStatusNotDetermined:
        if (@available(iOS 13.0, *)) {
            return 0;
        }
        return 1;
    default:
        return 1;
    }
#pragma clang diagnostic pop
}
#endif

int salam_host_bt_state(void)
{
    __block int r = 0;
#if SALAM_HOST_BLUETOOTH
    run_main_sync(^{
        if (bt_auth_state() != 1) {
            return;
        }
        bt_open();
        switch (g_central.state) {
        case CBManagerStateUnsupported:
            r = 1;
            break;
        case CBManagerStatePoweredOff:
            r = 2;
            break;
        case CBManagerStatePoweredOn:
            r = 3;
            break;
        default:
            break;
        }
    });
#endif
    return r;
}

#if SALAM_HOST_BLUETOOTH
static int bt_start(int seconds, NSArray<CBUUID *> *services, NSData *maker)
{
    __block int r = 0;
    run_main_sync(^{
        if (bt_auth_state() == 2) {
            return;
        }
        bt_open();
        if (g_bt_scanning) {
            bt_end();
        }
        [g_bt_ids removeAllObjects];
        [g_bt_records removeAllObjects];
        g_bt_filter = services;
        g_bt_maker = maker;
        g_bt_wanted = seconds;
        if (g_central.state == CBManagerStatePoweredOn) {
            bt_begin();
            r = 1;
        } else if (g_central.state == CBManagerStateUnknown || g_central.state == CBManagerStateResetting) {
            r = 1;
        } else {
            g_bt_wanted = 0;
        }
    });
    return r;
}
#endif

int salam_host_bt_scan(int seconds)
{
#if SALAM_HOST_BLUETOOTH
    return bt_start(seconds, nil, nil);
#else
    (void)seconds;
    return 0;
#endif
}

int salam_host_bt_stop(void)
{
    __block int r = 0;
#if SALAM_HOST_BLUETOOTH
    run_main_sync(^{
        if (g_bt_scanning || g_bt_wanted > 0) {
            bt_end();
            r = 1;
        }
    });
#endif
    return r;
}

int salam_host_bt_scanning(void)
{
    __block int r = 0;
#if SALAM_HOST_BLUETOOTH
    run_main_sync(^{
        r = g_bt_scanning || g_bt_wanted > 0 ? 1 : 0;
    });
#endif
    return r;
}

const char *salam_host_bt_devices(void)
{
    static char *copy;
    free(copy);
    copy = NULL;
#if SALAM_HOST_BLUETOOTH
    run_main_sync(^{
        NSMutableArray<NSString *> *records = [NSMutableArray new];
        for (NSString *key in g_bt_ids) {
            [records addObject:g_bt_records[key]];
        }
        const char *utf8 = [records componentsJoinedByString:@"\x1e"].UTF8String;
        copy = utf8 != NULL ? strdup(utf8) : NULL;
    });
#endif
    return copy != NULL ? copy : "";
}

int salam_ios_bluetooth_perm(int ask)
{
#if SALAM_HOST_BLUETOOTH
    if (ask) {
        dispatch_async(dispatch_get_main_queue(), ^{
            bt_open();
        });
        return 0;
    }
    return bt_auth_state();
#else
    (void)ask;
    return -1;
#endif
}

#include "feature_ble.m"
#include "feature_bleserver.m"
