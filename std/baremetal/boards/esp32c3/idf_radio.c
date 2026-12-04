/*
 * Salam hardware hooks on top of ESP-IDF (v5.x) for the ESP32-C3.
 *
 * The Wi-Fi and Bluetooth radios need Espressif's closed firmware and its
 * operating system layer, so Salam does not drive them directly. A Salam
 * program built as an object is linked into an ESP-IDF component and this
 * file supplies the salam_rt_wifi_* and salam_rt_ble_* hooks that hw.wifi and
 * hw.ble call, using esp_wifi, esp_netif, esp_event, nvs_flash, lwip sockets
 * and the NimBLE host.
 *
 * Not run on a device: it is compile-checked against stub headers by
 * tools/bash/idf-radio-check.sh. Expect to fix details on first contact with
 * real hardware.
 *
 * Needed menuconfig options: CONFIG_BT_ENABLED, CONFIG_BT_NIMBLE_ENABLED and
 * the default Wi-Fi settings. Bluetooth services must be added before the
 * first Advertise, Scan or Connect call, because NimBLE freezes its GATT
 * table when the host starts.
 */

#include <stdint.h>
#include <stdbool.h>
#include <stddef.h>
#include <string.h>

#include "esp_err.h"
#include "esp_event.h"
#include "esp_netif.h"
#include "esp_timer.h"
#include "esp_wifi.h"
#include "freertos/FreeRTOS.h"
#include "freertos/task.h"
#include "lwip/netdb.h"
#include "lwip/sockets.h"
#include "nvs_flash.h"

#include "host/ble_hs.h"
#include "nimble/nimble_port.h"
#include "nimble/nimble_port_freertos.h"
#include "services/gap/ble_svc_gap.h"
#include "services/gatt/ble_svc_gatt.h"

#ifndef SALAM_IDF_NO_BOARD_HOOKS
#include "driver/gpio.h"
#endif

#define WIFI_MAX_SCAN 32
#define WIFI_MAX_SOCKETS 4
#define SOCK_TX_SIZE 1024

#define BLE_MAX_SCAN 32
#define BLE_MAX_SERVICES 4
#define BLE_MAX_CHARS 12
#define BLE_MAX_VALUE 512
#define BLE_MAX_EVENTS 8

enum { LINK_DOWN = 0, LINK_CONNECTING = 1, LINK_UP = 2, LINK_FAILED = 3 };

static volatile int wifi_link = LINK_DOWN;
static bool wifi_ready;
static bool ap_netif_made;
static esp_netif_t *sta_netif;
static esp_netif_ip_info_t sta_ip;
static wifi_ap_record_t scan_list[WIFI_MAX_SCAN];
static uint16_t scan_count;

typedef struct {
    int fd;
    uint8_t tx[SOCK_TX_SIZE];
    int tx_len;
} wifi_socket_t;

static wifi_socket_t sockets[WIFI_MAX_SOCKETS];
static bool sockets_ready;

static void wifi_event(void *arg, esp_event_base_t base, int32_t id, void *data)
{
    (void)arg;
    if (base == WIFI_EVENT && id == WIFI_EVENT_STA_DISCONNECTED) {
        wifi_link = (wifi_link == LINK_CONNECTING) ? LINK_FAILED : LINK_DOWN;
    } else if (base == IP_EVENT && id == IP_EVENT_STA_GOT_IP) {
        ip_event_got_ip_t *got = (ip_event_got_ip_t *)data;
        sta_ip = got->ip_info;
        wifi_link = LINK_UP;
    }
}

