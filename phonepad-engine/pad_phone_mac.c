// Wireless phone virtual gamepad transport for macOS (loopback UDP bridge to NX2Apple launcher).
#include "pad_phone_mac.h"
#include "dm.h"
#include <arpa/inet.h>
#include <dispatch/dispatch.h>
#include <errno.h>
#include <fcntl.h>
#include <math.h>
#include <netinet/in.h>
#include <os/lock.h>
#include <stdatomic.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/socket.h>
#include <unistd.h>

#define PHONE_IDLE_RELEASE_NS 1500000000ull  // 1.5s without packet -> release held buttons/sticks
#define PHONE_STALE_DETACH_NS 30000000000ull // 30s without packet -> detach virtual pad
#define PHONE_RUMBLE_MIN_NS   25000000ull    // 25ms throttle for non-zero rumble packets

// Left vs right Joy-Con button subsets when emulating a Dual Joy-Con pair
#define PHONE_LEFT_BTNS  (DM_BTN_UP | DM_BTN_DOWN | DM_BTN_LEFT | DM_BTN_RIGHT | DM_BTN_L | DM_BTN_ZL | DM_BTN_MINUS | DM_BTN_LS | DM_BTN_LSL | DM_BTN_LSR)
#define PHONE_RIGHT_BTNS (DM_BTN_A | DM_BTN_B | DM_BTN_X | DM_BTN_Y | DM_BTN_R | DM_BTN_ZR | DM_BTN_PLUS | DM_BTN_RS | DM_BTN_RSL | DM_BTN_RSR)

typedef struct {
    int      pending_read;
    int      pending_detach;
    int      pending_reorder;
    uint8_t  pending_preferred;
    uint8_t  mode;
    uint8_t  flags;
    uint64_t buttons;
    int32_t  lx, ly, rx, ry;
    int      home, capture;
    uint64_t last_seen_ns;
    char     label[9];
    // cached player slot mirrored by main queue so rx queue can push 6-axis IMU immediately
    _Atomic int cached_player;
    _Atomic uint8_t cached_mode;
    uint64_t imu_ts_ns;
} phone_slot_rx;

static dm_phone_front    g_front;
static int               g_started;
static int               g_sock = -1;
static _Atomic int       g_active = 1;
static _Atomic uint16_t  g_reply_port = DM_PHONE_REPLY_PORT;
static dispatch_queue_t  g_rx_q;
static dispatch_source_t g_rx_src;
static dispatch_source_t g_wd_timer;
static os_unfair_lock    g_rx_lock = OS_UNFAIR_LOCK_INIT;
static phone_slot_rx     g_rx[DM_PHONE_MAX_DEVICES];
static phone_pad        *g_pads[DM_PHONE_MAX_DEVICES]; // owned by main queue
static phone_pad        *g_pad_head;                   // linked list owned by main queue
static _Atomic int       g_main_scheduled;

static os_unfair_lock    g_rumble_lock = OS_UNFAIR_LOCK_INIT;
static uint64_t          g_rumble_last_ns[DM_PLAYERS];
static float             g_rumble_last_lo[DM_PLAYERS];
static float             g_rumble_last_hi[DM_PLAYERS];
static _Atomic int       g_player_to_dev[DM_PLAYERS];  // 0..7 or -1

static uint32_t mode_to_sides(uint8_t mode) {
    switch (mode) {
    case DM_PHONE_MODE_JOY_L:    return 1u;
    case DM_PHONE_MODE_JOY_R:    return 2u;
    case DM_PHONE_MODE_JOY_DUAL: return 3u;
    default:                     return 0u;
    }
}

static void phone_send_tx(const dm_phone_tx_pkt *pkt) {
    if (g_sock < 0) return;
    uint16_t port = atomic_load(&g_reply_port);
    if (!port) port = DM_PHONE_REPLY_PORT;
    struct sockaddr_in dst;
    memset(&dst, 0, sizeof dst);
    dst.sin_family = AF_INET;
    dst.sin_port = htons(port);
    dst.sin_addr.s_addr = htonl(INADDR_LOOPBACK);
    (void)sendto(g_sock, pkt, sizeof *pkt, 0, (const struct sockaddr *)&dst, sizeof dst);
}

