/*
 * libretro backend: the program as a libretro core (docs/adr/1069-*.md).
 *
 * A core is one program statically linked with the runtime built with
 * BACKEND=libretro, as a shared library (scripts/libretro-core.sh). It is
 * the headless backend with this file over it (layer.h): the frontend's
 * thread is the host of host-driven execution (platform.h section 9,
 * docs/adr/1062-*.md) and the program runs on the program thread.
 *
 * Two halves, which never run at the same time:
 *   - the host side, the retro_* entry points, called by the frontend: it
 *     steps the program, makes every libretro call, and hands over staged
 *     frames, audio and input;
 *   - the program side, the qbrt_plat_* calls below, made by the runtime on
 *     the program thread while a step runs: they stage frames and audio for
 *     the host and take the input the host staged.
 * The thread mechanism's hand-over orders their memory. Only the keyboard
 * callback, which a frontend may call from another thread, takes a lock.
 *
 * retro_run steps the program until it presents a frame (_DISPLAY), ends,
 * or would hold the frontend past one frame (a wait that ends later, or a
 * poll yield after a frame's time), then shows the newest staged frame and
 * plays at most one frame's worth of the staged audio.
 *
 * Video: the display page's pixels as they are (0xAARRGGBB words, which is
 * RETRO_PIXEL_FORMAT_XRGB8888), at the screen's size; a new size changes the
 * geometry. Automatic display (no _DISPLAY yet) stages the display page at
 * most once a frame, as the sdl2 backend shows it.
 * Audio: 48000 Hz stereo, the device rate _SNDRATE reports. The queue
 * drains by FRAME_AUDIO frames per retro_run, so _SNDRAWLEN falls at the
 * device rate against the frontend's clock. Samples are clamped to [-1, 1],
 * scaled by 32767 and rounded half away from zero to 16 bits.
 * Input: the keyboard callback's keys as USB HID usages, the pointer and the
 * mouse buttons as mouse events, and the RetroPad in port 1 as a controller
 * numbered as qb64pe numbers an Xbox 360 pad under Linux's xpad driver,
 * which SSS knows (src/3d/input.bas, tests/input/pads/xbox360_xpad.txt):
 *   buttons 1 A (RetroPad B), 2 B (A), 3 X (Y), 4 Y (X), 5 LB (L), 6 RB (R),
 *   7 Back (Select), 8 Start, 9 Guide (none), 10 LS (L3), 11 RS (R3);
 *   axes 1, 2 the left stick, 3 the left trigger (L2), 4, 5 the right
 *   stick, 6 the right trigger (R2), 7, 8 the d-pad.
 * Like libstem, a controller reports nothing until a value changes.
 * Files: the program's directory (where relative paths resolve, the
 * executable's directory of a desktop build) is the content's directory;
 * the directory it starts in (_STARTDIR$) is <save directory>/<core name>/.
 * A content file whose name ends in ".args" holds the program's
 * command-line arguments, one per line. The program reads no console
 * input: a line read is the end of input.
 * The end: END, SYSTEM or an error ends the program and asks the frontend to
 * shut down; unloading the game ends a program still running as SYSTEM
 * would. A core runs its program once per process.
 *
 * libretro.h is the libretro API header, vendored unchanged from
 * github.com/libretro/libretro-common, include/libretro.h at commit
 * ae22debd425c33fe355ac2e51d9a140d7e8b3fa6 (MIT licence, at its top).
 */
#define _XOPEN_SOURCE 700
#include "../../platform.h"
#include "../../gfx/qbrt_gfx.h"
#include "layer.h"
#include "../voices.h"
#include "libretro.h"

#include <errno.h>
#include <limits.h>
#ifndef PATH_MAX
/* vitasdk's <limits.h> is GCC's own, which leaves out newlib's */
#include <sys/syslimits.h>
#endif
#include <pthread.h>
#include <stdarg.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/stat.h>
#include <unistd.h>
#ifdef _WIN32
#include "../headless/win32.h"
#endif

/* The core's name: name.c, compiled per program by scripts/libretro-core.sh. */
extern const char qbrt_libretro_name[];

#define FPS 60
#define FRAME_NS (1000000000u / FPS)
#define AUDIO_RATE 48000
#define FRAME_AUDIO (AUDIO_RATE / FPS)
#define BASE_W 640
#define BASE_H 480
#define MAX_W 1920
#define MAX_H 1200
#define PAD_ID (1 << 21) /* apart from QBRT_PADS ids and the sdl2 backend's */
#define PAD_BUTTONS 11
#define PAD_AXES 8

static retro_environment_t env_cb;
static retro_video_refresh_t video_cb;
static retro_audio_sample_batch_t audio_batch_cb;
static retro_input_poll_t input_poll_cb;
static retro_input_state_t input_state_cb;
static retro_log_printf_t log_cb;

/* ---- the host side's state ------------------------------------------------ */