int salam_rt_wifi_init(void)
{
    if (wifi_ready) {
        return 0;
    }
    esp_err_t err = nvs_flash_init();
    if (err == ESP_ERR_NVS_NO_FREE_PAGES || err == ESP_ERR_NVS_NEW_VERSION_FOUND) {
        if (nvs_flash_erase() != ESP_OK) {
            return -1;
        }
        err = nvs_flash_init();
    }
    if (err != ESP_OK) {
        return -1;
    }
    if (esp_netif_init() != ESP_OK) {
        return -1;
    }
    err = esp_event_loop_create_default();
    if (err != ESP_OK && err != ESP_ERR_INVALID_STATE) {
        return -1;
    }
    sta_netif = esp_netif_create_default_wifi_sta();
    wifi_init_config_t cfg = WIFI_INIT_CONFIG_DEFAULT();
    if (esp_wifi_init(&cfg) != ESP_OK) {
        return -1;
    }
    esp_event_handler_instance_t instance;
    if (esp_event_handler_instance_register(WIFI_EVENT, ESP_EVENT_ANY_ID, wifi_event, NULL,
                                            &instance) != ESP_OK ||
        esp_event_handler_instance_register(IP_EVENT, IP_EVENT_STA_GOT_IP, wifi_event, NULL,
                                            &instance) != ESP_OK) {
        return -1;
    }
    if (esp_wifi_set_mode(WIFI_MODE_STA) != ESP_OK || esp_wifi_start() != ESP_OK) {
        return -1;
    }
    wifi_ready = true;
    return 0;
}

int salam_rt_wifi_scan(void)
{
    if (!wifi_ready) {
        return -1;
    }
    if (esp_wifi_scan_start(NULL, true) != ESP_OK) {
        return -1;
    }
    uint16_t number = WIFI_MAX_SCAN;
    if (esp_wifi_scan_get_ap_records(&number, scan_list) != ESP_OK) {
        return -1;
    }
    scan_count = number;
    return (int)number;
}

static int auth_code(wifi_auth_mode_t mode)
{
    switch (mode) {
    case WIFI_AUTH_OPEN:
        return 0;
    case WIFI_AUTH_WEP:
        return 1;
    case WIFI_AUTH_WPA_PSK:
        return 2;
    case WIFI_AUTH_WPA3_PSK:
    case WIFI_AUTH_WPA2_WPA3_PSK:
        return 4;
    default:
        return 3;
    }
}

int salam_rt_wifi_scan_field(int index, int field, int pos)
{
    if (index < 0 || index >= (int)scan_count) {
        return -1;
    }
    const wifi_ap_record_t *ap = &scan_list[index];
    switch (field) {
    case 0:
        if (pos < 0 || pos >= (int)strlen((const char *)ap->ssid)) {
            return -1;
        }
        return ap->ssid[pos];
    case 1:
        return (pos >= 0 && pos < 6) ? ap->bssid[pos] : -1;
    case 2:
        return ap->rssi;
    case 3:
        return ap->primary;
    case 4:
        return auth_code(ap->authmode);
    default:
        return -1;
    }
}

int salam_rt_wifi_connect(const char *ssid, const char *password)
{
    if (!wifi_ready || !ssid || !password) {
        return -1;
    }
    wifi_config_t cfg;
    memset(&cfg, 0, sizeof(cfg));
    strncpy((char *)cfg.sta.ssid, ssid, sizeof(cfg.sta.ssid) - 1);
    strncpy((char *)cfg.sta.password, password, sizeof(cfg.sta.password) - 1);
    cfg.sta.threshold.authmode = password[0] ? WIFI_AUTH_WPA_PSK : WIFI_AUTH_OPEN;
    esp_wifi_disconnect();
    if (esp_wifi_set_config(WIFI_IF_STA, &cfg) != ESP_OK) {
        return -1;
    }
    wifi_link = LINK_CONNECTING;
    if (esp_wifi_connect() != ESP_OK) {
        wifi_link = LINK_FAILED;
        return -1;
    }
    return 0;
}

int salam_rt_wifi_disconnect(void)
{
    if (!wifi_ready) {
        return -1;
    }
    wifi_link = LINK_DOWN;
    return esp_wifi_disconnect() == ESP_OK ? 0 : -1;
}

int salam_rt_wifi_state(void)
{
    return wifi_ready ? wifi_link : -1;
}

int salam_rt_wifi_info(int field, int pos)
{
    if (!wifi_ready) {
        return -1;
    }
    if (field == 0) {
        return (pos >= 0 && pos < 4) ? (int)((sta_ip.ip.addr >> (8 * pos)) & 255u) : -1;
    }
    if (field == 1) {
        wifi_ap_record_t ap;
        return esp_wifi_sta_get_ap_info(&ap) == ESP_OK ? ap.rssi : 0;
    }
    if (field == 2) {
        uint8_t mac[6];
        if (pos < 0 || pos >= 6 || esp_wifi_get_mac(WIFI_IF_STA, mac) != ESP_OK) {
            return -1;
        }
        return mac[pos];
    }
    return -1;
}