static void phone_send_hello(void) {
    dm_phone_tx_pkt pkt;
    memset(&pkt, 0, sizeof pkt);
    pkt.magic = DM_PHONE_MAGIC;
    pkt.version = DM_PHONE_VER;
    pkt.type = DM_PHONE_TX_HELLO;
    pkt.device_id = 0xFF;
    pkt.player_slot = 0xFF;
    pkt.pid = (uint32_t)getpid();
    phone_send_tx(&pkt);
}

void dm_phone_notify_slot(const phone_pad *p, int player_slot) {
    if (!p || p->device_id >= DM_PHONE_MAX_DEVICES) return;
    atomic_store(&g_rx[p->device_id].cached_player, player_slot);
    atomic_store(&g_rx[p->device_id].cached_mode, p->mode);
    // rebuild reverse lookup map for rumble routing
    for (int s = 0; s < DM_PLAYERS; s++) {
        if (atomic_load(&g_player_to_dev[s]) == (int)p->device_id)
            atomic_store(&g_player_to_dev[s], -1);
    }
    if (player_slot >= 0 && player_slot < DM_PLAYERS) {
        atomic_store(&g_player_to_dev[player_slot], (int)p->device_id);
    }
    dm_phone_tx_pkt pkt;
    memset(&pkt, 0, sizeof pkt);
    pkt.magic = DM_PHONE_MAGIC;
    pkt.version = DM_PHONE_VER;
    pkt.type = DM_PHONE_TX_SLOT;
    pkt.device_id = p->device_id;
    pkt.player_slot = (player_slot >= 0 && player_slot < DM_PLAYERS) ? (uint8_t)player_slot : 0xFF;
    pkt.pid = (uint32_t)getpid();
    phone_send_tx(&pkt);
}

static void phone_pad_push_joy(const phone_pad *p, int player, int blocked) {
    if (player < 0 || player >= DM_PLAYERS) return;
    uint32_t sides = mode_to_sides(p->mode);
    if (!sides) return;
    uint64_t b = blocked ? 0 : p->buttons;
    int32_t lx = blocked ? 0 : p->lx;
    int32_t ly = blocked ? 0 : p->ly;
    int32_t rx = blocked ? 0 : p->rx;
    int32_t ry = blocked ? 0 : p->ry;
    if (sides == 1u) {
        dm_joy_set(player, 0, b, lx, ly);
    } else if (sides == 2u) {
        // Right Joy-Con uses right stick if non-zero, else left stick (single sideways Joy-Con layout sends on lx/ly)
        int32_t sx = (rx != 0 || ry != 0) ? rx : lx;
        int32_t sy = (rx != 0 || ry != 0) ? ry : ly;
        dm_joy_set(player, 1, b, sx, sy);
    } else if (sides == 3u) {
        dm_joy_set(player, 0, b & PHONE_LEFT_BTNS, lx, ly);
        dm_joy_set(player, 1, b & PHONE_RIGHT_BTNS, rx, ry);
    }
}

void dm_phone_pad_sync(phone_pad *p) {
    if (!p) return;
    int player = g_front.player ? g_front.player(p) : -1;
    uint32_t sides = mode_to_sides(p->mode);
    if (p->told_player >= 0 && p->told_player != player) {
        dm_motion_clear_hid(p->told_player);
        dm_motion_clear_joy(p->told_player, 0);
        dm_motion_clear_joy(p->told_player, 1);
        if (p->told_sides) {
            dm_joy_set(p->told_player, 0, 0, 0, 0);
            dm_joy_set(p->told_player, 1, 0, 0, 0);
            dm_joy_attach(p->told_player, 0);
        }
        p->told_player = -1;
        p->told_sides = 0;
    }
    if (player >= 0 && player < DM_PLAYERS) {
        if (p->told_player != player || p->told_sides != (uint8_t)sides) {
            dm_joy_attach(player, sides);
            p->told_player = player;
            p->told_sides = (uint8_t)sides;
        }
        dm_phone_notify_slot(p, player);
    } else {
        dm_phone_notify_slot(p, -1);
    }
}

static void phone_unlink_pad(phone_pad *p) {
    phone_pad **cur = &g_pad_head;
    while (*cur) {
        if (*cur == p) { *cur = p->next; break; }
        cur = &(*cur)->next;
    }
    if (p->device_id < DM_PHONE_MAX_DEVICES && g_pads[p->device_id] == p) {
        g_pads[p->device_id] = NULL;
    }
}