static int started, finished, shutdown_sent, exit_code;
static char start_cwd[PATH_MAX];
static char *exe_path, *start_dir;
static int prog_argc;
static char **prog_argv;
static unsigned geom_w = BASE_W, geom_h = BASE_H, max_w = MAX_W, max_h = MAX_H;
static int shown; /* a frame has gone to video_cb */
static int can_dupe;
static uint32_t *black;
static unsigned pad_device = RETRO_DEVICE_JOYPAD;
static int pad_attached;
static float pad_buttons[PAD_BUTTONS], pad_axes[PAD_AXES];
static int ptr_x = INT_MIN, ptr_y = INT_MIN, mouse_down[3];

/* ---- staged between the two sides ----------------------------------------- */

static uint32_t *frame_px;
static int frame_w, frame_h, frame_new;
/* The staged frame came from _AUTODISPLAY's clock, not from the program; with
 * QBRT_LIBRETRO_MARK_AUTODISPLAY set the core logs AUTODISPLAY_MARK before
 * showing one, so the test frontend can leave it out of the frames it
 * compares with the headless backend's, which has no such frames. */
static int frame_auto, mark_auto;
#define AUTODISPLAY_MARK "autodisplay frame\n"
static size_t frame_cap;
static uint64_t last_stage_ns;

static voices_queues audio;

static int wait_pending; /* the program's next sleep ends at wait_deadline */
static uint64_t wait_deadline;

#define EVQ_SIZE 1024
static pthread_mutex_t evq_mu = PTHREAD_MUTEX_INITIALIZER;
static qbrt_input_event evq[EVQ_SIZE];
static size_t evq_head, evq_n;
static qbrt_pad_event padq[256];
static size_t padq_head, padq_n;

static unsigned char keys_down[0x100]; /* by HID usage */
static int key_mods;                   /* the frontend's lock state */

static void say(enum retro_log_level level, const char *fmt, ...) {
    char buf[512];
    va_list ap;
    va_start(ap, fmt);
    vsnprintf(buf, sizeof buf, fmt, ap);
    va_end(ap);
    if (log_cb)
        log_cb(level, "%s", buf);
    else
        fputs(buf, stderr);
}

static void *xmalloc(size_t n) {
    void *p = malloc(n ? n : 1);
    if (!p)
        abort();
    return p;
}

static char *xstrdup(const char *s) {
    char *p = xmalloc(strlen(s) + 1);
    strcpy(p, s);
    return p;
}

static void ev_push(const qbrt_input_event *ev) {
    pthread_mutex_lock(&evq_mu);
    if (evq_n < EVQ_SIZE) {
        evq[(evq_head + evq_n) % EVQ_SIZE] = *ev;
        evq_n++;
    }
    pthread_mutex_unlock(&evq_mu);
}

static void pad_push(int type, int index, float value) {
    qbrt_pad_event *ev;
    if (padq_n == sizeof padq / sizeof padq[0])
        return;
    ev = &padq[(padq_head + padq_n) % (sizeof padq / sizeof padq[0])];
    memset(ev, 0, sizeof *ev);
    ev->type = type;
    ev->pad = PAD_ID;
    ev->index = index;
    ev->value = value;
    if (type == QBRT_PAD_ADDED) {
        ev->name = "Microsoft X-Box 360 pad";
        ev->buttons = PAD_BUTTONS;
        ev->axes = PAD_AXES;
        ev->vendor = 0x045e;
        ev->product = 0x028e;
    }
    padq_n++;
}

/* ---- the program side: platform calls ------------------------------------- */

void qbrt_plat_init(int argc, char **argv) {
    if (start_dir && chdir(start_dir) != 0)
        say(RETRO_LOG_WARN, "%s: cannot enter %s: %s\n", qbrt_libretro_name, start_dir, strerror(errno));
    qbrt_headless_init(argc, argv);
}

const char *qbrt_plat_argv(int i) {
    return i == 0 ? exe_path : qbrt_headless_argv(i);
}

/* A core has no console input: the line read gives the end of input at once,
 * so it is always ready and never reads the frontend's descriptor 0
 * (docs/adr/1223-*.md). */
int qbrt_plat_console_line_ready(uint64_t wait_ns) {
    (void)wait_ns;
    return 1;
}

long qbrt_plat_console_read_line(char *buf, size_t cap) {
    (void)buf;
    (void)cap;
    return -1;
}

static void stage_frame(const uint32_t *px, int w, int h) {
    size_t n = (size_t)w * (size_t)h;
    if (w <= 0 || h <= 0)
        return;
    if (n > frame_cap) {
        free(frame_px);
        frame_px = xmalloc(n * sizeof *frame_px);
        frame_cap = n;
    }
    memcpy(frame_px, px, n * sizeof *frame_px);
    frame_w = w;
    frame_h = h;
    frame_new = 1;
}

void qbrt_plat_present_frame(const uint32_t *bgra, int w, int h) {
    const uint32_t *px;
    int pw, ph, autodisp;
    qbrt_headless_present_frame(bgra, w, h);
    if (!qbrt_gfx_window_page(&px, &pw, &ph, &autodisp))
        return;
    stage_frame(bgra, w, h);
    frame_auto = 0;
    last_stage_ns = qbrt_headless_time_ns();
}

void qbrt_plat_present_window(const uint32_t *bgra, int w, int h) {
    stage_frame(bgra, w, h);
    frame_auto = 0;
    last_stage_ns = qbrt_headless_time_ns();
}