int salam_rt_wifi_ap_start(const char *ssid, const char *password, int channel)
{
    if (!wifi_ready || !ssid || !password) {
        return -1;
    }
    if (!ap_netif_made) {
        esp_netif_create_default_wifi_ap();
        ap_netif_made = true;
    }
    wifi_config_t cfg;
    memset(&cfg, 0, sizeof(cfg));
    strncpy((char *)cfg.ap.ssid, ssid, sizeof(cfg.ap.ssid));
    strncpy((char *)cfg.ap.password, password, sizeof(cfg.ap.password) - 1);
    cfg.ap.ssid_len = (uint8_t)strlen(ssid);
    cfg.ap.channel = (uint8_t)channel;
    cfg.ap.max_connection = 4;
    cfg.ap.authmode = password[0] ? WIFI_AUTH_WPA2_PSK : WIFI_AUTH_OPEN;
    if (esp_wifi_set_mode(WIFI_MODE_APSTA) != ESP_OK) {
        return -1;
    }
    return esp_wifi_set_config(WIFI_IF_AP, &cfg) == ESP_OK ? 0 : -1;
}

static wifi_socket_t *socket_at(int id)
{
    if (!sockets_ready) {
        for (int i = 0; i < WIFI_MAX_SOCKETS; i++) {
            sockets[i].fd = -1;
        }
        sockets_ready = true;
    }
    if (id < 0 || id >= WIFI_MAX_SOCKETS || sockets[id].fd < 0) {
        return NULL;
    }
    return &sockets[id];
}

int salam_rt_wifi_tcp_open(const char *host, int port)
{
    socket_at(-1);
    int slot = -1;
    for (int i = 0; i < WIFI_MAX_SOCKETS; i++) {
        if (sockets[i].fd < 0) {
            slot = i;
            break;
        }
    }
    if (slot < 0 || !host) {
        return -1;
    }
    char service[8];
    int n = 0;
    char digits[8];
    int p = port;
    do {
        digits[n++] = (char)('0' + p % 10);
        p /= 10;
    } while (p > 0 && n < 7);
    for (int i = 0; i < n; i++) {
        service[i] = digits[n - 1 - i];
    }
    service[n] = 0;
    struct addrinfo hints;
    memset(&hints, 0, sizeof(hints));
    hints.ai_family = AF_INET;
    hints.ai_socktype = SOCK_STREAM;
    struct addrinfo *res = NULL;
    if (getaddrinfo(host, service, &hints, &res) != 0 || !res) {
        return -1;
    }
    int fd = socket(res->ai_family, res->ai_socktype, 0);
    if (fd < 0) {
        freeaddrinfo(res);
        return -1;
    }
    if (connect(fd, res->ai_addr, res->ai_addrlen) != 0) {
        close(fd);
        freeaddrinfo(res);
        return -1;
    }
    freeaddrinfo(res);
    sockets[slot].fd = fd;
    sockets[slot].tx_len = 0;
    return slot;
}

int salam_rt_wifi_tcp_flush(int sock)
{
    wifi_socket_t *s = socket_at(sock);
    if (!s) {
        return -1;
    }
    int sent = 0;
    while (sent < s->tx_len) {
        int w = send(s->fd, s->tx + sent, s->tx_len - sent, 0);
        if (w <= 0) {
            s->tx_len = 0;
            return -1;
        }
        sent += w;
    }
    s->tx_len = 0;
    return 0;
}

int salam_rt_wifi_tcp_write(int sock, int value)
{
    wifi_socket_t *s = socket_at(sock);
    if (!s) {
        return -1;
    }
    if (s->tx_len >= SOCK_TX_SIZE && salam_rt_wifi_tcp_flush(sock) < 0) {
        return -1;
    }
    s->tx[s->tx_len++] = (uint8_t)value;
    return 0;
}