static void phone_detach_pad_main(phone_pad *p) {
    if (!p) return;
    int old_player = p->told_player;
    uint8_t old_sides = p->told_sides;
    phone_unlink_pad(p);
    dm_phone_notify_slot(p, -1);
    if (g_front.detach) g_front.detach(p);
    if (old_player >= 0 && old_player < DM_PLAYERS) {
        dm_motion_clear_hid(old_player);
        dm_motion_clear_joy(old_player, 0);
        dm_motion_clear_joy(old_player, 1);
        if (old_sides) {
            dm_joy_set(old_player, 0, 0, 0, 0);
            dm_joy_set(old_player, 1, 0, 0, 0);
            dm_joy_attach(old_player, 0);
        }
    }
    free(p);
}

static void phone_drain_main(void) {
    atomic_store(&g_main_scheduled, 0);
    for (int id = 0; id < DM_PHONE_MAX_DEVICES; id++) {
        int do_read = 0, do_detach = 0, do_reorder = 0;
        uint8_t pref = 0xFF, mode = 0, flags = 0;
        uint64_t buttons = 0, last_seen = 0;
        int32_t lx = 0, ly = 0, rx = 0, ry = 0;
        int home = 0, capture = 0;
        char label[9] = {0};

        os_unfair_lock_lock(&g_rx_lock);
        phone_slot_rx *r = &g_rx[id];
        do_detach = r->pending_detach;
        do_reorder = r->pending_reorder;
        do_read = r->pending_read;
        if (do_detach || do_reorder || do_read) {
            pref = r->pending_preferred;
            mode = r->mode;
            flags = r->flags;
            buttons = r->buttons;
            lx = r->lx; ly = r->ly; rx = r->rx; ry = r->ry;
            home = r->home; capture = r->capture;
            last_seen = r->last_seen_ns;
            memcpy(label, r->label, sizeof label);
            r->pending_detach = 0;
            r->pending_reorder = 0;
            r->pending_read = 0;
            r->flags &= ~(uint8_t)DM_PHONE_FLAG_RECENTER;
        }
        os_unfair_lock_unlock(&g_rx_lock);

        if (do_detach) {
            if (g_pads[id]) phone_detach_pad_main(g_pads[id]);
            continue;
        }
        if (!do_read && !do_reorder) continue;

        phone_pad *p = g_pads[id];
        if (!p) {
            p = (phone_pad *)calloc(1, sizeof *p);
            if (!p) continue;
            p->device_id = (uint8_t)id;
            p->preferred_slot = pref;
            p->mode = mode;
            p->told_player = -1;
            p->connected = 1;
            if (label[0]) snprintf(p->name, sizeof p->name, "Phone (%s)", label);
            else snprintf(p->name, sizeof p->name, "Phone Pad %d", id + 1);
            p->next = g_pad_head;
            g_pad_head = p;
            g_pads[id] = p;
            if (g_front.attach && !g_front.attach(p)) {
                phone_unlink_pad(p);
                free(p);
                continue;
            }
            dm_phone_pad_sync(p);
        }

        if (label[0]) {
            char next_name[48];
            snprintf(next_name, sizeof next_name, "Phone (%s)", label);
            if (strcmp(p->name, next_name) != 0) snprintf(p->name, sizeof p->name, "%s", next_name);
        }

        int mode_changed = (p->mode != mode);
        p->mode = mode;
        p->last_seen_ns = last_seen;
        p->idle_released = 0;

        if (do_reorder) {
            p->preferred_slot = pref;
            if (g_front.reorder) g_front.reorder(p, (pref < DM_PLAYERS) ? (int)pref : -1);
            dm_phone_pad_sync(p);
        } else if (mode_changed) {
            dm_phone_pad_sync(p);
        }

        if (flags & DM_PHONE_FLAG_RECENTER) {
            int pl = g_front.player ? g_front.player(p) : -1;
            if (pl >= 0 && pl < DM_PLAYERS) {
                dm_motion_clear_hid(pl);
                dm_motion_clear_joy(pl, 0);
                dm_motion_clear_joy(pl, 1);
            }
        }

        if (do_read) {
            p->buttons = buttons;
            p->lx = lx; p->ly = ly; p->rx = rx; p->ry = ry;
            p->home = home; p->capture = capture;
            int blocked = g_front.blocked ? g_front.blocked() : 0;
            int pl = g_front.player ? g_front.player(p) : -1;
            phone_pad_push_joy(p, pl, blocked);
            if (g_front.read) g_front.read(p);
            // Update slot mirror if read() just caused controller_connect()
            int pl_after = g_front.player ? g_front.player(p) : -1;
            if (pl_after != p->told_player) dm_phone_pad_sync(p);
        }
    }
}

