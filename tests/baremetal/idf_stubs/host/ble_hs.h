#pragma once
#include <stdint.h>

#define BLE_UUID_TYPE_16 16
#define BLE_UUID_TYPE_32 32
#define BLE_UUID_TYPE_128 128

#define BLE_ADDR_PUBLIC 0
#define BLE_OWN_ADDR_PUBLIC 0
#define BLE_HS_FOREVER INT32_MAX

#define BLE_ERR_REM_USER_CONN_TERM 0x13
#define BLE_ATT_ERR_UNLIKELY 0x0e
#define BLE_ATT_ERR_INSUFFICIENT_RES 0x11

#define BLE_GAP_EVENT_CONNECT 0
#define BLE_GAP_EVENT_DISCONNECT 1
#define BLE_GAP_EVENT_DISC 7
#define BLE_GAP_EVENT_DISC_COMPLETE 8

#define BLE_GAP_CONN_MODE_UND 2
#define BLE_GAP_DISC_MODE_GEN 2
#define BLE_HS_ADV_F_DISC_GEN 0x02
#define BLE_HS_ADV_F_BREDR_UNSUP 0x04

#define BLE_GATT_ACCESS_OP_READ_CHR 0
#define BLE_GATT_ACCESS_OP_WRITE_CHR 1
#define BLE_GATT_SVC_TYPE_PRIMARY 1
#define BLE_GATT_CHR_F_READ 0x0002
#define BLE_GATT_CHR_F_WRITE 0x0008
#define BLE_GATT_CHR_F_NOTIFY 0x0010

typedef struct {
    uint8_t type;
} ble_uuid_t;

typedef struct {
    ble_uuid_t u;
    uint16_t value;
} ble_uuid16_t;

typedef struct {
    ble_uuid_t u;
    uint32_t value;
} ble_uuid32_t;

typedef struct {
    ble_uuid_t u;
    uint8_t value[16];
} ble_uuid128_t;

typedef union {
    ble_uuid_t u;
    ble_uuid16_t u16;
    ble_uuid32_t u32;
    ble_uuid128_t u128;
} ble_uuid_any_t;

typedef struct {
    uint8_t type;
    uint8_t val[6];
} ble_addr_t;

struct os_mbuf;

struct ble_gap_conn_desc {
    uint16_t conn_handle;
};

struct ble_gap_event {
    uint8_t type;
    union {
        struct {
            int status;
            uint16_t conn_handle;
        } connect;
        struct {
            int reason;
            struct ble_gap_conn_desc conn;
        } disconnect;
        struct {
            uint8_t event_type;
            uint8_t length_data;
            ble_addr_t addr;
            int8_t rssi;
            uint8_t *data;
        } disc;
    };
};

struct ble_gap_adv_params {
    uint8_t conn_mode;
    uint8_t disc_mode;
};

struct ble_gap_disc_params {
    unsigned int passive : 1;
    unsigned int filter_duplicates : 1;
};

struct ble_gap_conn_params {
    uint16_t scan_itvl;
};

struct ble_hs_adv_fields {
    uint8_t flags;
    const uint8_t *name;
    uint8_t name_len;
    unsigned int name_is_complete : 1;
};

struct ble_gatt_access_ctxt {
    uint8_t op;
    struct os_mbuf *om;
};

struct ble_gatt_error {
    uint16_t status;
    uint16_t att_handle;
};

struct ble_gatt_chr {
    uint16_t def_handle;
    uint16_t val_handle;
};

struct ble_gatt_attr {
    uint16_t handle;
    uint16_t offset;
    struct os_mbuf *om;
};

typedef int ble_gap_event_fn(struct ble_gap_event *event, void *arg);
typedef int ble_gatt_access_fn(uint16_t conn_handle, uint16_t attr_handle,
                               struct ble_gatt_access_ctxt *ctxt, void *arg);
typedef int ble_gatt_chr_fn(uint16_t conn_handle, const struct ble_gatt_error *error,
                            const struct ble_gatt_chr *chr, void *arg);
typedef int ble_gatt_attr_fn(uint16_t conn_handle, const struct ble_gatt_error *error,
                             struct ble_gatt_attr *attr, void *arg);

struct ble_gatt_chr_def {
    const ble_uuid_t *uuid;
    ble_gatt_access_fn *access_cb;
    void *arg;
    struct ble_gatt_dsc_def *descriptors;
    uint16_t flags;
    uint8_t min_key_size;
    uint16_t *val_handle;
};

struct ble_gatt_svc_def {
    uint8_t type;
    const ble_uuid_t *uuid;
    const struct ble_gatt_svc_def **includes;
    const struct ble_gatt_chr_def *characteristics;
};

struct ble_hs_cfg {
    void (*sync_cb)(void);
};

extern struct ble_hs_cfg ble_hs_cfg;

int os_mbuf_append(struct os_mbuf *om, const void *data, uint16_t len);
int ble_hs_mbuf_to_flat(const struct os_mbuf *om, void *flat, uint16_t max_len,
                        uint16_t *out_copy_len);
struct os_mbuf *ble_hs_mbuf_from_flat(const void *buf, uint16_t len);
int ble_hs_adv_parse_fields(struct ble_hs_adv_fields *out_fields, const uint8_t *src,
                            uint8_t src_len);
int ble_gap_adv_set_fields(const struct ble_hs_adv_fields *adv_fields);
int ble_gap_adv_start(uint8_t own_addr_type, const ble_addr_t *direct_addr, int32_t duration_ms,
                      const struct ble_gap_adv_params *adv_params, ble_gap_event_fn *cb,
                      void *cb_arg);
int ble_gap_adv_stop(void);
int ble_gap_disc(uint8_t own_addr_type, int32_t duration_ms,
                 const struct ble_gap_disc_params *disc_params, ble_gap_event_fn *cb,
                 void *cb_arg);
int ble_gap_connect(uint8_t own_addr_type, const ble_addr_t *peer_addr, int32_t duration_ms,
                    const struct ble_gap_conn_params *params, ble_gap_event_fn *cb, void *cb_arg);
int ble_gap_terminate(uint16_t conn_handle, uint8_t hci_reason);
int ble_gatts_count_cfg(const struct ble_gatt_svc_def *defs);
int ble_gatts_add_svcs(const struct ble_gatt_svc_def *svcs);
int ble_gatts_notify_custom(uint16_t conn_handle, uint16_t att_handle, struct os_mbuf *om);
int ble_gattc_disc_chr_by_uuid(uint16_t conn_handle, uint16_t start_handle, uint16_t end_handle,
                               const ble_uuid_t *uuid, ble_gatt_chr_fn *cb, void *cb_arg);
int ble_gattc_read(uint16_t conn_handle, uint16_t attr_handle, ble_gatt_attr_fn *cb, void *cb_arg);
int ble_gattc_write_flat(uint16_t conn_handle, uint16_t attr_handle, const void *data,
                         uint16_t data_len, ble_gatt_attr_fn *cb, void *cb_arg);