int salam_rt_wifi_tcp_read(int sock, int timeout_ms)
{
    wifi_socket_t *s = socket_at(sock);
    if (!s) {
        return -2;
    }
    fd_set readable;
    FD_ZERO(&readable);
    FD_SET(s->fd, &readable);
    struct timeval tv;
    tv.tv_sec = timeout_ms / 1000;
    tv.tv_usec = (timeout_ms % 1000) * 1000;
    int ready = select(s->fd + 1, &readable, NULL, NULL, &tv);
    if (ready < 0) {
        return -2;
    }
    if (ready == 0) {
        return -1;
    }
    uint8_t byte;
    int got = recv(s->fd, &byte, 1, 0);
    if (got == 1) {
        return byte;
    }
    return -2;
}

int salam_rt_wifi_tcp_close(int sock)
{
    wifi_socket_t *s = socket_at(sock);
    if (!s) {
        return -1;
    }
    close(s->fd);
    s->fd = -1;
    s->tx_len = 0;
    return 0;
}

typedef struct {
    ble_uuid_any_t uuid;
    uint16_t val_handle;
    uint8_t props;
    uint8_t service;
    uint8_t value[BLE_MAX_VALUE];
    uint16_t length;
} ble_char_t;

typedef struct {
    ble_uuid_any_t uuid;
} ble_service_t;

typedef struct {
    int handle;
    uint16_t length;
    uint8_t data[BLE_MAX_VALUE];
} ble_event_t;

typedef struct {
    char name[30];
    ble_addr_t addr;
    int8_t rssi;
} ble_seen_t;

static bool ble_ready;
static bool ble_started;
static bool ble_synced;
static bool ble_advertising;
static char ble_name[30];
static ble_service_t services[BLE_MAX_SERVICES];
static int service_count;
static ble_char_t chars[BLE_MAX_CHARS];
static int char_count;
static struct ble_gatt_svc_def svc_defs[BLE_MAX_SERVICES + 1];
static struct ble_gatt_chr_def chr_defs[BLE_MAX_SERVICES][BLE_MAX_CHARS + 1];
static ble_event_t events[BLE_MAX_EVENTS];
static int event_head;
static int event_count;
static ble_seen_t seen[BLE_MAX_SCAN];
static int seen_count;
static volatile int scan_done;
static volatile int link_state;
static bool central_attempt;
static uint16_t conn_handle;
static int client_conn = -1;
static uint8_t read_buf[BLE_MAX_VALUE];
static int read_len;
static uint8_t tx_buf[BLE_MAX_VALUE];
static int tx_len;
static volatile int gatt_done;
static volatile int gatt_status;
static uint16_t found_handle;

static int hex_value(char c)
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

static bool parse_uuid(const char *text, ble_uuid_any_t *out)
{
    size_t n = strlen(text);
    uint32_t value = 0;
    if (n == 4 || n == 8) {
        for (size_t i = 0; i < n; i++) {
            int h = hex_value(text[i]);
            if (h < 0) {
                return false;
            }
            value = (value << 4) | (uint32_t)h;
        }
        if (n == 4) {
            out->u16.u.type = BLE_UUID_TYPE_16;
            out->u16.value = (uint16_t)value;
        } else {
            out->u32.u.type = BLE_UUID_TYPE_32;
            out->u32.value = value;
        }
        return true;
    }
    if (n != 36) {
        return false;
    }
    int pos = 15;
    for (size_t i = 0; i < n;) {
        if (i == 8 || i == 13 || i == 18 || i == 23) {
            if (text[i] != '-') {
                return false;
            }
            i++;
            continue;
        }
        int hi = hex_value(text[i]);
        int lo = hex_value(text[i + 1]);
        if (hi < 0 || lo < 0 || pos < 0) {
            return false;
        }
        out->u128.value[pos--] = (uint8_t)((hi << 4) | lo);
        i += 2;
    }
    out->u128.u.type = BLE_UUID_TYPE_128;
    return true;
}

