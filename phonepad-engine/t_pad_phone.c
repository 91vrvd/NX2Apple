// Unit & loopback integration test for pad_phone_apple.c
#include "pad_phone_apple.h"
#include <CoreFoundation/CoreFoundation.h>
#include <arpa/inet.h>
#include <assert.h>
#include <dispatch/dispatch.h>
#include <math.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/socket.h>
#include <time.h>
#include <unistd.h>

// Stubs for dm_input / now_ns
uint64_t now_ns(void) {
    struct timespec ts;
    clock_gettime(CLOCK_UPTIME_RAW, &ts);
    return (uint64_t)ts.tv_sec * 1000000000ull + (uint64_t)ts.tv_nsec;
}

static uint32_t g_joy_sides[DM_PLAYERS];
static uint64_t g_joy_btn[DM_PLAYERS][2];
static int32_t  g_joy_sx[DM_PLAYERS][2], g_joy_sy[DM_PLAYERS][2];
static int      g_imu_hid_cnt[DM_PLAYERS];
static int      g_imu_joy_cnt[DM_PLAYERS][2];
static float    g_last_acc[3], g_last_gyro[3];

void dm_joy_attach(int p, uint32_t sides) { g_joy_sides[p] = sides; }
void dm_joy_set(int p, int side, uint64_t buttons, int32_t sx, int32_t sy) {
    g_joy_btn[p][side] = buttons; g_joy_sx[p][side] = sx; g_joy_sy[p][side] = sy;
}
void dm_motion_set_hid(int p, const float acc[3], const float rot[3], uint64_t ts) {
    (void)ts; g_imu_hid_cnt[p]++;
    memcpy(g_last_acc, acc, sizeof g_last_acc);
    memcpy(g_last_gyro, rot, sizeof g_last_gyro);
}
void dm_motion_clear_hid(int p) { (void)p; }
void dm_motion_set_joy(int p, int side, const float acc[3], const float rot[3], uint64_t ts) {
    (void)acc; (void)rot; (void)ts; g_imu_joy_cnt[p][side]++;
}
void dm_motion_clear_joy(int p, int side) { (void)p; (void)side; }

// Fake front end
static int g_slots_map[DM_PHONE_MAX_DEVICES];
static int g_attach_cnt, g_detach_cnt, g_read_cnt, g_reorder_cnt;
static uint64_t g_last_buttons;
static int32_t  g_last_lx, g_last_ly;

static int f_attach(phone_pad *p) {
    g_attach_cnt++;
    g_slots_map[p->device_id] = (p->preferred_slot < DM_PLAYERS) ? p->preferred_slot : p->device_id;
    return 1;
}
static void f_detach(phone_pad *p) { g_detach_cnt++; g_slots_map[p->device_id] = -1; }
static void f_read(phone_pad *p) { g_read_cnt++; g_last_buttons = p->buttons; g_last_lx = p->lx; g_last_ly = p->ly; }
static int  f_player(phone_pad *p) { return g_slots_map[p->device_id]; }
static int  f_blocked(void) { return 0; }
static void f_reorder(phone_pad *p, int pref) { g_reorder_cnt++; if (pref >= 0 && pref < DM_PLAYERS) g_slots_map[p->device_id] = pref; }

static void pump_main(int ms) {
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)ms * 1000000ll), dispatch_get_main_queue(), ^{
        CFRunLoopStop(CFRunLoopGetMain());
    });
    CFRunLoopRun();
}