static void auto_display(uint64_t now) {
    const uint32_t *px;
    int w, h, autodisp;
    if (now - last_stage_ns < FRAME_NS)
        return;
    if (qbrt_gfx_window_page(&px, &w, &h, &autodisp) && autodisp) {
        stage_frame(px, w, h);
        frame_auto = 1;
        last_stage_ns = now;
    }
}

uint64_t qbrt_plat_time_ns(void) {
    uint64_t now = qbrt_headless_time_ns();
    auto_display(now);
    return now;
}

/* A wait the host has let start already ends at its deadline, counted from
 * the yield, not from now (retro_run). */
void qbrt_plat_sleep_ns(uint64_t ns) {
    if (wait_pending) {
        uint64_t now = qbrt_headless_time_ns();
        wait_pending = 0;
        ns = wait_deadline > now ? wait_deadline - now : 0;
    }
    if (ns)
        qbrt_headless_sleep_ns(ns);
    auto_display(qbrt_headless_time_ns());
}

/* The frontend's pointer arrives as a screen pixel (pointer_pixel), whatever the
 * size of the window that the program reads under $RESIZE:STRETCH (docs/adr/1701-*.md). */
int qbrt_plat_screen_place(int32_t *x1, int32_t *y1, float *x_scale, float *y_scale) {
    *x1 = 0;
    *y1 = 0;
    *x_scale = 1.0f;
    *y_scale = 1.0f;
    return 1;
}

int qbrt_plat_poll_input(qbrt_input_event *ev) {
    int got = 0;
    pthread_mutex_lock(&evq_mu);
    if (evq_n) {
        *ev = evq[evq_head];
        evq_head = (evq_head + 1) % EVQ_SIZE;
        evq_n--;
        got = 1;
    }
    pthread_mutex_unlock(&evq_mu);
    return got || qbrt_headless_poll_input(ev);
}

/* The frontend's keys can always arrive. */
int qbrt_plat_key_can_arrive(void) {
    return 1;
}

int qbrt_plat_pad_poll(qbrt_pad_event *ev) {
    if (padq_n) {
        *ev = padq[padq_head];
        padq_head = (padq_head + 1) % (sizeof padq / sizeof padq[0]);
        padq_n--;
        return 1;
    }
    return qbrt_headless_pad_poll(ev);
}

size_t qbrt_plat_push_audio(const float *samples, size_t frames, int rate) {
    (void)rate;
    qbrt_headless_push_audio(samples, frames, AUDIO_RATE);
    voices_link(&audio, VOICES_RAW, voices_make(samples, frames));
    voices_free(voices_take_used(&audio));
    return frames;
}

int qbrt_plat_audio_live(void) {
    return 1;
}

void qbrt_plat_push_voices(const qbrt_plat_voice voices[QBRT_AUDIO_VOICES], int rate) {
    (void)rate;
    qbrt_headless_audio_drain_realtime(); /* QBRT_AUDIO_WAV has a voice where the clock says it is heard */
    qbrt_headless_push_voices(voices, AUDIO_RATE);
    for (int v = 0; v < QBRT_AUDIO_VOICES; v++)
        voices_link(&audio, v, voices_make(voices[v].samples, voices[v].frames));
    voices_free(voices_take_used(&audio));
}

int qbrt_plat_audio_rate(void) {
    return AUDIO_RATE;
}

size_t qbrt_plat_audio_queued(void) {
    return audio.frames[VOICES_RAW];
}

/* ---- the host side: input ------------------------------------------------- */

static int hid_usage(unsigned k) {
    static const struct {
        unsigned short key;
        unsigned char usage;
    } map[] = {
        {RETROK_RETURN, 0x28}, {RETROK_ESCAPE, 0x29}, {RETROK_BACKSPACE, 0x2A}, {RETROK_TAB, 0x2B},
        {RETROK_SPACE, 0x2C}, {RETROK_MINUS, 0x2D}, {RETROK_EQUALS, 0x2E}, {RETROK_LEFTBRACKET, 0x2F},
        {RETROK_RIGHTBRACKET, 0x30}, {RETROK_BACKSLASH, 0x31}, {RETROK_SEMICOLON, 0x33},
        {RETROK_QUOTE, 0x34}, {RETROK_BACKQUOTE, 0x35}, {RETROK_COMMA, 0x36}, {RETROK_PERIOD, 0x37},
        {RETROK_SLASH, 0x38}, {RETROK_CAPSLOCK, 0x39}, {RETROK_PRINT, 0x46}, {RETROK_SCROLLOCK, 0x47},
        {RETROK_PAUSE, 0x48}, {RETROK_INSERT, 0x49}, {RETROK_HOME, 0x4A}, {RETROK_PAGEUP, 0x4B},
        {RETROK_DELETE, 0x4C}, {RETROK_END, 0x4D}, {RETROK_PAGEDOWN, 0x4E}, {RETROK_RIGHT, 0x4F},
        {RETROK_LEFT, 0x50}, {RETROK_DOWN, 0x51}, {RETROK_UP, 0x52}, {RETROK_NUMLOCK, 0x53},
        {RETROK_KP_DIVIDE, 0x54}, {RETROK_KP_MULTIPLY, 0x55}, {RETROK_KP_MINUS, 0x56},
        {RETROK_KP_PLUS, 0x57}, {RETROK_KP_ENTER, 0x58}, {RETROK_KP0, 0x62}, {RETROK_KP_PERIOD, 0x63},
        {RETROK_OEM_102, 0x64}, {RETROK_MENU, 0x65}, {RETROK_KP_EQUALS, 0x67},
        {RETROK_LCTRL, 0xE0}, {RETROK_LSHIFT, 0xE1}, {RETROK_LALT, 0xE2}, {RETROK_LSUPER, 0xE3},
        {RETROK_RCTRL, 0xE4}, {RETROK_RSHIFT, 0xE5}, {RETROK_RALT, 0xE6}, {RETROK_RSUPER, 0xE7},
    };
    size_t i;
    if (k >= RETROK_a && k <= RETROK_z)
        return 0x04 + (int)(k - RETROK_a);
    if (k >= RETROK_1 && k <= RETROK_9)
        return 0x1E + (int)(k - RETROK_1);
    if (k == RETROK_0)
        return 0x27;
    if (k >= RETROK_F1 && k <= RETROK_F12)
        return 0x3A + (int)(k - RETROK_F1);
    if (k >= RETROK_F13 && k <= RETROK_F15)
        return 0x68 + (int)(k - RETROK_F13);
    if (k >= RETROK_KP1 && k <= RETROK_KP9)
        return 0x59 + (int)(k - RETROK_KP1);
    for (i = 0; i < sizeof map / sizeof map[0]; i++)
        if (map[i].key == k)
            return map[i].usage;
    return 0;
}