static void phone_schedule_main(void) {
    if (!atomic_exchange(&g_main_scheduled, 1)) {
        dispatch_async(dispatch_get_main_queue(), ^{ phone_drain_main(); });
    }
}

static void phone_handle_packet(const dm_phone_pkt *pkt, uint16_t src_port) {
    if (pkt->magic != DM_PHONE_MAGIC || pkt->version != DM_PHONE_VER) return;
    uint16_t reply = pkt->reply_port ? pkt->reply_port : src_port;
    if (reply) atomic_store(&g_reply_port, reply);

    if (pkt->op == DM_PHONE_OP_PING) {
        phone_send_hello();
        // Also re-announce all active slots so a restarted launcher catches up immediately
        dispatch_async(dispatch_get_main_queue(), ^{
            for (phone_pad *p = g_pad_head; p; p = p->next) {
                int pl = g_front.player ? g_front.player(p) : -1;
                dm_phone_notify_slot(p, pl);
            }
        });
        return;
    }

    if (pkt->device_id >= DM_PHONE_MAX_DEVICES) return;
    uint8_t id = pkt->device_id;
    uint64_t now = now_ns();

    if (pkt->op == DM_PHONE_OP_DISCONNECT) {
        os_unfair_lock_lock(&g_rx_lock);
        g_rx[id].pending_detach = 1;
        g_rx[id].pending_read = 0;
        g_rx[id].imu_ts_ns = 0;
        os_unfair_lock_unlock(&g_rx_lock);
        phone_schedule_main();
        return;
    }

    // Push 6-axis IMU directly on the rx queue for minimum latency when active and slot known
    if ((pkt->flags & DM_PHONE_FLAG_HAS_IMU) && atomic_load(&g_active)) {
        int pl = atomic_load(&g_rx[id].cached_player);
        if (pl >= 0 && pl < DM_PLAYERS) {
            float acc[3] = { pkt->acc[0], pkt->acc[1], pkt->acc[2] };
            float gyro[3] = { pkt->gyro[0], pkt->gyro[1], pkt->gyro[2] };
            int finite = 1;
            for (int i = 0; i < 3; i++) {
                if (!isfinite(acc[i]) || !isfinite(gyro[i])) { finite = 0; break; }
            }
            if (finite) {
                uint64_t dt_ns = (uint64_t)pkt->sample_dt_us * 1000ull;
                uint64_t ts = g_rx[id].imu_ts_ns;
                if (!ts || dt_ns == 0 || dt_ns > 250000000ull || now > ts + 100000000ull || ts > now + 20000000ull) {
                    ts = now;
                } else {
                    ts += dt_ns;
                    if (ts > now) ts = now;
                }
                g_rx[id].imu_ts_ns = ts;
                uint8_t m = atomic_load(&g_rx[id].cached_mode);
                dm_motion_set_hid(pl, acc, gyro, ts);
                if (m == DM_PHONE_MODE_JOY_L) dm_motion_set_joy(pl, 0, acc, gyro, ts);
                else if (m == DM_PHONE_MODE_JOY_R) dm_motion_set_joy(pl, 1, acc, gyro, ts);
                else if (m == DM_PHONE_MODE_JOY_DUAL) {
                    dm_motion_set_joy(pl, 0, acc, gyro, ts);
                    dm_motion_set_joy(pl, 1, acc, gyro, ts);
                }
            }
        }
    }

    uint64_t btns = (uint64_t)pkt->buttons;
    if (pkt->flags & DM_PHONE_FLAG_SHAKE) btns |= DM_BTN_SHAKE;

    os_unfair_lock_lock(&g_rx_lock);
    phone_slot_rx *r = &g_rx[id];
    r->mode = pkt->mode <= DM_PHONE_MODE_JOY_DUAL ? pkt->mode : DM_PHONE_MODE_PRO;
    r->flags |= (pkt->flags & DM_PHONE_FLAG_RECENTER);
    r->last_seen_ns = now;
    if (pkt->label[0]) {
        memcpy(r->label, pkt->label, 8);
        r->label[8] = '\0';
    }
    if (pkt->op == DM_PHONE_OP_REORDER) {
        r->pending_preferred = pkt->preferred_slot;
        r->pending_reorder = 1;
    } else {
        r->pending_preferred = pkt->preferred_slot;
        r->buttons = btns;
        r->lx = pkt->lx; r->ly = pkt->ly;
        r->rx = pkt->rx; r->ry = pkt->ry;
        r->home = !!(pkt->flags & DM_PHONE_FLAG_HOME);
        r->capture = !!(pkt->flags & DM_PHONE_FLAG_CAPTURE);
        r->pending_read = 1;
    }
    os_unfair_lock_unlock(&g_rx_lock);
    phone_schedule_main();
}