int main(void) {
    for (int i = 0; i < DM_PHONE_MAX_DEVICES; i++) g_slots_map[i] = -1;
    setenv("DM_PHONE_PAD_PORT", "26791", 1);

    // Open launcher-side UDP socket on 26792 to receive HELLO / SLOT / RUMBLE
    int lsock = socket(AF_INET, SOCK_DGRAM, 0);
    assert(lsock >= 0);
    int one = 1;
    setsockopt(lsock, SOL_SOCKET, SO_REUSEADDR, &one, sizeof one);
    struct sockaddr_in laddr = {0};
    laddr.sin_family = AF_INET;
    laddr.sin_addr.s_addr = htonl(INADDR_LOOPBACK);
    laddr.sin_port = htons(26792);
    assert(bind(lsock, (struct sockaddr *)&laddr, sizeof laddr) == 0);
    struct timeval tv = { .tv_sec = 0, .tv_usec = 300000 };
    setsockopt(lsock, SOL_SOCKET, SO_RCVTIMEO, &tv, sizeof tv);

    static const dm_phone_front front = { f_attach, f_detach, f_read, f_player, f_blocked, f_reorder };
    assert(dm_phone_start(&front) == 1);

    struct sockaddr_in dst = {0};
    dst.sin_family = AF_INET;
    dst.sin_addr.s_addr = htonl(INADDR_LOOPBACK);
    dst.sin_port = htons(26791);

    // 1. Send Pro state packet with buttons + sticks + IMU
    dm_phone_pkt pkt = {0};
    pkt.magic = DM_PHONE_MAGIC;
    pkt.version = DM_PHONE_VER;
    pkt.op = DM_PHONE_OP_STATE;
    pkt.device_id = 0;
    pkt.preferred_slot = 1; // ask for P2 (slot 1)
    pkt.mode = DM_PHONE_MODE_JOY_L;
    pkt.flags = DM_PHONE_FLAG_HAS_IMU;
    pkt.buttons = DM_BTN_A | DM_BTN_LSL;
    pkt.lx = 16000; pkt.ly = -12000;
    pkt.acc[0] = 0.0f; pkt.acc[1] = 0.0f; pkt.acc[2] = -1.0f;
    pkt.gyro[0] = 0.5f; pkt.gyro[1] = -0.25f; pkt.gyro[2] = 0.1f;
    pkt.sample_dt_us = 8000;
    pkt.reply_port = 26792;
    memcpy(pkt.label, "iPhone16", 8);

    assert(sendto(lsock, &pkt, sizeof pkt, 0, (struct sockaddr *)&dst, sizeof dst) == (ssize_t)sizeof pkt);
    pump_main(60);
    assert(g_attach_cnt == 1);
    assert(g_read_cnt >= 1);
    assert(g_last_buttons == (DM_BTN_A | DM_BTN_LSL));
    assert(g_last_lx == 16000 && g_last_ly == -12000);
    assert(g_joy_sides[1] == 1u); // Left Joy-Con attached on slot 1
    assert(g_joy_btn[1][0] == (DM_BTN_A | DM_BTN_LSL));

    // 2. Send second packet so cached_player is known and IMU reaches dm_motion_set_hid & dm_motion_set_joy
    pkt.seq = 2;
    assert(sendto(lsock, &pkt, sizeof pkt, 0, (struct sockaddr *)&dst, sizeof dst) == (ssize_t)sizeof pkt);
    pump_main(40);
    assert(g_imu_hid_cnt[1] >= 1);
    assert(g_imu_joy_cnt[1][0] >= 1);
    assert(fabsf(g_last_acc[2] - (-1.0f)) < 1e-4f);
    assert(fabsf(g_last_gyro[0] - 0.5f) < 1e-4f);

    // 3. Test HD rumble loopback reply from dm_phone_rumble
    // Drain earlier SLOT packet
    dm_phone_tx_pkt rx = {0};
    while (recv(lsock, &rx, sizeof rx, 0) > 0) {}

    dm_haptic_state hs = {0};
    hs.player = 1;
    hs.motor[0].amplitude_low = 0.75f;
    hs.motor[1].amplitude_high = 0.40f;
    dm_phone_rumble(&hs);

    ssize_t rn = recv(lsock, &rx, sizeof rx, 0);
    assert(rn == (ssize_t)sizeof rx);
    assert(rx.magic == DM_PHONE_MAGIC && rx.type == DM_PHONE_TX_RUMBLE);
    assert(rx.device_id == 0 && rx.player_slot == 1);
    assert(fabsf(rx.amp_low - 0.75f) < 1e-3f && fabsf(rx.amp_high - 0.40f) < 1e-3f);

    // 4. Test live reorder to slot 3 (P4) and disconnect
    pkt.op = DM_PHONE_OP_REORDER;
    pkt.preferred_slot = 3;
    pkt.mode = DM_PHONE_MODE_PRO;
    assert(sendto(lsock, &pkt, sizeof pkt, 0, (struct sockaddr *)&dst, sizeof dst) == (ssize_t)sizeof pkt);
    pump_main(40);
    assert(g_reorder_cnt == 1);
    assert(g_slots_map[0] == 3);
    assert(g_joy_sides[3] == 0u); // switched back to Pro

    pkt.op = DM_PHONE_OP_DISCONNECT;
    assert(sendto(lsock, &pkt, sizeof pkt, 0, (struct sockaddr *)&dst, sizeof dst) == (ssize_t)sizeof pkt);
    pump_main(40);
    assert(g_detach_cnt == 1);

    dm_phone_teardown();
    close(lsock);
    printf("ALL pad_phone_mac C INTEGRATION TESTS PASSED!\n");
    return 0;
}