static int held_mods(void) {
    int m = 0;
    if (keys_down[0xE0] || keys_down[0xE4])
        m |= QBRT_MOD_CTRL;
    if (keys_down[0xE1] || keys_down[0xE5])
        m |= QBRT_MOD_SHIFT;
    if (keys_down[0xE2] || keys_down[0xE6])
        m |= QBRT_MOD_ALT;
    if (key_mods & RETROKMOD_CAPSLOCK)
        m |= QBRT_MOD_CAPS;
    if (key_mods & RETROKMOD_NUMLOCK)
        m |= QBRT_MOD_NUM;
    return m;
}

static void key_push(int usage, int down) {
    qbrt_input_event ev;
    memset(&ev, 0, sizeof ev);
    ev.type = QBRT_EV_KEY;
    ev.code = usage;
    ev.value = down;
    ev.mods = held_mods();
    keys_down[usage] = (unsigned char)down;
    ev_push(&ev);
}

/* A key held down that repeats is a release and a press (platform.h); the
 * modifier keys do not repeat (the sdl2 backend's key_event). */
static void RETRO_CALLCONV keyboard_cb(bool down, unsigned keycode, uint32_t character, uint16_t key_modifiers) {
    int usage = hid_usage(keycode);
    (void)character;
    pthread_mutex_lock(&evq_mu);
    key_mods = key_modifiers;
    pthread_mutex_unlock(&evq_mu);
    if (!usage)
        return;
    if (down && keys_down[usage]) {
        if (usage >= 0xE0)
            return;
        key_push(usage, 0);
    }
    if (!down && !keys_down[usage])
        return;
    key_push(usage, down);
}

/* The pointer as a screen pixel: the frontend gives -0x7fff to 0x7fff across
 * the shown frame. */
static int pointer_pixel(int v, int size) {
    long p = ((long)v + 0x7fff) * size / 0xfffe;
    return p < 0 ? 0 : p >= size ? size - 1 : (int)p;
}

static void mouse_push(int type, int code, int value) {
    qbrt_input_event ev;
    memset(&ev, 0, sizeof ev);
    ev.type = type;
    ev.code = code;
    ev.value = value;
    ev.x = pointer_pixel(ptr_x == INT_MIN ? 0 : ptr_x, frame_w > 0 ? frame_w : (int)geom_w);
    ev.y = pointer_pixel(ptr_y == INT_MIN ? 0 : ptr_y, frame_h > 0 ? frame_h : (int)geom_h);
    ev_push(&ev);
}

static void mouse_input(void) {
    static const unsigned ids[3] = {RETRO_DEVICE_ID_MOUSE_LEFT, RETRO_DEVICE_ID_MOUSE_MIDDLE, RETRO_DEVICE_ID_MOUSE_RIGHT};
    int x = input_state_cb(0, RETRO_DEVICE_POINTER, 0, RETRO_DEVICE_ID_POINTER_X);
    int y = input_state_cb(0, RETRO_DEVICE_POINTER, 0, RETRO_DEVICE_ID_POINTER_Y);
    int i;
    if (ptr_x == INT_MIN) {
        ptr_x = x;
        ptr_y = y;
    } else if (x != ptr_x || y != ptr_y) {
        ptr_x = x;
        ptr_y = y;
        mouse_push(QBRT_EV_MOUSE_MOVE, 0, 0);
    }
    for (i = 0; i < 3; i++) {
        int d = input_state_cb(0, RETRO_DEVICE_MOUSE, 0, ids[i]) != 0;
        if (d != mouse_down[i]) {
            mouse_down[i] = d;
            mouse_push(QBRT_EV_MOUSE_BUTTON, i + 1, d);
        }
    }
    if (input_state_cb(0, RETRO_DEVICE_MOUSE, 0, RETRO_DEVICE_ID_MOUSE_WHEELUP)) {
        mouse_push(QBRT_EV_MOUSE_BUTTON, 4, 1);
        mouse_push(QBRT_EV_MOUSE_BUTTON, 4, 0);
    }
    if (input_state_cb(0, RETRO_DEVICE_MOUSE, 0, RETRO_DEVICE_ID_MOUSE_WHEELDOWN)) {
        mouse_push(QBRT_EV_MOUSE_BUTTON, 5, 1);
        mouse_push(QBRT_EV_MOUSE_BUTTON, 5, 0);
    }
}