static void phone_watchdog_tick(void) {
    uint64_t now = now_ns();
    phone_pad *p = g_pad_head;
    while (p) {
        phone_pad *next = p->next;
        uint64_t age = now >= p->last_seen_ns ? now - p->last_seen_ns : 0;
        if (age >= PHONE_STALE_DETACH_NS) {
            fprintf(stderr, "[phone-pad] '%s' timed out after 30s, detaching\n", p->name);
            phone_detach_pad_main(p);
        } else if (age >= PHONE_IDLE_RELEASE_NS && !p->idle_released) {
            p->idle_released = 1;
            p->buttons = 0; p->lx = p->ly = p->rx = p->ry = 0;
            p->home = 0; p->capture = 0;
            int pl = g_front.player ? g_front.player(p) : -1;
            phone_pad_push_joy(p, pl, 1);
            if (g_front.read) g_front.read(p);
        }
        p = next;
    }
}

int dm_phone_start(const dm_phone_front *front) {
    if (g_started || !front) return g_started;
    const char *env_en = getenv("DM_PHONE_PAD");
    if (env_en && !strcmp(env_en, "0")) return 0;

    uint16_t port = DM_PHONE_DEFAULT_PORT;
    const char *env_port = getenv("DM_PHONE_PAD_PORT");
    if (env_port && *env_port) {
        int p = atoi(env_port);
        if (p > 0 && p < 65536) port = (uint16_t)p;
    }

    for (int i = 0; i < DM_PHONE_MAX_DEVICES; i++) {
        atomic_store(&g_rx[i].cached_player, -1);
        atomic_store(&g_rx[i].cached_mode, DM_PHONE_MODE_PRO);
    }
    for (int i = 0; i < DM_PLAYERS; i++) atomic_store(&g_player_to_dev[i], -1);

    int fd = socket(AF_INET, SOCK_DGRAM, 0);
    if (fd < 0) {
        fprintf(stderr, "[phone-pad] socket() failed: %s\n", strerror(errno));
        return 0;
    }
    int one = 1;
    setsockopt(fd, SOL_SOCKET, SO_REUSEADDR, &one, sizeof one);
    setsockopt(fd, SOL_SOCKET, SO_REUSEPORT, &one, sizeof one);
    fcntl(fd, F_SETFL, O_NONBLOCK);

    struct sockaddr_in addr;
    memset(&addr, 0, sizeof addr);
    addr.sin_family = AF_INET;
    addr.sin_addr.s_addr = htonl(INADDR_LOOPBACK);
    addr.sin_port = htons(port);
    if (bind(fd, (struct sockaddr *)&addr, sizeof addr) < 0) {
        fprintf(stderr, "[phone-pad] bind 127.0.0.1:%u failed: %s\n", port, strerror(errno));
        close(fd);
        return 0;
    }

    g_front = *front;
    g_sock = fd;
    g_started = 1;

    dispatch_queue_attr_t attr = dispatch_queue_attr_make_with_qos_class(DISPATCH_QUEUE_SERIAL, QOS_CLASS_USER_INTERACTIVE, 0);
    g_rx_q = dispatch_queue_create("org.nxnative.phonepad.rx", attr);
    g_rx_src = dispatch_source_create(DISPATCH_SOURCE_TYPE_READ, (uintptr_t)g_sock, 0, g_rx_q);
    dispatch_source_set_event_handler(g_rx_src, ^{
        for (;;) {
            dm_phone_pkt pkt;
            struct sockaddr_in src;
            socklen_t slen = sizeof src;
            ssize_t n = recvfrom(g_sock, &pkt, sizeof pkt, 0, (struct sockaddr *)&src, &slen);
            if (n < 0) {
                if (errno == EAGAIN || errno == EWOULDBLOCK) break;
                break;
            }
            if ((size_t)n == sizeof pkt) {
                phone_handle_packet(&pkt, ntohs(src.sin_port));
            }
        }
    });
    dispatch_resume(g_rx_src);

    g_wd_timer = dispatch_source_create(DISPATCH_SOURCE_TYPE_TIMER, 0, 0, dispatch_get_main_queue());
    dispatch_source_set_timer(g_wd_timer, dispatch_time(DISPATCH_TIME_NOW, 250000000ll), 250000000ull, 50000000ull);
    dispatch_source_set_event_handler(g_wd_timer, ^{ phone_watchdog_tick(); });
    dispatch_resume(g_wd_timer);

    phone_send_hello();
    fprintf(stderr, "[phone-pad] wireless phone bridge listening on 127.0.0.1:%u\n", port);
    return 1;
}