static bool parse_address(const char *text, ble_addr_t *out)
{
    if (strlen(text) != 17) {
        return false;
    }
    for (int i = 0; i < 6; i++) {
        int hi = hex_value(text[i * 3]);
        int lo = hex_value(text[i * 3 + 1]);
        if (hi < 0 || lo < 0) {
            return false;
        }
        out->val[5 - i] = (uint8_t)((hi << 4) | lo);
    }
    out->type = BLE_ADDR_PUBLIC;
    return true;
}

static void wait_ms(int ms)
{
    vTaskDelay(pdMS_TO_TICKS(ms));
}

static bool wait_flag(volatile int *flag, int timeout_ms)
{
    int waited = 0;
    while (!*flag && waited < timeout_ms) {
        wait_ms(10);
        waited += 10;
    }
    return *flag != 0;
}

static void push_event(int handle, const uint8_t *data, uint16_t length)
{
    if (event_count >= BLE_MAX_EVENTS) {
        return;
    }
    ble_event_t *e = &events[(event_head + event_count) % BLE_MAX_EVENTS];
    e->handle = handle;
    e->length = length;
    memcpy(e->data, data, length);
    event_count++;
}

static int gatt_access(uint16_t conn, uint16_t attr, struct ble_gatt_access_ctxt *ctxt, void *arg)
{
    (void)conn;
    (void)attr;
    int index = (int)(intptr_t)arg;
    ble_char_t *c = &chars[index];
    if (ctxt->op == BLE_GATT_ACCESS_OP_READ_CHR) {
        return os_mbuf_append(ctxt->om, c->value, c->length) == 0 ? 0 : BLE_ATT_ERR_INSUFFICIENT_RES;
    }
    if (ctxt->op == BLE_GATT_ACCESS_OP_WRITE_CHR) {
        uint16_t got = 0;
        uint8_t tmp[BLE_MAX_VALUE];
        if (ble_hs_mbuf_to_flat(ctxt->om, tmp, sizeof(tmp), &got) != 0) {
            return BLE_ATT_ERR_UNLIKELY;
        }
        memcpy(c->value, tmp, got);
        c->length = got;
        push_event(index, tmp, got);
        return 0;
    }
    return BLE_ATT_ERR_UNLIKELY;
}

static int gap_event(struct ble_gap_event *event, void *arg)
{
    (void)arg;
    switch (event->type) {
    case BLE_GAP_EVENT_CONNECT:
        if (central_attempt) {
            central_attempt = false;
            if (event->connect.status == 0) {
                conn_handle = event->connect.conn_handle;
                link_state = 1;
            } else {
                link_state = -1;
            }
        } else if (event->connect.status == 0) {
            client_conn = event->connect.conn_handle;
            ble_advertising = false;
        }
        break;
    case BLE_GAP_EVENT_DISCONNECT:
        if (link_state == 1 && event->disconnect.conn.conn_handle == conn_handle) {
            link_state = -2;
        } else if (event->disconnect.conn.conn_handle == client_conn) {
            client_conn = -1;
        }
        break;
    case BLE_GAP_EVENT_DISC: {
        struct ble_hs_adv_fields fields;
        if (seen_count >= BLE_MAX_SCAN) {
            break;
        }
        for (int i = 0; i < seen_count; i++) {
            if (memcmp(seen[i].addr.val, event->disc.addr.val, 6) == 0) {
                return 0;
            }
        }
        ble_seen_t *d = &seen[seen_count];
        memset(d, 0, sizeof(*d));
        d->addr = event->disc.addr;
        d->rssi = event->disc.rssi;
        if (ble_hs_adv_parse_fields(&fields, event->disc.data, event->disc.length_data) == 0 &&
            fields.name != NULL) {
            int n = fields.name_len < (int)sizeof(d->name) - 1 ? fields.name_len : (int)sizeof(d->name) - 1;
            memcpy(d->name, fields.name, (size_t)n);
        }
        seen_count++;
        break;
    }
    case BLE_GAP_EVENT_DISC_COMPLETE:
        scan_done = 1;
        break;
    default:
        break;
    }
    return 0;
}

static void on_sync(void)
{
    ble_synced = true;
}

static void host_task(void *param)
{
    (void)param;
    nimble_port_run();
    nimble_port_freertos_deinit();
}