/* libstem's scaling of an evdev value (runtime/backends/sdl2/pads.c). */
static float scaled(int value, int min, int max) {
    return (value - min) / (float)(max - min) * 2.0f - 1.0f;
}

static float trigger(unsigned id) {
    int v = input_state_cb(0, RETRO_DEVICE_ANALOG, RETRO_DEVICE_INDEX_ANALOG_BUTTON, id);
    if (v == 0 && input_state_cb(0, RETRO_DEVICE_JOYPAD, 0, id))
        v = 0x7fff;
    if (v < 0)
        v = 0;
    return scaled(v * 255 / 0x7fff, 0, 255); /* xpad: 0 to 255 */
}

static float stick(unsigned index, unsigned id) {
    return scaled(input_state_cb(0, RETRO_DEVICE_ANALOG, index, id), -32768, 32767);
}

static void pad_input(void) {
    static const int button_ids[PAD_BUTTONS] = {
        RETRO_DEVICE_ID_JOYPAD_B, RETRO_DEVICE_ID_JOYPAD_A, RETRO_DEVICE_ID_JOYPAD_Y,
        RETRO_DEVICE_ID_JOYPAD_X, RETRO_DEVICE_ID_JOYPAD_L, RETRO_DEVICE_ID_JOYPAD_R,
        RETRO_DEVICE_ID_JOYPAD_SELECT, RETRO_DEVICE_ID_JOYPAD_START, -1,
        RETRO_DEVICE_ID_JOYPAD_L3, RETRO_DEVICE_ID_JOYPAD_R3,
    };
    float b[PAD_BUTTONS], a[PAD_AXES];
    int i;
    int want = pad_device == RETRO_DEVICE_JOYPAD || pad_device == RETRO_DEVICE_ANALOG;
    if (!want) {
        if (pad_attached) {
            pad_push(QBRT_PAD_REMOVED, 0, 0);
            pad_attached = 0;
        }
        return;
    }
    for (i = 0; i < PAD_BUTTONS; i++)
        b[i] = button_ids[i] >= 0 && input_state_cb(0, RETRO_DEVICE_JOYPAD, 0, (unsigned)button_ids[i]) ? 1.0f : 0.0f;
    a[0] = stick(RETRO_DEVICE_INDEX_ANALOG_LEFT, RETRO_DEVICE_ID_ANALOG_X);
    a[1] = stick(RETRO_DEVICE_INDEX_ANALOG_LEFT, RETRO_DEVICE_ID_ANALOG_Y);
    a[2] = trigger(RETRO_DEVICE_ID_JOYPAD_L2);
    a[3] = stick(RETRO_DEVICE_INDEX_ANALOG_RIGHT, RETRO_DEVICE_ID_ANALOG_X);
    a[4] = stick(RETRO_DEVICE_INDEX_ANALOG_RIGHT, RETRO_DEVICE_ID_ANALOG_Y);
    a[5] = trigger(RETRO_DEVICE_ID_JOYPAD_R2);
    a[6] = (float)((input_state_cb(0, RETRO_DEVICE_JOYPAD, 0, RETRO_DEVICE_ID_JOYPAD_RIGHT) != 0) -
                   (input_state_cb(0, RETRO_DEVICE_JOYPAD, 0, RETRO_DEVICE_ID_JOYPAD_LEFT) != 0));
    a[7] = (float)((input_state_cb(0, RETRO_DEVICE_JOYPAD, 0, RETRO_DEVICE_ID_JOYPAD_DOWN) != 0) -
                   (input_state_cb(0, RETRO_DEVICE_JOYPAD, 0, RETRO_DEVICE_ID_JOYPAD_UP) != 0));
    if (!pad_attached) {
        pad_push(QBRT_PAD_ADDED, 0, 0);
        pad_attached = 1;
    } else {
        for (i = 0; i < PAD_BUTTONS; i++)
            if (b[i] != pad_buttons[i])
                pad_push(QBRT_PAD_BUTTON, i, b[i]);
        for (i = 0; i < PAD_AXES; i++)
            if (a[i] != pad_axes[i])
                pad_push(QBRT_PAD_AXIS, i, a[i]);
    }
    memcpy(pad_buttons, b, sizeof b);
    memcpy(pad_axes, a, sizeof a);
}

/* ---- the host side: the libretro API -------------------------------------- */

RETRO_API unsigned retro_api_version(void) {
    return RETRO_API_VERSION;
}

