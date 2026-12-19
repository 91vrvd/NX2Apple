// Wireless phone virtual gamepad transport for macOS (loopback UDP bridge to NX2Apple launcher).
// Independent module modeled after pad_switch2_apple.h so upstream nxnative sync stays minimal.
// Listens on 127.0.0.1:26761 (override with DM_PHONE_PAD_PORT; disable with DM_PHONE_PAD=0).
// Feeds real Horizon npads (P1..P8), Pro / Left Joy-Con / Right Joy-Con / Dual Joy-Con styles,
// per-player 6-axis IMU (dm_motion_set_hid / dm_motion_set_joy), Home & Capture buttons,
// and forwards HD rumble amplitudes back to the launcher over loopback UDP.
#pragma once
#include <stdint.h>
#include "dm_input.h"
#include "hle_haptics.h"

#define DM_PHONE_MAGIC        0x50584E44u // "DNXP"
#define DM_PHONE_VER          1u
#define DM_PHONE_DEFAULT_PORT 26761u
#define DM_PHONE_REPLY_PORT   26762u
#define DM_PHONE_MAX_DEVICES  DM_PLAYERS

enum {
    DM_PHONE_OP_STATE      = 1,
    DM_PHONE_OP_DISCONNECT = 2,
    DM_PHONE_OP_REORDER    = 3,
    DM_PHONE_OP_PING       = 4,
};

enum {
    DM_PHONE_MODE_PRO      = 0,
    DM_PHONE_MODE_JOY_L    = 1,
    DM_PHONE_MODE_JOY_R    = 2,
    DM_PHONE_MODE_JOY_DUAL = 3,
};

enum {
    DM_PHONE_FLAG_HAS_IMU  = 1u << 0,
    DM_PHONE_FLAG_HOME     = 1u << 1,
    DM_PHONE_FLAG_CAPTURE  = 1u << 2,
    DM_PHONE_FLAG_SHAKE    = 1u << 3,
    DM_PHONE_FLAG_RECENTER = 1u << 4,
};

enum {
    DM_PHONE_TX_HELLO  = 1,
    DM_PHONE_TX_RUMBLE = 2,
    DM_PHONE_TX_SLOT   = 3,
};

typedef struct __attribute__((packed)) {
    uint32_t magic;
    uint8_t  version;
    uint8_t  op;
    uint8_t  device_id;
    uint8_t  preferred_slot; // 0..7 or 0xFF = auto
    uint8_t  mode;           // DM_PHONE_MODE_*
    uint8_t  flags;          // DM_PHONE_FLAG_*
    uint16_t seq;
    uint32_t buttons;        // NpadButton bits (0..15 + 24..27 rails)
    int16_t  lx;
    int16_t  ly;
    int16_t  rx;
    int16_t  ry;
    float    acc[3];         // Switch frame G, flat face-up = (0, 0, -1)
    float    gyro[3];        // Switch frame rad/s
    uint32_t sample_dt_us;
    uint16_t reply_port;
    uint16_t reserved;
    char     label[8];
} dm_phone_pkt;

typedef struct __attribute__((packed)) {
    uint32_t magic;
    uint8_t  version;
    uint8_t  type;           // DM_PHONE_TX_*
    uint8_t  device_id;      // 0..7 or 0xFF
    uint8_t  player_slot;    // 0..7 or 0xFF
    float    amp_low;
    float    amp_high;
    uint32_t pid;
    uint32_t reserved;
} dm_phone_tx_pkt;

_Static_assert(sizeof(dm_phone_pkt) == 64, "dm_phone_pkt must be 64 bytes");
_Static_assert(sizeof(dm_phone_tx_pkt) == 24, "dm_phone_tx_pkt must be 24 bytes");

typedef struct phone_pad {
    uint8_t  device_id;
    uint8_t  preferred_slot;
    uint8_t  mode;
    uint8_t  told_sides;
    int      told_player;
    int      connected;
    uint64_t buttons;
    int32_t  lx, ly, rx, ry;
    int      home, capture;
    uint64_t last_seen_ns;
    int      idle_released;
    char     name[48];
    struct phone_pad *next;
} phone_pad;

typedef struct {
    int  (*attach)(phone_pad *p);
    void (*detach)(phone_pad *p);
    void (*read)(phone_pad *p);
    int  (*player)(phone_pad *p);
    int  (*blocked)(void);
    void (*reorder)(phone_pad *p, int preferred_slot);
} dm_phone_front;

int        dm_phone_start(const dm_phone_front *front);
void       dm_phone_teardown(void);
void       dm_phone_active(int on);
phone_pad *dm_phone_pads(void);
int        dm_phone_pad_home(const phone_pad *p);
int        dm_phone_pad_capture(const phone_pad *p);
void       dm_phone_pad_ab(const phone_pad *p, int *a, int *b);
void       dm_phone_pad_sync(phone_pad *p);
void       dm_phone_rumble(const dm_haptic_state *state);
void       dm_phone_notify_slot(const phone_pad *p, int player_slot);