static int build_gatt(void)
{
    memset(svc_defs, 0, sizeof(svc_defs));
    memset(chr_defs, 0, sizeof(chr_defs));
    int used = 0;
    for (int s = 0; s < service_count; s++) {
        int n = 0;
        for (int c = 0; c < char_count; c++) {
            if (chars[c].service != s) {
                continue;
            }
            chr_defs[s][n].uuid = &chars[c].uuid.u;
            chr_defs[s][n].access_cb = gatt_access;
            chr_defs[s][n].arg = (void *)(intptr_t)c;
            chr_defs[s][n].val_handle = &chars[c].val_handle;
            chr_defs[s][n].flags = 0;
            if (chars[c].props & 1) {
                chr_defs[s][n].flags |= BLE_GATT_CHR_F_READ;
            }
            if (chars[c].props & 2) {
                chr_defs[s][n].flags |= BLE_GATT_CHR_F_WRITE;
            }
            if (chars[c].props & 4) {
                chr_defs[s][n].flags |= BLE_GATT_CHR_F_NOTIFY;
            }
            n++;
        }
        svc_defs[used].type = BLE_GATT_SVC_TYPE_PRIMARY;
        svc_defs[used].uuid = &services[s].uuid.u;
        svc_defs[used].characteristics = chr_defs[s];
        used++;
    }
    if (ble_gatts_count_cfg(svc_defs) != 0) {
        return -1;
    }
    return ble_gatts_add_svcs(svc_defs) == 0 ? 0 : -1;
}

static int ble_start(void)
{
    if (!ble_ready) {
        return -1;
    }
    if (ble_started) {
        return ble_synced ? 0 : -1;
    }
    ble_hs_cfg.sync_cb = on_sync;
    ble_svc_gap_init();
    ble_svc_gatt_init();
    if (build_gatt() != 0) {
        return -1;
    }
    ble_svc_gap_device_name_set(ble_name);
    nimble_port_freertos_init(host_task);
    ble_started = true;
    int waited = 0;
    while (!ble_synced && waited < 5000) {
        wait_ms(10);
        waited += 10;
    }
    return ble_synced ? 0 : -1;
}

int salam_rt_ble_init(const char *name)
{
    if (!name) {
        return -1;
    }
    if (ble_ready) {
        return 0;
    }
    esp_err_t err = nvs_flash_init();
    if (err == ESP_ERR_NVS_NO_FREE_PAGES || err == ESP_ERR_NVS_NEW_VERSION_FOUND) {
        if (nvs_flash_erase() != ESP_OK) {
            return -1;
        }
        err = nvs_flash_init();
    }
    if (err != ESP_OK || nimble_port_init() != ESP_OK) {
        return -1;
    }
    strncpy(ble_name, name, sizeof(ble_name) - 1);
    ble_ready = true;
    return 0;
}

int salam_rt_ble_advertise(int enable)
{
    if (enable < 0) {
        return ble_advertising ? 1 : 0;
    }
    if (ble_start() != 0) {
        return -1;
    }
    if (!enable) {
        if (ble_advertising) {
            ble_gap_adv_stop();
            ble_advertising = false;
        }
        return 0;
    }
    struct ble_hs_adv_fields fields;
    memset(&fields, 0, sizeof(fields));
    fields.flags = BLE_HS_ADV_F_DISC_GEN | BLE_HS_ADV_F_BREDR_UNSUP;
    fields.name = (uint8_t *)ble_name;
    fields.name_len = (uint8_t)strlen(ble_name);
    fields.name_is_complete = 1;
    if (ble_gap_adv_set_fields(&fields) != 0) {
        return -1;
    }
    struct ble_gap_adv_params params;
    memset(&params, 0, sizeof(params));
    params.conn_mode = BLE_GAP_CONN_MODE_UND;
    params.disc_mode = BLE_GAP_DISC_MODE_GEN;
    if (ble_gap_adv_start(BLE_OWN_ADDR_PUBLIC, NULL, BLE_HS_FOREVER, &params, gap_event, NULL) != 0) {
        return -1;
    }
    ble_advertising = true;
    return 0;
}