RETRO_API void retro_set_environment(retro_environment_t cb) {
    bool no_game = true;
    struct retro_log_callback log;
    env_cb = cb;
    cb(RETRO_ENVIRONMENT_SET_SUPPORT_NO_GAME, &no_game);
    if (cb(RETRO_ENVIRONMENT_GET_LOG_INTERFACE, &log))
        log_cb = log.log;
}

RETRO_API void retro_set_video_refresh(retro_video_refresh_t cb) {
    video_cb = cb;
}

RETRO_API void retro_set_audio_sample(retro_audio_sample_t cb) {
    (void)cb;
}

RETRO_API void retro_set_audio_sample_batch(retro_audio_sample_batch_t cb) {
    audio_batch_cb = cb;
}

RETRO_API void retro_set_input_poll(retro_input_poll_t cb) {
    input_poll_cb = cb;
}

RETRO_API void retro_set_input_state(retro_input_state_t cb) {
    input_state_cb = cb;
}

RETRO_API void retro_init(void) {
}

RETRO_API void retro_deinit(void) {
}

RETRO_API void retro_get_system_info(struct retro_system_info *info) {
    memset(info, 0, sizeof *info);
    info->library_name = qbrt_libretro_name;
    info->library_version = "1";
    info->valid_extensions = NULL;
    info->need_fullpath = true;
    info->block_extract = true;
}

RETRO_API void retro_get_system_av_info(struct retro_system_av_info *info) {
    memset(info, 0, sizeof *info);
    info->geometry.base_width = geom_w;
    info->geometry.base_height = geom_h;
    info->geometry.max_width = max_w;
    info->geometry.max_height = max_h;
    info->timing.fps = FPS;
    info->timing.sample_rate = AUDIO_RATE;
}

RETRO_API void retro_set_controller_port_device(unsigned port, unsigned device) {
    if (port == 0)
        pad_device = device;
}

RETRO_API void retro_reset(void) {
    say(RETRO_LOG_WARN, "%s: a program cannot be restarted; reload the core\n", qbrt_libretro_name);
}

static char *dir_of(const char *path) {
    const char *slash = strrchr(path, '/');
    char *d;
    size_t n;
    if (!slash)
        return xstrdup(".");
    n = slash == path ? 1 : (size_t)(slash - path);
    d = xmalloc(n + 1);
    memcpy(d, path, n);
    d[n] = 0;
    return d;
}

static char *join(const char *a, const char *b) {
    char *p = xmalloc(strlen(a) + strlen(b) + 2);
    sprintf(p, "%s/%s", a, b);
    return p;
}

static char *absolute(const char *path) {
    char buf[PATH_MAX];
    if (realpath(path, buf))
        return xstrdup(buf);
    return xstrdup(path);
}

static void add_arg(const char *a) {
    char **v = realloc(prog_argv, (size_t)(prog_argc + 2) * sizeof *v);
    if (!v)
        abort();
    prog_argv = v;
    prog_argv[prog_argc++] = xstrdup(a);
    prog_argv[prog_argc] = NULL;
}

static int read_args(const char *path) {
    char line[4096];
    FILE *f = fopen(path, "r");
    if (!f)
        return -1;
    while (fgets(line, sizeof line, f)) {
        line[strcspn(line, "\r\n")] = 0;
        if (line[0])
            add_arg(line);
    }
    fclose(f);
    return 0;
}

static int ends_with(const char *s, const char *tail) {
    size_t n = strlen(s), t = strlen(tail);
    return n >= t && !strcmp(s + n - t, tail);
}