void dm_phone_teardown(void) {
    if (!g_started) return;
    g_started = 0;
    if (g_wd_timer) { dispatch_source_cancel(g_wd_timer); g_wd_timer = NULL; }
    if (g_rx_src) { dispatch_source_cancel(g_rx_src); g_rx_src = NULL; }
    if (g_sock >= 0) { close(g_sock); g_sock = -1; }
    while (g_pad_head) phone_detach_pad_main(g_pad_head);
}

void dm_phone_active(int on) {
    atomic_store(&g_active, on ? 1 : 0);
}

phone_pad *dm_phone_pads(void) { return g_pad_head; }
int dm_phone_pad_home(const phone_pad *p) { return p ? p->home : 0; }
int dm_phone_pad_capture(const phone_pad *p) { return p ? p->capture : 0; }
void dm_phone_pad_ab(const phone_pad *p, int *a, int *b) {
    if (!p) return;
    if (a) *a |= !!(p->buttons & DM_BTN_A);
    if (b) *b |= !!(p->buttons & DM_BTN_B);
}

void dm_phone_rumble(const dm_haptic_state *state) {
    if (!state || g_sock < 0) return;
    int pl = state->player;
    if (pl < 0 || pl >= DM_PLAYERS) return;
    int dev = atomic_load(&g_player_to_dev[pl]);
    if (dev < 0 || dev >= DM_PHONE_MAX_DEVICES) return;

    float lo = fmaxf(state->motor[0].amplitude_low, state->motor[1].amplitude_low);
    float hi = fmaxf(state->motor[0].amplitude_high, state->motor[1].amplitude_high);
    if (!isfinite(lo) || lo < 0.f) lo = 0.f;
    if (!isfinite(hi) || hi < 0.f) hi = 0.f;
    if (lo > 1.f) lo = 1.f;
    if (hi > 1.f) hi = 1.f;

    uint64_t now = now_ns();
    int is_zero = (lo < 0.01f && hi < 0.01f);
    os_unfair_lock_lock(&g_rumble_lock);
    int was_zero = (g_rumble_last_lo[pl] < 0.01f && g_rumble_last_hi[pl] < 0.01f);
    if (is_zero && was_zero) {
        os_unfair_lock_unlock(&g_rumble_lock);
        return;
    }
    if (!is_zero && now - g_rumble_last_ns[pl] < PHONE_RUMBLE_MIN_NS &&
        fabsf(lo - g_rumble_last_lo[pl]) < 0.08f && fabsf(hi - g_rumble_last_hi[pl]) < 0.08f) {
        os_unfair_lock_unlock(&g_rumble_lock);
        return;
    }
    g_rumble_last_ns[pl] = now;
    g_rumble_last_lo[pl] = is_zero ? 0.f : lo;
    g_rumble_last_hi[pl] = is_zero ? 0.f : hi;
    os_unfair_lock_unlock(&g_rumble_lock);

    dm_phone_tx_pkt pkt;
    memset(&pkt, 0, sizeof pkt);
    pkt.magic = DM_PHONE_MAGIC;
    pkt.version = DM_PHONE_VER;
    pkt.type = DM_PHONE_TX_RUMBLE;
    pkt.device_id = (uint8_t)dev;
    pkt.player_slot = (uint8_t)pl;
    pkt.amp_low = is_zero ? 0.f : lo;
    pkt.amp_high = is_zero ? 0.f : hi;
    pkt.pid = (uint32_t)getpid();
    phone_send_tx(&pkt);
}