int salam_rt_ble_scan(int timeout_ms)
{
    if (ble_start() != 0) {
        return -1;
    }
    seen_count = 0;
    scan_done = 0;
    struct ble_gap_disc_params params;
    memset(&params, 0, sizeof(params));
    params.filter_duplicates = 1;
    params.passive = 1;
    if (ble_gap_disc(BLE_OWN_ADDR_PUBLIC, timeout_ms, &params, gap_event, NULL) != 0) {
        return -1;
    }
    wait_flag(&scan_done, timeout_ms + 1000);
    return seen_count;
}

int salam_rt_ble_scan_field(int index, int field, int pos)
{
    if (index < 0 || index >= seen_count) {
        return -1;
    }
    const ble_seen_t *d = &seen[index];
    if (field == 0) {
        return (pos >= 0 && pos < (int)strlen(d->name)) ? (uint8_t)d->name[pos] : -1;
    }
    if (field == 1) {
        return (pos >= 0 && pos < 6) ? d->addr.val[5 - pos] : -1;
    }
    if (field == 2) {
        return d->rssi;
    }
    return -1;
}

int salam_rt_ble_service(const char *uuid)
{
    if (!ble_ready || ble_started || !uuid || service_count >= BLE_MAX_SERVICES) {
        return -1;
    }
    if (!parse_uuid(uuid, &services[service_count].uuid)) {
        return -1;
    }
    return service_count++;
}

int salam_rt_ble_characteristic(int service, const char *uuid, int props)
{
    if (!ble_ready || ble_started || !uuid || service < 0 || service >= service_count ||
        char_count >= BLE_MAX_CHARS) {
        return -1;
    }
    ble_char_t *c = &chars[char_count];
    memset(c, 0, sizeof(*c));
    if (!parse_uuid(uuid, &c->uuid)) {
        return -1;
    }
    c->props = (uint8_t)props;
    c->service = (uint8_t)service;
    return char_count++;
}

int salam_rt_ble_value_clear(int handle)
{
    if (handle < 0 || handle >= char_count) {
        return -1;
    }
    chars[handle].length = 0;
    return 0;
}

int salam_rt_ble_value_push(int handle, int value)
{
    if (handle < 0 || handle >= char_count || chars[handle].length >= BLE_MAX_VALUE) {
        return -1;
    }
    chars[handle].value[chars[handle].length++] = (uint8_t)value;
    return 0;
}

int salam_rt_ble_value_get(int handle, int pos)
{
    if (handle < 0 || handle >= char_count || pos < 0 || pos >= chars[handle].length) {
        return -1;
    }
    return chars[handle].value[pos];
}

int salam_rt_ble_notify(int handle)
{
    if (handle < 0 || handle >= char_count || !ble_started || client_conn < 0) {
        return -1;
    }
    struct os_mbuf *om = ble_hs_mbuf_from_flat(chars[handle].value, chars[handle].length);
    if (!om) {
        return -1;
    }
    return ble_gatts_notify_custom((uint16_t)client_conn, chars[handle].val_handle, om) == 0 ? 0 : -1;
}

int salam_rt_ble_poll(void)
{
    return event_count > 0 ? events[event_head].handle : -1;
}

int salam_rt_ble_event_byte(int pos)
{
    if (event_count == 0 || pos < 0 || pos >= events[event_head].length) {
        return -1;
    }
    return events[event_head].data[pos];
}

int salam_rt_ble_event_pop(void)
{
    if (event_count == 0) {
        return -1;
    }
    event_head = (event_head + 1) % BLE_MAX_EVENTS;
    event_count--;
    return 0;
}

int salam_rt_ble_connected(void)
{
    return link_state == 1 ? 1 : 0;
}

int salam_rt_ble_connect(const char *address)
{
    ble_addr_t addr;
    if (!address || !parse_address(address, &addr) || ble_start() != 0) {
        return -1;
    }
    link_state = 0;
    central_attempt = true;
    if (ble_gap_connect(BLE_OWN_ADDR_PUBLIC, &addr, 10000, NULL, gap_event, NULL) != 0) {
        central_attempt = false;
        return -1;
    }
    int waited = 0;
    while (link_state == 0 && waited < 12000) {
        wait_ms(10);
        waited += 10;
    }
    return link_state == 1 ? 0 : -1;
}