RETRO_API bool retro_load_game(const struct retro_game_info *game) {
    enum retro_pixel_format fmt = RETRO_PIXEL_FORMAT_XRGB8888;
    struct retro_keyboard_callback kb;
    const char *save = NULL;
    char *program_dir;
    static const struct retro_input_descriptor desc[] = {
        {0, RETRO_DEVICE_JOYPAD, 0, RETRO_DEVICE_ID_JOYPAD_B, "A (button 1)"},
        {0, RETRO_DEVICE_JOYPAD, 0, RETRO_DEVICE_ID_JOYPAD_A, "B (button 2)"},
        {0, RETRO_DEVICE_JOYPAD, 0, RETRO_DEVICE_ID_JOYPAD_Y, "X (button 3)"},
        {0, RETRO_DEVICE_JOYPAD, 0, RETRO_DEVICE_ID_JOYPAD_X, "Y (button 4)"},
        {0, RETRO_DEVICE_JOYPAD, 0, RETRO_DEVICE_ID_JOYPAD_L, "LB (button 5)"},
        {0, RETRO_DEVICE_JOYPAD, 0, RETRO_DEVICE_ID_JOYPAD_R, "RB (button 6)"},
        {0, RETRO_DEVICE_JOYPAD, 0, RETRO_DEVICE_ID_JOYPAD_SELECT, "Back (button 7)"},
        {0, RETRO_DEVICE_JOYPAD, 0, RETRO_DEVICE_ID_JOYPAD_START, "Start (button 8)"},
        {0, RETRO_DEVICE_JOYPAD, 0, RETRO_DEVICE_ID_JOYPAD_L3, "LS (button 10)"},
        {0, RETRO_DEVICE_JOYPAD, 0, RETRO_DEVICE_ID_JOYPAD_R3, "RS (button 11)"},
        {0, RETRO_DEVICE_JOYPAD, 0, RETRO_DEVICE_ID_JOYPAD_L2, "LT (axis 3)"},
        {0, RETRO_DEVICE_JOYPAD, 0, RETRO_DEVICE_ID_JOYPAD_R2, "RT (axis 6)"},
        {0, RETRO_DEVICE_JOYPAD, 0, RETRO_DEVICE_ID_JOYPAD_UP, "D-pad up (axis 8)"},
        {0, RETRO_DEVICE_JOYPAD, 0, RETRO_DEVICE_ID_JOYPAD_DOWN, "D-pad down (axis 8)"},
        {0, RETRO_DEVICE_JOYPAD, 0, RETRO_DEVICE_ID_JOYPAD_LEFT, "D-pad left (axis 7)"},
        {0, RETRO_DEVICE_JOYPAD, 0, RETRO_DEVICE_ID_JOYPAD_RIGHT, "D-pad right (axis 7)"},
        {0, RETRO_DEVICE_ANALOG, RETRO_DEVICE_INDEX_ANALOG_LEFT, RETRO_DEVICE_ID_ANALOG_X, "Left stick X (axis 1)"},
        {0, RETRO_DEVICE_ANALOG, RETRO_DEVICE_INDEX_ANALOG_LEFT, RETRO_DEVICE_ID_ANALOG_Y, "Left stick Y (axis 2)"},
        {0, RETRO_DEVICE_ANALOG, RETRO_DEVICE_INDEX_ANALOG_RIGHT, RETRO_DEVICE_ID_ANALOG_X, "Right stick X (axis 4)"},
        {0, RETRO_DEVICE_ANALOG, RETRO_DEVICE_INDEX_ANALOG_RIGHT, RETRO_DEVICE_ID_ANALOG_Y, "Right stick Y (axis 5)"},
        {0, 0, 0, 0, NULL},
    };
    if (started) {
        say(RETRO_LOG_ERROR, "%s: the program has run in this process already\n", qbrt_libretro_name);
        return false;
    }
    if (!env_cb(RETRO_ENVIRONMENT_SET_PIXEL_FORMAT, &fmt)) {
        say(RETRO_LOG_ERROR, "%s: the frontend has no XRGB8888\n", qbrt_libretro_name);
        return false;
    }
    if (!getcwd(start_cwd, sizeof start_cwd))
        start_cwd[0] = 0;
    mark_auto = getenv("QBRT_LIBRETRO_MARK_AUTODISPLAY") != NULL;
    if (!env_cb(RETRO_ENVIRONMENT_GET_SAVE_DIRECTORY, &save) || !save || !*save)
        save = NULL;
    if (game && game->path && *game->path) {
        char *content = absolute(game->path);
        program_dir = dir_of(content);
        if (ends_with(content, ".args") && read_args(content) != 0) {
            say(RETRO_LOG_ERROR, "%s: cannot read %s\n", qbrt_libretro_name, content);
            return false;
        }
        free(content);
    } else {
        program_dir = NULL;
    }
    if (save) {
        char *base = absolute(save);
        start_dir = join(base, qbrt_libretro_name);
        free(base);
        if (mkdir(start_dir, 0777) != 0 && errno != EEXIST) {
            say(RETRO_LOG_WARN, "%s: cannot make %s: %s\n", qbrt_libretro_name, start_dir, strerror(errno));
            free(start_dir);
            start_dir = NULL;
        }
    }
    if (!start_dir)
        start_dir = xstrdup(program_dir ? program_dir : (start_cwd[0] ? start_cwd : "."));
    if (!program_dir)
        program_dir = xstrdup(start_dir);
    exe_path = join(program_dir, qbrt_libretro_name);
    free(program_dir);
    {
        /* argv[0], then the arguments read from the content file */
        char **v = xmalloc((size_t)(prog_argc + 2) * sizeof *v);
        int i;
        v[0] = exe_path;
        for (i = 0; i < prog_argc; i++)
            v[i + 1] = prog_argv[i];
        v[prog_argc + 1] = NULL;
        free(prog_argv);
        prog_argv = v;
        prog_argc++;
    }
    kb.callback = keyboard_cb;
    env_cb(RETRO_ENVIRONMENT_SET_KEYBOARD_CALLBACK, &kb);
    env_cb(RETRO_ENVIRONMENT_SET_INPUT_DESCRIPTORS, (void *)desc);
    {
        bool dupe = false;
        if (env_cb(RETRO_ENVIRONMENT_GET_CAN_DUPE, &dupe))
            can_dupe = dupe;
    }
    if (qbrt_host_start(prog_argc, prog_argv) != 0) {
        say(RETRO_LOG_ERROR, "%s: cannot start the program thread\n", qbrt_libretro_name);
        return false;
    }
    started = 1;
    return true;
}

RETRO_API bool retro_load_game_special(unsigned type, const struct retro_game_info *info, size_t num) {
    (void)type;
    (void)info;
    (void)num;
    return false;
}

RETRO_API void retro_unload_game(void) {
    if (started && !finished) {
        exit_code = qbrt_host_stop();
        finished = 1;
    }
    if (start_cwd[0] && chdir(start_cwd) != 0)
        say(RETRO_LOG_WARN, "%s: cannot return to %s\n", qbrt_libretro_name, start_cwd);
}

static uint64_t now_ns(void) {
    return qbrt_headless_time_ns();
}

/* Step the program for at most about one frame of the frontend's time. */
static void run_program(void) {
    uint64_t t0 = now_ns(), now;
    qbrt_host_step_info st;
    if (wait_pending && wait_deadline > t0 + FRAME_NS)
        return; /* still waiting: the program sleeps the rest once it is near */
    for (;;) {
        qbrt_host_step(&st);
        if (st.kind == QBRT_STEP_FINISHED) {
            finished = 1;
            exit_code = st.exit_code;
            qbrt_host_stop();
            return;
        }
        if (st.kind == QBRT_STEP_FRAME)
            return;
        now = now_ns();
        if (st.kind == QBRT_STEP_WAIT) {
            if (st.wait_ns == QBRT_WAIT_INPUT)
                continue; /* the line read gives the end of input at once */
            wait_deadline = now + st.wait_ns;
            wait_pending = 1;
            if (wait_deadline > t0 + FRAME_NS)
                return;
            continue;
        }
        if (now - t0 >= FRAME_NS)
            return;
    }
}

static int16_t sample16(float f) {
    float v;
    if (!(f == f))
        return 0;
    if (f > 1.0f)
        f = 1.0f;
    if (f < -1.0f)
        f = -1.0f;
    v = f * 32767.0f;
    return (int16_t)(v < 0 ? v - 0.5f : v + 0.5f);
}

static void play_audio(void) {
    float mixed[2 * 1024];
    int16_t buf[2 * 1024];
    size_t n = 0, done = 0;
    for (int q = 0; q < VOICES_QUEUES; q++)
        if (audio.frames[q] > n)
            n = audio.frames[q];
    if (!finished && n > FRAME_AUDIO)
        n = FRAME_AUDIO;
    while (done < n) {
        size_t k = n - done, i, sent = 0;
        if (k > 1024)
            k = 1024;
        voices_read(&audio, mixed, k);
        for (i = 0; i < k * 2; i++)
            buf[i] = sample16(mixed[i]);
        while (sent < k) {
            size_t took = audio_batch_cb(buf + sent * 2, k - sent);
            if (!took)
                break;
            sent += took;
        }
        done += k;
    }
}

static void show_frame(void) {
    if (frame_new) {
        unsigned w = (unsigned)frame_w, h = (unsigned)frame_h;
        frame_new = 0;
        if (w != geom_w || h != geom_h) {
            geom_w = w;
            geom_h = h;
            if (w > max_w || h > max_h) {
                struct retro_system_av_info av;
                if (w > max_w)
                    max_w = w;
                if (h > max_h)
                    max_h = h;
                retro_get_system_av_info(&av);
                env_cb(RETRO_ENVIRONMENT_SET_SYSTEM_AV_INFO, &av);
            } else {
                struct retro_game_geometry g;
                memset(&g, 0, sizeof g);
                g.base_width = w;
                g.base_height = h;
                g.max_width = max_w;
                g.max_height = max_h;
                env_cb(RETRO_ENVIRONMENT_SET_GEOMETRY, &g);
            }
        }
        if (frame_auto && mark_auto && log_cb)
            log_cb(RETRO_LOG_DEBUG, AUTODISPLAY_MARK);
        video_cb(frame_px, w, h, (size_t)w * 4);
        shown = 1;
        return;
    }
    if (shown) {
        video_cb(can_dupe ? NULL : frame_px, (unsigned)frame_w, (unsigned)frame_h, (size_t)frame_w * 4);
        return;
    }
    if (!black)
        black = calloc((size_t)geom_w * geom_h, sizeof *black);
    if (black)
        video_cb(black, geom_w, geom_h, (size_t)geom_w * 4);
}

RETRO_API void retro_run(void) {
    input_poll_cb();
    if (started && !finished) {
        pad_input();
        mouse_input();
        run_program();
    }
    show_frame();
    play_audio();
    if (finished && !shutdown_sent) {
        shutdown_sent = 1;
        say(RETRO_LOG_INFO, "%s: the program ended with status %d\n", qbrt_libretro_name, exit_code);
        env_cb(RETRO_ENVIRONMENT_SHUTDOWN, NULL);
    }
}

RETRO_API size_t retro_serialize_size(void) {
    return 0;
}

RETRO_API bool retro_serialize(void *data, size_t size) {
    (void)data;
    (void)size;
    return false;
}

RETRO_API bool retro_unserialize(const void *data, size_t size) {
    (void)data;
    (void)size;
    return false;
}

RETRO_API void retro_cheat_reset(void) {
}

RETRO_API void retro_cheat_set(unsigned index, bool enabled, const char *code) {
    (void)index;
    (void)enabled;
    (void)code;
}

RETRO_API unsigned retro_get_region(void) {
    return RETRO_REGION_NTSC;
}

RETRO_API void *retro_get_memory_data(unsigned id) {
    (void)id;
    return NULL;
}

RETRO_API size_t retro_get_memory_size(unsigned id) {
    (void)id;
    return 0;
}