int salam_rt_ble_disconnect(void)
{
    if (link_state != 1) {
        return -1;
    }
    int rc = ble_gap_terminate(conn_handle, BLE_ERR_REM_USER_CONN_TERM);
    link_state = 0;
    return rc == 0 ? 0 : -1;
}

static int on_disc_chr(uint16_t conn, const struct ble_gatt_error *error,
                       const struct ble_gatt_chr *chr, void *arg)
{
    (void)conn;
    (void)arg;
    if (error->status == 0 && chr != NULL) {
        found_handle = chr->val_handle;
    } else {
        gatt_status = error->status;
        gatt_done = 1;
    }
    return 0;
}

static int find_handle(const char *uuid)
{
    ble_uuid_any_t id;
    if (link_state != 1 || !parse_uuid(uuid, &id)) {
        return -1;
    }
    found_handle = 0;
    gatt_done = 0;
    if (ble_gattc_disc_chr_by_uuid(conn_handle, 1, 0xffff, &id.u, on_disc_chr, NULL) != 0) {
        return -1;
    }
    if (!wait_flag(&gatt_done, 5000) || found_handle == 0) {
        return -1;
    }
    return found_handle;
}

static int on_read(uint16_t conn, const struct ble_gatt_error *error,
                   struct ble_gatt_attr *attr, void *arg)
{
    (void)conn;
    (void)arg;
    gatt_status = error->status;
    if (error->status == 0 && attr != NULL) {
        uint16_t got = 0;
        if (ble_hs_mbuf_to_flat(attr->om, read_buf, sizeof(read_buf), &got) == 0) {
            read_len = got;
        }
    }
    gatt_done = 1;
    return 0;
}

int salam_rt_ble_read(const char *uuid)
{
    int handle = find_handle(uuid);
    if (handle < 0) {
        return -1;
    }
    read_len = -1;
    gatt_done = 0;
    if (ble_gattc_read(conn_handle, (uint16_t)handle, on_read, NULL) != 0) {
        return -1;
    }
    if (!wait_flag(&gatt_done, 5000) || gatt_status != 0) {
        return -1;
    }
    return read_len;
}

int salam_rt_ble_read_byte(int pos)
{
    if (pos < 0 || pos >= read_len) {
        return -1;
    }
    return read_buf[pos];
}

int salam_rt_ble_tx_clear(void)
{
    tx_len = 0;
    return 0;
}

int salam_rt_ble_tx_push(int value)
{
    if (tx_len >= BLE_MAX_VALUE) {
        return -1;
    }
    tx_buf[tx_len++] = (uint8_t)value;
    return 0;
}

static int on_write(uint16_t conn, const struct ble_gatt_error *error,
                    struct ble_gatt_attr *attr, void *arg)
{
    (void)conn;
    (void)attr;
    (void)arg;
    gatt_status = error->status;
    gatt_done = 1;
    return 0;
}

int salam_rt_ble_write(const char *uuid)
{
    int handle = find_handle(uuid);
    if (handle < 0) {
        return -1;
    }
    gatt_done = 0;
    if (ble_gattc_write_flat(conn_handle, (uint16_t)handle, tx_buf, (uint16_t)tx_len, on_write,
                             NULL) != 0) {
        return -1;
    }
    if (!wait_flag(&gatt_done, 5000)) {
        return -1;
    }
    return gatt_status == 0 ? 0 : -1;
}

#ifndef SALAM_IDF_NO_BOARD_HOOKS
uint64_t salam_rt_micros(void)
{
    return (uint64_t)esp_timer_get_time();
}

void salam_rt_gpio_mode(int pin, int mode)
{
    gpio_set_direction((gpio_num_t)pin, mode == 1 ? GPIO_MODE_OUTPUT : GPIO_MODE_INPUT);
    gpio_set_pull_mode((gpio_num_t)pin, mode == 2 ? GPIO_PULLUP_ONLY : GPIO_FLOATING);
}

void salam_rt_gpio_write(int pin, int level)
{
    gpio_set_level((gpio_num_t)pin, (uint32_t)level);
}

int salam_rt_gpio_read(int pin)
{
    return gpio_get_level((gpio_num_t)pin);
}
#endif
