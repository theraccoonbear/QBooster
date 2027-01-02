/*
 * headless backend: console programs and tests without a display.
 *
 * Console text, time, files and storage. There is no window: it is never
 * shown, full screen is never applied, there is no mouse and no close
 * request, and there are no game controllers. Presented frames and pushed
 * audio are dropped and no controller is attached unless the environment
 * asks for them (docs/adr/1047-*.md, runtime/gfx/README.md):
 *   QBRT_FRAME_DIR=DIR     write presented frames as DIR/frame-NNNNNN.png
 *   QBRT_FRAME_EVERY=N     only every Nth frame, counting from frame 0
 *   QBRT_AUDIO_WAV=FILE    write pushed audio to FILE (stereo 32-bit float WAV)
 *   QBRT_AUDIO_DRAIN=MODE  never (the default: the audio queue only grows) or
 *                          realtime (it plays at the device rate against the
 *                          clock; docs/adr/0005-*.md)
 *   QBRT_PADS=FILE         game controllers and their input, from an event
 *                          script (qbrt_plat_pad_poll below)
 *   QBRT_SLEEP_GRAIN_MS=N  every sleep is rounded up to the next whole
 *                          multiple of N ms above it: a host whose sleep is
 *                          coarse, for tests (docs/adr/1238-*.md)
 * A relative DIR or FILE is taken from the directory the program was
 * started in.
 *
 * The sdl2 backend compiles this file again with some of its calls renamed
 * and puts a window over them (runtime/backends/sdl2/layer.h).
 */
#define _XOPEN_SOURCE 700
#include "../../platform.h"
#include "../../gfx/qbrt_gfx.h"

#include <dirent.h>
#include <errno.h>
#include <limits.h>
#ifndef PATH_MAX
/* vitasdk's <limits.h> is GCC's own, which leaves out newlib's */
#include <sys/syslimits.h>
#endif
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/stat.h>
#if defined(__linux__) || defined(__APPLE__) || defined(__EMSCRIPTEN__)
#include <sys/statvfs.h>
#endif
#include <sys/types.h>
#include <time.h>
#include <unistd.h>
#ifdef _WIN32
#include "win32.h"
#else
#include <sys/select.h>
#include <sys/time.h>
#include <sys/wait.h>
#endif
#ifdef __APPLE__
#include <TargetConditionals.h>
#define QBRT_IOS TARGET_OS_IPHONE
#else
#define QBRT_IOS 0
#endif
#if defined(__SWITCH__) || defined(__WIIU__)
#include <sys/iosupport.h>
#endif
#ifdef __EMSCRIPTEN__
#include <emscripten/syscalls.h>
#include <poll.h>
#endif

static int prog_argc;
static char **prog_argv;
static char exe_path[PATH_MAX];

#define AUDIO_RATE 48000

/* Frame and audio output (QBRT_FRAME_DIR, QBRT_FRAME_EVERY, QBRT_AUDIO_WAV). */
static char *frame_dir;
static unsigned long frame_every = 1, frame_count;
static FILE *wav;
static uint64_t wav_frames;
static uint32_t wav_rate = AUDIO_RATE; /* the rate of the frames pushed */
static int audio_realtime;             /* the queue drains against the clock */
static int audio_drain_mode = -1;      /* QBRT_AUDIO_DRAIN: -1 unset, 0 never, 1 realtime */
static uint64_t sleep_grain_ns;        /* QBRT_SLEEP_GRAIN_MS, in ns; 0: sleeps as asked */
static int64_t day_shift_ns;           /* QBRT_TIME_OF_DAY_MS: added to the time of day */

/* An environment path made absolute against the start directory, or NULL. */
static char *env_path(const char *name) {
    const char *v = getenv(name);
    char cwd[PATH_MAX], *p;
    size_t n;
    if (!v || !*v)
        return NULL;
#ifdef _WIN32
    int absolute = v[0] == '/' || v[0] == '\\' || (v[0] && v[1] == ':');
#else
    int absolute = v[0] == '/';
#endif
    if (absolute || !getcwd(cwd, sizeof cwd))
        cwd[0] = 0;
    n = strlen(cwd) + strlen(v) + 2;
    p = malloc(n);
    if (!p)
        abort();
    snprintf(p, n, "%s%s%s", cwd, cwd[0] ? "/" : "", v);
    return p;
}

static void output_fail(const char *what, const char *path) {
    fprintf(stderr, "headless: cannot write %s %s: %s\n", what, path, strerror(errno));
    exit(1);
}

static void put_le(unsigned char *b, uint32_t v, int n) {
    for (int i = 0; i < n; i++)
        b[i] = (unsigned char)(v >> (8 * i));
}

/* The 44-byte header of a WAVE_FORMAT_IEEE_FLOAT file: 2 channels, 32 bits,
 * the device rate, frames sample frames. */
static void wav_header(unsigned char *b, uint64_t frames) {
    uint32_t data = (uint32_t)(frames * 8);
    memcpy(b, "RIFF", 4);
    put_le(b + 4, 36 + data, 4);
    memcpy(b + 8, "WAVEfmt ", 8);
    put_le(b + 16, 16, 4);
    put_le(b + 20, 3, 2);
    put_le(b + 22, 2, 2);
    put_le(b + 24, wav_rate, 4);
    put_le(b + 28, wav_rate * 8, 4);
    put_le(b + 32, 8, 2);
    put_le(b + 34, 32, 2);
    memcpy(b + 36, "data", 4);
    put_le(b + 40, data, 4);
}

static char *wav_path;

static void wav_update(void) {
    unsigned char h[44];
    wav_header(h, wav_frames);
    if (fseek(wav, 0, SEEK_SET) || fwrite(h, 1, sizeof h, wav) != sizeof h || fseek(wav, 0, SEEK_END) || fflush(wav))
        output_fail("audio", wav_path);
}

static void output_init(void) {
    const char *every = getenv("QBRT_FRAME_EVERY");
    if (every && *every) {
        char *end;
        errno = 0;
        frame_every = strtoul(every, &end, 10);
        if (errno || *end || frame_every == 0 || every[0] == '-') {
            fprintf(stderr, "headless: QBRT_FRAME_EVERY must be a positive integer, not %s\n", every);
            exit(2);
        }
    }
    const char *drain = getenv("QBRT_AUDIO_DRAIN");
    if (drain && *drain) {
        if (strcmp(drain, "realtime") == 0) {
            audio_drain_mode = audio_realtime = 1;
        } else if (strcmp(drain, "never") == 0) {
            audio_drain_mode = 0;
        } else {
            fprintf(stderr, "headless: QBRT_AUDIO_DRAIN must be never or realtime, not %s\n", drain);
            exit(2);
        }
    }
    const char *grain = getenv("QBRT_SLEEP_GRAIN_MS");
    if (grain && *grain) {
        char *end;
        unsigned long ms;
        errno = 0;
        ms = strtoul(grain, &end, 10);
        if (errno || *end || ms == 0 || ms > 1000 || grain[0] == '-') {
            fprintf(stderr, "headless: QBRT_SLEEP_GRAIN_MS must be an integer from 1 to 1000, not %s\n", grain);
            exit(2);
        }
        sleep_grain_ns = (uint64_t)ms * 1000000u;
    }
    const char *tod = getenv("QBRT_TIME_OF_DAY_MS");
    if (tod && *tod) {
        char *end;
        unsigned long ms;
        struct timespec ts;
        struct tm tmv;
        errno = 0;
        ms = strtoul(tod, &end, 10);
        if (errno || *end || ms >= 86400000u || tod[0] == '-') {
            fprintf(stderr, "headless: QBRT_TIME_OF_DAY_MS must be an integer from 0 to 86399999, not %s\n", tod);
            exit(2);
        }
        clock_gettime(CLOCK_REALTIME, &ts);
        localtime_r(&ts.tv_sec, &tmv);
        day_shift_ns = ((int64_t)ms - (int64_t)(tmv.tm_hour * 3600 + tmv.tm_min * 60 + tmv.tm_sec) * 1000) * 1000000 - ts.tv_nsec;
    }
    frame_dir = env_path("QBRT_FRAME_DIR");
    if (frame_dir && mkdir(frame_dir, 0777) && errno != EEXIST)
        output_fail("frames to", frame_dir);
    wav_path = env_path("QBRT_AUDIO_WAV");
    if (wav_path) {
        wav = fopen(wav_path, "w+b"); /* read too: a voice is added to what is there */
        if (!wav)
            output_fail("audio", wav_path);
        wav_update();
    }
}

static void pads_load(void);

void qbrt_plat_init(int argc, char **argv) {
    prog_argc = argc;
    prog_argv = argv;
    ssize_t n = -1;
#ifdef _WIN32
    qbrt_w32_binary_stdio();
    n = qbrt_w32_exe_path(exe_path, sizeof exe_path);
#elif !defined(__EMSCRIPTEN__) && !defined(__ANDROID__) && !defined(__vita__)
    /* under node (make TARGET=wasm) this is node itself; argv[0] is the program's .js file.
     * On Android it is the app process; argv[0] names the program in its storage (qbrt_android.c).
     * vitasdk's newlib has no readlink. */
    n = readlink("/proc/self/exe", exe_path, sizeof exe_path - 1);
#endif
    if (n > 0) {
        exe_path[n] = 0;
    } else if (argc > 0 && !realpath(argv[0], exe_path)) {
        snprintf(exe_path, sizeof exe_path, "%s", argv[0]);
    }
    output_init();
    pads_load();
}

void qbrt_plat_shutdown(void) {
    fflush(stdout);
    if (wav) {
        wav_update();
        if (fclose(wav))
            output_fail("audio", wav_path);
        wav = NULL;
    }
}

void qbrt_plat_console_write(const char *data, size_t len) {
    fwrite(data, 1, len, stdout);
}

void qbrt_plat_error_write(const char *data, size_t len) {
    fwrite(data, 1, len, stderr);
    fflush(stderr);
}

/* Console input: read from file descriptor 0 into a buffer of its own, so
 * that qbrt_plat_console_line_ready can tell without blocking whether a whole
 * line is there (docs/adr/1223-*.md). in_end: end of input or a read error. */
static char in_buf[4096];
static size_t in_len;
static int in_end;

static int in_has_line(void) {
    return in_end || in_len == sizeof in_buf || memchr(in_buf, '\n', in_len) != NULL;
}

#ifdef __EMSCRIPTEN__
/* Emscripten's select() and poll() go through __syscall_poll, an import that
 * suspends under Asyncify and JSPI even for a zero timeout; under Asyncify that
 * unwinds frames the program's ASYNCIFY_ONLY list does not instrument
 * (docs/adr/1064-*.md). The probe that never suspends is used instead, and
 * wait_ns is not kept: under node a synchronous wait could only busy-wait. */
static int in_wait(uint64_t wait_ns) {
    struct pollfd p;
    (void)wait_ns;
    p.fd = 0;
    p.events = POLLIN;
    p.revents = 0;
    return __syscall_poll_nonblocking(&p, 1);
}
#elif defined(_WIN32)
static int in_wait(uint64_t wait_ns) {
    return qbrt_w32_in_wait(wait_ns);
}
#else
/* >0 when descriptor 0 has input (or its end) within wait_ns, 0 when not, <0 on an error. */
static int in_wait(uint64_t wait_ns) {
    fd_set fds;
    struct timeval tv;
    int r;
    uint64_t s = wait_ns / 1000000000u;
    tv.tv_sec = s > 100000000u ? 100000000 : (time_t)s;
    tv.tv_usec = (suseconds_t)(wait_ns % 1000000000u / 1000u);
    FD_ZERO(&fds);
    FD_SET(0, &fds);
    do
        r = select(1, &fds, NULL, NULL, &tv);
    while (r < 0 && errno == EINTR);
    return r;
}
#endif

/* One read() into the buffer, after waiting up to wait_ns for input (none:
 * until there is some). Returns 0 when no input came in that time. */
static int in_fill(const uint64_t *wait_ns) {
    ssize_t n;
    if (wait_ns) {
        int r = in_wait(*wait_ns);
        if (r == 0)
            return 0;
        if (r < 0) {
            in_end = 1;
            return 1;
        }
    }
    do
        n = read(0, in_buf + in_len, sizeof in_buf - in_len);
    while (n < 0 && errno == EINTR);
    if (n <= 0)
        in_end = 1;
    else
        in_len += (size_t)n;
    return 1;
}

int qbrt_plat_console_line_ready(uint64_t wait_ns) {
    uint64_t zero = 0;
    fflush(stdout);
    if (in_has_line())
        return 1;
    if (!in_fill(&wait_ns))
        return 0;
    while (!in_has_line())
        if (!in_fill(&zero))
            return 0;
    return 1;
}

long qbrt_plat_console_read_line(char *buf, size_t cap) {
    char *nl;
    size_t k;
    fflush(stdout);
    if (cap == 0)
        return -1;
    while (!in_has_line() && in_len < cap - 1)
        in_fill(NULL);
    if (in_len == 0 && in_end)
        return -1;
    nl = memchr(in_buf, '\n', in_len);
    k = nl ? (size_t)(nl - in_buf) + 1 : in_len;
    if (k > cap - 1)
        k = cap - 1;
    memcpy(buf, in_buf, k);
    buf[k] = 0;
    in_len -= k;
    memmove(in_buf, in_buf + k, in_len);
    return (long)k;
}

void qbrt_plat_present_frame(const uint32_t *bgra, int w, int h) {
    unsigned long k = frame_count++;
    unsigned char *png;
    int len = 0;
    char *path;
    size_t n;
    FILE *f;
    if (!frame_dir || k % frame_every)
        return;
    n = strlen(frame_dir) + 32;
    path = malloc(n);
    if (!path)
        abort();
    snprintf(path, n, "%s/frame-%06lu.png", frame_dir, k);
    png = qbrt_png_encode_argb(bgra, w, h, &len);
    f = fopen(path, "wb");
    if (!png || !f || fwrite(png, 1, (size_t)len, f) != (size_t)len || fclose(f))
        output_fail("frame", path);
    qbrt_png_free(png);
    free(path);
}

void qbrt_plat_present_window(const uint32_t *bgra, int w, int h) {
    (void)bgra;
    (void)w;
    (void)h;
}

/* The window: never shown, never full screen, no close request, no mouse. */
void qbrt_plat_window_show(void) {
}

void qbrt_plat_window_title(const char *title) {
    (void)title;
}

void qbrt_plat_window_icon(const uint32_t *bgra, int w, int h) {
    (void)bgra;
    (void)w;
    (void)h;
}

void qbrt_plat_window_move(int32_t x, int32_t y, int middle) {
    (void)x;
    (void)y;
    (void)middle;
}

void qbrt_plat_window_minimise(void) {
}

/* No system clipboard: the program has only its own store. */
void qbrt_plat_clipboard_set_text(const char *text) {
    (void)text;
}

char *qbrt_plat_clipboard_text(void) {
    return NULL;
}

/* The runtime keeps the size of the window there would be (gfx/qbrt_window.c). */
void qbrt_plat_window_resize(int mode) {
    (void)mode;
}

void qbrt_plat_window_size(int w, int h) {
    (void)w;
    (void)h;
}

int qbrt_plat_window_enlarge(int w, int h) {
    (void)w;
    (void)h;
    return 1;
}

void qbrt_plat_fullscreen_request(int mode, int smooth) {
    (void)mode;
    (void)smooth;
}

int qbrt_plat_fullscreen_mode(void) {
    return 0;
}

void qbrt_plat_desktop_size(int32_t *w, int32_t *h) {
    *w = 0;
    *h = 0;
}

/* Nobody is there to answer: every dialog is cancelled (docs/adr/1710-*.md). */
int qbrt_plat_dialog_start(const qbrt_dialog *d) {
    (void)d;
    return 0;
}

int qbrt_plat_dialog_poll(qbrt_dialog_answer *a) {
    (void)a;
    return 1;
}

int qbrt_plat_exit_requests(void) {
    return 0;
}

/* The input script's pointer positions are pixels of the window there would be,
 * with the screen at its top left corner, enlarged under $RESIZE:STRETCH and
 * SMOOTH; a shown screen counts as shown at once. */
int qbrt_plat_screen_place(int32_t *x1, int32_t *y1, float *x_scale, float *y_scale) {
    *x1 = 0;
    *y1 = 0;
    qbrt_gfx_window_scale(x_scale, y_scale);
    return 1;
}

/* Audio: a 48000 Hz device whose samples go nowhere, or to QBRT_AUDIO_WAV.
 * By default it never plays anything, so the queue only grows; with
 * QBRT_AUDIO_DRAIN=realtime it plays at the device rate against the
 * monotonic clock, as qb64pe's console build does
 * (docs/adr/0005-headless-audio-queue.md). */
#define RAW_QUEUE QBRT_AUDIO_VOICES /* the raw samples' queue, after those of the voices (docs/adr/1622-*.md) */
static uint64_t audio_queued[QBRT_AUDIO_VOICES + 1]; /* frames pushed and not yet played */
static uint64_t audio_t0; /* ns: when the frame at the heads started playing */

static uint64_t audio_longest(void) {
    uint64_t n = 0;
    for (int q = 0; q <= RAW_QUEUE; q++)
        if (audio_queued[q] > n)
            n = audio_queued[q];
    return n;
}

static void audio_drain(void) {
    if (!audio_realtime)
        return;
    uint64_t now = qbrt_plat_time_ns();
    uint64_t played = (now - audio_t0) * wav_rate / 1000000000u;
    if (played >= audio_longest())
        audio_t0 = now;
    else
        audio_t0 += played * 1000000000u / wav_rate;
    for (int q = 0; q <= RAW_QUEUE; q++)
        audio_queued[q] -= played < audio_queued[q] ? played : audio_queued[q];
}

/* Writes frames to the file where the queue's end is heard: the file ends with the last frame
 * of the longest queue. What another queue has there already is added to. */
static void wav_put(int queue, const float *samples, size_t frames) {
    unsigned char b[4096];
    uint64_t at = wav_frames - audio_longest() + audio_queued[queue];
    size_t done = 0;
    if (fseek(wav, (long)(44 + at * 8), SEEK_SET))
        output_fail("audio", wav_path);
    while (done < frames) {
        size_t n = frames - done, there, i;
        if (n > sizeof b / 8)
            n = sizeof b / 8;
        there = at >= wav_frames ? 0 : wav_frames - at < n ? (size_t)(wav_frames - at) : n;
        if (there && (fseek(wav, (long)(44 + at * 8), SEEK_SET) || fread(b, 8, there, wav) != there ||
                      fseek(wav, (long)(44 + at * 8), SEEK_SET)))
            output_fail("audio", wav_path);
        for (i = 0; i < n * 2; i++) {
            float f = samples[(done * 2) + i];
            uint32_t u;
            if (i < there * 2) {
                float was;
                u = (uint32_t)b[i * 4] | (uint32_t)b[i * 4 + 1] << 8 | (uint32_t)b[i * 4 + 2] << 16 | (uint32_t)b[i * 4 + 3] << 24;
                memcpy(&was, &u, 4);
                f += was;
            }
            memcpy(&u, &f, 4);
            put_le(b + i * 4, u, 4);
        }
        if (fwrite(b, 8, n, wav) != n)
            output_fail("audio", wav_path);
        at += n;
        done += n;
        if (at > wav_frames)
            wav_frames = at;
    }
}

static void audio_push(int queue, const float *samples, size_t frames) {
    if (wav && frames)
        wav_put(queue, samples, frames);
    audio_queued[queue] += frames;
}

size_t qbrt_plat_push_audio(const float *samples, size_t frames, int rate) {
    if (rate > 0)
        wav_rate = (uint32_t)rate;
    audio_drain();
    audio_push(RAW_QUEUE, samples, frames);
    if (wav && frames)
        wav_update();
    return frames;
}

int qbrt_plat_audio_live(void) {
    return audio_realtime;
}

void qbrt_plat_push_voices(const qbrt_plat_voice voices[QBRT_AUDIO_VOICES], int rate) {
    if (rate > 0)
        wav_rate = (uint32_t)rate;
    audio_drain();
    for (int q = 0; q < QBRT_AUDIO_VOICES; q++)
        audio_push(q, voices[q].samples, voices[q].frames);
    if (wav)
        wav_update();
}

int qbrt_plat_audio_rate(void) {
    return AUDIO_RATE;
}

size_t qbrt_plat_audio_queued(void) {
    audio_drain();
    return (size_t)audio_queued[RAW_QUEUE];
}

/* BEEP: nothing is played or printed, as qb64pe's console build prints nothing. */
void qbrt_plat_beep(void) {
}

/* Input: none, unless QBRT_INPUT names an input script, the same script
 * scripts/xinject.c feeds to qb64pe's window when blessing an input case
 * (docs/adr/1055-*.md): one step per line, '#' starts a comment,
 *   down NAME, up NAME, tap NAME   a key, by its X keysym name
 *   focus out, focus in            the window loses or gains the focus
 *   move X Y                       the pointer moves to window pixel X, Y
 *   press N, release N, click N    mouse button N (X11's numbering)
 *   resize W H                     the user gives the window W by H pixels,
 *                                  each 1 to 32767
 *   wait FILE                      no further events until FILE exists
 *   key USAGE VALUE MODS           a platform key event as it is: the HID
 *                                  usage (0x prefix for hex), 1 pressed or
 *                                  0 released, the QBRT_MOD_* bits; what a
 *                                  backend's own key mapping gives, for
 *                                  testing it (scripts/browser-keys-filter.mjs)
 * Events are handed out in order as the runtime asks for them. Each named
 * key's event carries the modifier and lock state before it, kept as an X
 * server keeps it for xinject's keys: a modifier is on while any of its keys
 * is down, Caps Lock and Num Lock (both off at the start, as under Xvfb)
 * toggle on each press; "key" steps neither use nor change that state. A
 * button event carries the pointer's last position. Steps
 * come at most one per STEP_GAP_NS, the first one after a wait one gap after the poll that saw its file (a typist's keys reach the window after the statement that wrote the file; win_sleep_key), as
 * xinject spaces its events: so a program that keeps reading sees keys one
 * at a time and INKEY$'s 15-key buffer fills only when it stops reading
 * (win_inkey, win_keypad, win_keyclear). Until the last step, the program's
 * sleeps are counted on the clock and not slept (qbrt_plat_sleep_ns), so
 * the steps come per 10 ms the program waits, not per 10 ms the host takes
 * to wake it (docs/adr/1238-*.md). */
#define STEP_GAP_NS 10000000u
enum { STEP_KEY_DOWN, STEP_KEY_UP, STEP_FOCUS, STEP_WAIT, STEP_MOVE, STEP_BUTTON_DOWN, STEP_BUTTON_UP, STEP_KEY_RAW, STEP_RESIZE };
typedef struct {
    int kind, code, x, y;
    char *file;
} input_step;

static input_step *steps;
static size_t n_steps, next_step;
static int input_loaded, input_caps, input_num, pointer_x, pointer_y;
static uint64_t step_due; /* qbrt_plat_time_ns: the next step not before */
static unsigned char mod_keys_down[8]; /* HID usages 0xE0-0xE7 */

static const struct {
    const char *name;
    int usage;
} key_names[] = {
    {"Return", 0x28}, {"Escape", 0x29}, {"BackSpace", 0x2A}, {"Tab", 0x2B}, {"space", 0x2C},
    {"minus", 0x2D}, {"equal", 0x2E}, {"bracketleft", 0x2F}, {"bracketright", 0x30},
    {"backslash", 0x31}, {"semicolon", 0x33}, {"apostrophe", 0x34}, {"grave", 0x35},
    {"comma", 0x36}, {"period", 0x37}, {"slash", 0x38}, {"Caps_Lock", 0x39},
    {"F1", 0x3A}, {"F2", 0x3B}, {"F3", 0x3C}, {"F4", 0x3D}, {"F5", 0x3E}, {"F6", 0x3F},
    {"F7", 0x40}, {"F8", 0x41}, {"F9", 0x42}, {"F10", 0x43}, {"F11", 0x44}, {"F12", 0x45},
    {"Print", 0x46}, {"Scroll_Lock", 0x47}, {"Pause", 0x48},
    {"Insert", 0x49}, {"Home", 0x4A}, {"Prior", 0x4B}, {"Delete", 0x4C}, {"End", 0x4D},
    {"Next", 0x4E}, {"Right", 0x4F}, {"Left", 0x50}, {"Down", 0x51}, {"Up", 0x52},
    {"Num_Lock", 0x53}, {"KP_Divide", 0x54}, {"KP_Multiply", 0x55}, {"KP_Subtract", 0x56},
    {"KP_Add", 0x57}, {"KP_Enter", 0x58}, {"KP_1", 0x59}, {"KP_2", 0x5A}, {"KP_3", 0x5B},
    {"KP_4", 0x5C}, {"KP_5", 0x5D}, {"KP_6", 0x5E}, {"KP_7", 0x5F}, {"KP_8", 0x60},
    {"KP_9", 0x61}, {"KP_0", 0x62}, {"KP_Delete", 0x63}, {"less", 0x64}, {"Menu", 0x65},
    {"Control_L", 0xE0}, {"Shift_L", 0xE1}, {"Alt_L", 0xE2}, {"Super_L", 0xE3},
    {"Control_R", 0xE4}, {"Shift_R", 0xE5}, {"Alt_R", 0xE6}, {"Super_R", 0xE7},
};

static int key_usage(const char *name) {
    size_t i;
    if (name[0] >= 'a' && name[0] <= 'z' && !name[1])
        return 0x04 + (name[0] - 'a');
    if (name[0] >= '1' && name[0] <= '9' && !name[1])
        return 0x1E + (name[0] - '1');
    if (name[0] == '0' && !name[1])
        return 0x27;
    for (i = 0; i < sizeof key_names / sizeof key_names[0]; i++)
        if (!strcmp(name, key_names[i].name))
            return key_names[i].usage;
    return 0;
}

static void input_fail(const char *path, int line, const char *what, const char *arg) {
    fprintf(stderr, "headless: QBRT_INPUT %s line %d: %s %s\n", path, line, what, arg);
    exit(1);
}

static void add_step(int kind, int code, const char *file) {
    input_step *s = realloc(steps, (n_steps + 1) * sizeof *steps);
    if (!s)
        abort();
    steps = s;
    steps[n_steps].kind = kind;
    steps[n_steps].code = code;
    steps[n_steps].x = steps[n_steps].y = 0;
    steps[n_steps].file = NULL;
    if (file) {
        steps[n_steps].file = malloc(strlen(file) + 1);
        if (!steps[n_steps].file)
            abort();
        strcpy(steps[n_steps].file, file);
    }
    n_steps++;
}

static void input_load(void) {
    const char *path = getenv("QBRT_INPUT");
    char buf[256], a[128], b[128], c[128], d[128], *end;
    int line = 0, n, u;
    long v, m;
    FILE *f;
    input_loaded = 1;
    if (!path || !*path)
        return;
    f = fopen(path, "r");
    if (!f) {
        fprintf(stderr, "headless: cannot read QBRT_INPUT %s: %s\n", path, strerror(errno));
        exit(1);
    }
    while (fgets(buf, sizeof buf, f)) {
        char *h = strchr(buf, '#');
        line++;
        if (h)
            *h = 0;
        n = sscanf(buf, "%127s %127s %127s %127s", a, b, c, d);
        if (n <= 0)
            continue;
        if (n == 4 && !strcmp(a, "key")) {
            u = (int)strtol(b, &end, 0);
            if (*end || u <= 0 || u > 0xFFFF)
                input_fail(path, line, "no key usage", b);
            v = strtol(c, &end, 10);
            if (*end || (v != 0 && v != 1))
                input_fail(path, line, "no key value", c);
            m = strtol(d, &end, 10);
            if (*end || m < 0 || m > 31)
                input_fail(path, line, "no key modifiers", d);
            add_step(STEP_KEY_RAW, u, NULL);
            steps[n_steps - 1].x = (int)v;
            steps[n_steps - 1].y = (int)m;
            continue;
        }
        if (n == 3 && !strcmp(a, "move")) {
            add_step(STEP_MOVE, 0, NULL);
            steps[n_steps - 1].x = atoi(b);
            steps[n_steps - 1].y = atoi(c);
            continue;
        }
        if (n == 3 && !strcmp(a, "resize")) {
            v = strtol(b, &end, 10);
            if (*end || v < 1 || v > 32767)
                input_fail(path, line, "no window width", b);
            m = strtol(c, &end, 10);
            if (*end || m < 1 || m > 32767)
                input_fail(path, line, "no window height", c);
            add_step(STEP_RESIZE, 0, NULL);
            steps[n_steps - 1].x = (int)v;
            steps[n_steps - 1].y = (int)m;
            continue;
        }
        if (n != 2)
            input_fail(path, line, "cannot read", a);
        if (!strcmp(a, "press") || !strcmp(a, "release") || !strcmp(a, "click")) {
            u = (int)strtol(b, &end, 10);
            if (*end || u < 1 || u > 9)
                input_fail(path, line, "no mouse button", b);
            if (a[0] != 'r')
                add_step(STEP_BUTTON_DOWN, u, NULL);
            if (a[0] != 'p')
                add_step(STEP_BUTTON_UP, u, NULL);
        } else if (!strcmp(a, "wait")) {
            add_step(STEP_WAIT, 0, b);
        } else if (!strcmp(a, "focus") && (!strcmp(b, "in") || !strcmp(b, "out"))) {
            add_step(STEP_FOCUS, b[0] == 'i', NULL);
        } else if (!strcmp(a, "down") || !strcmp(a, "up") || !strcmp(a, "tap")) {
            if (!(u = key_usage(b)))
                input_fail(path, line, "unknown key", b);
            if (a[0] != 'u')
                add_step(STEP_KEY_DOWN, u, NULL);
            if (a[0] != 'd')
                add_step(STEP_KEY_UP, u, NULL);
        } else {
            input_fail(path, line, "cannot read", a);
        }
    }
    fclose(f);
}

static int input_mods(void) {
    int m = (input_caps ? QBRT_MOD_CAPS : 0) | (input_num ? QBRT_MOD_NUM : 0);
    if (mod_keys_down[0] || mod_keys_down[4])
        m |= QBRT_MOD_CTRL;
    if (mod_keys_down[1] || mod_keys_down[5])
        m |= QBRT_MOD_SHIFT;
    if (mod_keys_down[2] || mod_keys_down[6])
        m |= QBRT_MOD_ALT;
    return m;
}

/* Defined in every build (layer.h declares it), so that audio_drain_mode is
 * read even where no layer uses it: clang warns about a global only set. */
int qbrt_headless_audio_drain(void) {
    return audio_drain_mode;
}

#if defined(QBRT_SDL2_LAYER) || defined(QBRT_LIBRETRO_LAYER)
void qbrt_headless_audio_drain_realtime(void) {
    audio_realtime = 1;
}
#endif

int qbrt_plat_poll_input(qbrt_input_event *ev) {
    struct stat st;
    input_step *s;
    if (!input_loaded)
        input_load();
    while (next_step < n_steps && steps[next_step].kind == STEP_WAIT) {
        if (stat(steps[next_step].file, &st) != 0)
            return 0;
        next_step++;
        step_due = qbrt_plat_time_ns() + STEP_GAP_NS;
    }
    if (next_step == n_steps || qbrt_plat_time_ns() < step_due)
        return 0;
    step_due = qbrt_plat_time_ns() + STEP_GAP_NS;
    s = &steps[next_step++];
    memset(ev, 0, sizeof *ev);
    if (s->kind == STEP_FOCUS) {
        ev->type = QBRT_EV_FOCUS;
        ev->value = s->code;
        return 1;
    }
    if (s->kind == STEP_MOVE) {
        pointer_x = s->x;
        pointer_y = s->y;
        ev->type = QBRT_EV_MOUSE_MOVE;
        ev->x = pointer_x;
        ev->y = pointer_y;
        return 1;
    }
    if (s->kind == STEP_RESIZE) {
        ev->type = QBRT_EV_RESIZE;
        ev->x = s->x;
        ev->y = s->y;
        return 1;
    }
    if (s->kind == STEP_BUTTON_DOWN || s->kind == STEP_BUTTON_UP) {
        ev->type = QBRT_EV_MOUSE_BUTTON;
        ev->code = s->code;
        ev->value = s->kind == STEP_BUTTON_DOWN;
        ev->x = pointer_x;
        ev->y = pointer_y;
        return 1;
    }
    ev->type = QBRT_EV_KEY;
    ev->code = s->code;
    if (s->kind == STEP_KEY_RAW) {
        ev->value = s->x;
        ev->mods = s->y;
        return 1;
    }
    ev->value = s->kind == STEP_KEY_DOWN;
    ev->mods = input_mods();
    if (s->code >= 0xE0 && s->code <= 0xE7)
        mod_keys_down[s->code - 0xE0] = s->kind == STEP_KEY_DOWN;
    if (s->code == 0x39 && s->kind == STEP_KEY_DOWN)
        input_caps = !input_caps;
    if (s->code == 0x53 && s->kind == STEP_KEY_DOWN)
        input_num = !input_num;
    return 1;
}

/* A key can still arrive while the input script has steps left. */
int qbrt_plat_key_can_arrive(void) {
    if (!input_loaded)
        input_load();
    return next_step < n_steps;
}

/* Game controllers: none, unless QBRT_PADS names an event script, read at
 * startup. One event per line; '#' starts a comment. Button and axis
 * numbers count from 1, as the program sees them:
 *   add PAD BUTTONS AXES VENDOR PRODUCT NAME   (NAME: the rest of the line)
 *   remove PAD
 *   button PAD N 0|1
 *   axis PAD N VALUE
 *   wait N        report nothing for the next N polls, then go on
 * The runtime polls at every device function call (_DEVICES, _DEVICE$,
 * _DEVICEINPUT, _LASTBUTTON, ...), so "wait" holds events back until the
 * program has made that many calls. An unreadable file or line ends the
 * program with status 2. */
typedef struct pad_line {
    qbrt_pad_event ev; /* type 0: wait ev.index polls */
    char *name;
} pad_line;

static pad_line *pad_lines;
static size_t pad_count, pad_next;
static int pad_loaded;
static long pad_wait = -1;

static void pads_fail(const char *path, unsigned long line, const char *text) {
    fprintf(stderr, "headless: QBRT_PADS %s line %lu: cannot read \"%s\"\n", path, line, text);
    exit(2);
}

static void pads_load(void) {
    char *path = env_path("QBRT_PADS"), buf[1024];
    unsigned long lineno = 0;
    FILE *f;
    pad_loaded = 1;
    if (!path)
        return;
    f = fopen(path, "r");
    if (!f) {
        fprintf(stderr, "headless: cannot read QBRT_PADS %s: %s\n", path, strerror(errno));
        exit(2);
    }
    while (fgets(buf, sizeof buf, f)) {
        pad_line pl;
        char word[16], *s = buf, *hash = strchr(buf, '#');
        int used = 0, a = 0, b = 0, c = 0, d = 0, e = 0;
        float v = 0;
        lineno++;
        if (hash)
            *hash = 0;
        s[strcspn(s, "\r\n")] = 0;
        while (*s == ' ' || *s == '\t')
            s++;
        if (!*s)
            continue;
        memset(&pl, 0, sizeof pl);
        if (sscanf(s, "%15s%n", word, &used) != 1)
            pads_fail(path, lineno, s);
        if (!strcmp(word, "add") && sscanf(s + used, "%d %d %d %d %d %n", &a, &b, &c, &d, &e, &used) == 5 && a >= 0 && b >= 0 && c >= 0) {
            size_t n;
            s += 3 + used;
            n = strlen(s);
            while (n && (s[n - 1] == ' ' || s[n - 1] == '\t'))
                s[--n] = 0;
            pl.ev.type = QBRT_PAD_ADDED;
            pl.ev.pad = a;
            pl.ev.buttons = b;
            pl.ev.axes = c;
            pl.ev.vendor = d;
            pl.ev.product = e;
            pl.name = malloc(n + 1);
            if (!pl.name)
                abort();
            memcpy(pl.name, s, n + 1);
        } else if (!strcmp(word, "remove") && sscanf(s + used, "%d", &a) == 1) {
            pl.ev.type = QBRT_PAD_REMOVED;
            pl.ev.pad = a;
        } else if (!strcmp(word, "button") && sscanf(s + used, "%d %d %d", &a, &b, &c) == 3 && b >= 1 && (c == 0 || c == 1)) {
            pl.ev.type = QBRT_PAD_BUTTON;
            pl.ev.pad = a;
            pl.ev.index = b - 1;
            pl.ev.value = (float)c;
        } else if (!strcmp(word, "axis") && sscanf(s + used, "%d %d %f", &a, &b, &v) == 3 && b >= 1) {
            pl.ev.type = QBRT_PAD_AXIS;
            pl.ev.pad = a;
            pl.ev.index = b - 1;
            pl.ev.value = v;
        } else if (!strcmp(word, "wait") && sscanf(s + used, "%d", &a) == 1 && a >= 0) {
            pl.ev.index = a;
        } else {
            pads_fail(path, lineno, s);
        }
        pad_lines = realloc(pad_lines, (pad_count + 1) * sizeof *pad_lines);
        if (!pad_lines)
            abort();
        pad_lines[pad_count++] = pl;
    }
    fclose(f);
    free(path);
}

int qbrt_plat_pad_poll(qbrt_pad_event *ev) {
    if (!pad_loaded)
        pads_load();
    while (pad_next < pad_count) {
        pad_line *pl = &pad_lines[pad_next];
        if (pl->ev.type == 0) {
            if (pad_wait < 0)
                pad_wait = pl->ev.index;
            if (pad_wait > 0) {
                pad_wait--;
                return 0;
            }
            pad_wait = -1;
            pad_next++;
            continue;
        }
        *ev = pl->ev;
        ev->name = pl->name;
        pad_next++;
        return 1;
    }
    return 0;
}

void *qbrt_plat_storage_read(const char *name, size_t *len) {
    FILE *f = fopen(name, "rb");
    if (!f)
        return NULL;
    char *buf = NULL;
    size_t n = 0, cap = 0;
    for (;;) {
        if (n == cap) {
            cap = cap ? cap * 2 : 4096;
            char *nb = realloc(buf, cap);
            if (!nb) {
                free(buf);
                fclose(f);
                return NULL;
            }
            buf = nb;
        }
        size_t r = fread(buf + n, 1, cap - n, f);
        n += r;
        if (r == 0)
            break;
    }
    fclose(f);
    *len = n;
    return buf;
}

int qbrt_plat_storage_write(const char *name, const void *data, size_t len) {
    FILE *f = fopen(name, "wb");
    if (!f)
        return -1;
    size_t w = fwrite(data, 1, len, f);
    return (fclose(f) == 0 && w == len) ? 0 : -1;
}

/* While an input script has steps left, a sleep is not slept: it moves this
 * clocks (this one, TIMER's and the date's) on by the time asked for, so
 * the program and the script see the
 * same time as on a host whose sleep is exact, however coarse the host's
 * sleep is or however loaded it is (docs/adr/1238-*.md). */
static uint64_t skipped_ns;

#ifdef QBRT_WIIU_OS
/* RetroArch's Wii U port defines clock_gettime for CLOCK_REALTIME only;
 * backends/libretro/wiiu.c reads Cafe OS's system clock (docs/adr/1431-*.md) */
uint64_t qbrt_wiiu_time_ns(void);
#endif

uint64_t qbrt_plat_time_ns(void) {
#ifdef QBRT_WIIU_OS
    return qbrt_wiiu_time_ns() + skipped_ns;
#else
    struct timespec ts;
    clock_gettime(CLOCK_MONOTONIC, &ts);
    return (uint64_t)ts.tv_sec * 1000000000u + (uint64_t)ts.tv_nsec + skipped_ns;
#endif
}

void qbrt_plat_sleep_ns(uint64_t ns) {
    if (!input_loaded)
        input_load();
    if (next_step < n_steps) {
        skipped_ns += ns;
        return;
    }
    if (sleep_grain_ns)
        ns = (ns / sleep_grain_ns + 1) * sleep_grain_ns;
    uint64_t end = qbrt_plat_time_ns() + ns;
    for (uint64_t now = qbrt_plat_time_ns(); now < end; now = qbrt_plat_time_ns()) {
        uint64_t left = end - now;
        struct timespec ts;
        ts.tv_sec = (time_t)(left / 1000000000u);
        ts.tv_nsec = (long)(left % 1000000000u);
        nanosleep(&ts, NULL);
    }
}

/* The time of day, with the sleeps not slept counted as well, moved by
 * QBRT_TIME_OF_DAY_MS so that a test can start a program just before
 * midnight. */
static struct timespec wall_time(void) {
    struct timespec ts;
    int64_t ns;
    clock_gettime(CLOCK_REALTIME, &ts);
    ns = (int64_t)ts.tv_nsec + (int64_t)(skipped_ns % 1000000000u) + day_shift_ns % 1000000000;
    ts.tv_sec += (time_t)(skipped_ns / 1000000000u) + (time_t)(day_shift_ns / 1000000000);
    if (ns < 0) {
        ns += 1000000000;
        ts.tv_sec--;
    }
    ts.tv_sec += (time_t)(ns / 1000000000);
    ts.tv_nsec = (long)(ns % 1000000000);
    return ts;
}

void qbrt_plat_local_time(int *year, int *month, int *day,
                          int *hour, int *minute, int *second) {
    time_t t = wall_time().tv_sec;
    struct tm tmv;
    localtime_r(&t, &tmv);
    *year = tmv.tm_year + 1900;
    *month = tmv.tm_mon + 1;
    *day = tmv.tm_mday;
    *hour = tmv.tm_hour;
    *minute = tmv.tm_min;
    *second = tmv.tm_sec;
}

uint32_t qbrt_plat_millis_since_midnight(void) {
    struct timespec ts = wall_time();
    struct tm tmv;
    time_t t = ts.tv_sec;
    localtime_r(&t, &tmv);
    return (uint32_t)((tmv.tm_hour * 3600 + tmv.tm_min * 60 + tmv.tm_sec) * 1000 + ts.tv_nsec / 1000000);
}

/* ---- files ---------------------------------------------------------------- */

#define MAX_FILES 256
static FILE *files[MAX_FILES];

static int pe_from_errno(int e) {
    switch (e) {
    case ENOENT:
    case ENOTDIR: return QBRT_PE_NOT_FOUND;
    case EEXIST: return QBRT_PE_EXISTS;
    case EACCES:
    case EPERM:
    case EISDIR:
    case EROFS: return QBRT_PE_ACCESS;
    default: return QBRT_PE_OTHER;
    }
}

int qbrt_plat_file_open(const char *path, int flags) {
    int h;
    for (h = 0; h < MAX_FILES && files[h]; h++)
        ;
    if (h == MAX_FILES)
        return QBRT_PE_OTHER;
    const char *mode;
    if (flags & QBRT_FILE_APPEND)
        mode = (flags & QBRT_FILE_READ) ? "a+b" : "ab";
    else if ((flags & QBRT_FILE_READ) && (flags & QBRT_FILE_WRITE))
        mode = (flags & QBRT_FILE_TRUNCATE) ? "w+b" : "r+b";
    else if (flags & QBRT_FILE_WRITE)
        mode = (flags & QBRT_FILE_TRUNCATE) ? "wb" : "r+b";
    else
        mode = "rb";
#ifdef _WIN32
    FILE *f = qbrt_w32_fopen(path, mode);
#else
    FILE *f = fopen(path, mode);
#endif
    if (!f && errno == ENOENT && (flags & QBRT_FILE_CREATE) && !strcmp(mode, "r+b")) {
        FILE *c = fopen(path, "wb");
        if (c) {
            fclose(c);
            f = fopen(path, mode);
        }
    }
    if (!f)
        return pe_from_errno(errno);
    struct stat st;
    if (fstat(fileno(f), &st) == 0 && S_ISDIR(st.st_mode)) {
        fclose(f);
        return QBRT_PE_ACCESS;
    }
    files[h] = f;
    return h;
}

void qbrt_plat_file_close(int h) {
    if (h >= 0 && h < MAX_FILES && files[h]) {
        fclose(files[h]);
        files[h] = NULL;
    }
}

long qbrt_plat_file_read(int h, int64_t pos, void *buf, size_t len) {
    if (h < 0 || h >= MAX_FILES || !files[h])
        return QBRT_PE_OTHER;
    FILE *f = files[h];
    if (pos >= 0 && fseeko(f, (off_t)pos, SEEK_SET) != 0)
        return pe_from_errno(errno);
    size_t n = fread(buf, 1, len, f);
    if (n < len && ferror(f)) {
        clearerr(f);
        return QBRT_PE_OTHER;
    }
    clearerr(f);
    return (long)n;
}

int qbrt_plat_file_write(int h, int64_t pos, const void *buf, size_t len) {
    if (h < 0 || h >= MAX_FILES || !files[h])
        return QBRT_PE_OTHER;
    FILE *f = files[h];
    if (pos >= 0 && fseeko(f, (off_t)pos, SEEK_SET) != 0)
        return pe_from_errno(errno);
    if (len && fwrite(buf, 1, len, f) != len) {
        clearerr(f);
        return QBRT_PE_OTHER;
    }
    fflush(f);
    return 0;
}

int64_t qbrt_plat_file_size(int h) {
    if (h < 0 || h >= MAX_FILES || !files[h])
        return QBRT_PE_OTHER;
    struct stat st;
    fflush(files[h]);
    if (fstat(fileno(files[h]), &st) != 0)
        return pe_from_errno(errno);
    return S_ISREG(st.st_mode) ? (int64_t)st.st_size : 0;
}

int qbrt_plat_path_kind(const char *path) {
    struct stat st;
    if (stat(path, &st) != 0)
        return 0;
    if (S_ISREG(st.st_mode))
        return 1;
    if (S_ISDIR(st.st_mode))
        return 2;
    return 3;
}

/* libqb filepath_fix_directory(char *): '\\' to '/' unless QB64_WINDOWS. */
void qbrt_plat_path_fix(char *path) {
#ifndef _WIN32
    for (; *path; path++)
        if (*path == '\\')
            *path = '/';
#else
    (void)path;
#endif
}

int qbrt_plat_remove(const char *path) {
    return remove(path) == 0 ? 0 : pe_from_errno(errno);
}

/* devkitPro's libsysbase mkdir() and rename() index devoptab_list with
 * FindDevice()'s result without testing it for -1 (rename compares the two
 * results with each other only), so a "name:" prefix no device has crashes
 * them where every other call fails with ENODEV (#594, ADR-1573). */
static int no_device(const char *path) {
#if defined(__SWITCH__) || defined(__WIIU__)
    return FindDevice(path) < 0;
#else
    (void)path;
    return 0;
#endif
}

int qbrt_plat_rename(const char *from, const char *to) {
    if (no_device(from) || no_device(to))
        return pe_from_errno(ENODEV);
    if (rename(from, to) == 0)
        return 0;
    return errno == ENOENT ? QBRT_PE_NOT_FOUND
           : errno == EINVAL ? QBRT_PE_INVALID
           : errno == EACCES ? QBRT_PE_ACCESS
                             : QBRT_PE_OTHER;
}

int qbrt_plat_mkdir(const char *path) {
    if (no_device(path))
        return pe_from_errno(ENODEV);
    return mkdir(path, S_IRWXU | S_IRWXG) == 0 ? 0 : pe_from_errno(errno);
}

int qbrt_plat_rmdir(const char *path) {
    if (rmdir(path) == 0)
        return 0;
    return errno == ENOTEMPTY ? QBRT_PE_NOT_EMPTY : pe_from_errno(errno);
}

void *qbrt_plat_dir_open(const char *dir) {
    return opendir(dir);
}

const char *qbrt_plat_dir_next(void *dir) {
    struct dirent *e;
    while ((e = readdir((DIR *)dir)) != NULL)
        if (strcmp(e->d_name, ".") && strcmp(e->d_name, ".."))
            return e->d_name;
    return NULL;
}

void qbrt_plat_dir_close(void *dir) {
    if (dir)
        closedir((DIR *)dir);
}

int qbrt_plat_realpath(const char *path, char *buf, size_t cap) {
#ifdef _WIN32
    if (!_fullpath(buf, path, cap))
        return -1;
    qbrt_w32_slashes(buf);
    return 0;
#else
    char tmp[PATH_MAX];
    if (!realpath(path, tmp) || strlen(tmp) >= cap)
        return -1;
    strcpy(buf, tmp);
    return 0;
#endif
}

uint64_t qbrt_plat_free_space(const char *dir) {
#ifdef _WIN32
    ULARGE_INTEGER avail, total, free_bytes;
    if (GetDiskFreeSpaceExA(dir, &avail, &total, &free_bytes))
        return free_bytes.QuadPart;
    return 0;
#elif defined(__linux__) || defined(__APPLE__) || defined(__EMSCRIPTEN__)
    struct statvfs st;
    if (statvfs(dir, &st) == 0)
        return (uint64_t)st.f_bsize * st.f_bfree;
    return 0;
#else
    (void)dir;
    return 0; /* no statvfs on this target (docs/platforms.md) */
#endif
}

/* ---- process environment ---------------------------------------------------- */

int qbrt_plat_argc(void) {
    return prog_argc;
}

const char *qbrt_plat_argv(int i) {
    if (i == 0)
        return exe_path;
    return i > 0 && i < prog_argc ? prog_argv[i] : NULL;
}

const char *qbrt_plat_getenv(const char *name) {
    return getenv(name);
}

int qbrt_plat_setenv(const char *name, const char *value) {
    if (!value)
        return unsetenv(name);
    return setenv(name, value, 1);
}

int qbrt_plat_getcwd(char *buf, size_t cap) {
#ifdef _WIN32
    return getcwd(buf, (int)cap) ? (qbrt_w32_slashes(buf), 0) : -1;
#else
    return getcwd(buf, cap) ? 0 : -1;
#endif
}

/* POSIX's chdir("") fails with ENOENT; devkitPro's libsysbase (newlib on the
 * Switch) takes "" as the current directory, so it is refused here (the
 * cwd case, docs/adr/1414-*.md). */
int qbrt_plat_chdir(const char *path) {
    if (!*path) {
        errno = ENOENT;
        return -1;
    }
    return chdir(path);
}

/* No shell in the browser, a libretro core, a mobile app or on the Vita or the Wii U
 * (docs/adr/1343-*.md, 1430-*.md, 1431-*.md). */
int qbrt_plat_shell(const char *cmd, int *exit_status) {
#if defined(__EMSCRIPTEN__) || defined(__ANDROID__) || defined(QBRT_LIBRETRO_LAYER) || QBRT_IOS || defined(__vita__) || \
    defined(__WIIU__)
    (void)cmd;
    (void)exit_status;
    return -1;
#elif defined(_WIN32)
    /* cmd.exe; system() returns the exit code itself (docs/adr/1344-*.md) */
    fflush(stdout);
    int raw = system(cmd);
    if (exit_status)
        *exit_status = raw;
    return raw;
#else
    fflush(stdout);
    int raw = system(cmd);
    if (exit_status)
        *exit_status = raw == -1 ? -1 : WEXITSTATUS(raw);
    return raw;
#endif
}

/* system() returns when the command has ended. */
int qbrt_plat_shell_pending(int *raw, int *exit_status) {
    (void)raw;
    (void)exit_status;
    return 0;
}

/* SHELL _DONTWAIT: sub_shell3 in libqb/src/shell.cpp forks and runs system() in the
 * child, and the program goes on. The command here is started through a second
 * fork so that the program never has a child to reap; its output goes where the
 * program's does. The same targets as qbrt_plat_shell have no shell, and the Switch
 * has no fork: nothing starts and -1 is returned. */
int qbrt_plat_shell_nowait(const char *cmd) {
#if defined(__EMSCRIPTEN__) || defined(__ANDROID__) || defined(QBRT_LIBRETRO_LAYER) || QBRT_IOS || defined(__vita__) || \
    defined(__WIIU__) || defined(__SWITCH__)
    (void)cmd;
    return -1;
#elif defined(_WIN32)
    fflush(stdout);
    char *line = malloc(strlen(cmd) + 16);
    if (!line)
        return -1;
    strcpy(line, "cmd.exe /c ");
    strcat(line, cmd);
    STARTUPINFOA si;
    PROCESS_INFORMATION pi;
    memset(&si, 0, sizeof si);
    si.cb = sizeof si;
    memset(&pi, 0, sizeof pi);
    BOOL ok = CreateProcessA(NULL, line, NULL, NULL, FALSE, 0, NULL, NULL, &si, &pi);
    free(line);
    if (!ok)
        return -1;
    CloseHandle(pi.hProcess);
    CloseHandle(pi.hThread);
    return 0;
#else
    fflush(stdout);
    pid_t pid = fork();
    if (pid < 0)
        return -1;
    if (pid == 0) {
        pid_t grandchild = fork();
        if (grandchild == 0) {
            execl("/bin/sh", "sh", "-c", cmd, (char *)NULL);
            _exit(127);
        }
        _exit(0);
    }
    int st;
    while (waitpid(pid, &st, 0) < 0 && errno == EINTR)
        ;
    return 0;
#endif
}

/* The browser and the newlib device targets (Switch, Vita, Wii U) have no
 * processes of their own: 1 (docs/adr/1592-*.md). */
int qbrt_plat_getpid(void) {
#if defined(__EMSCRIPTEN__) || defined(__SWITCH__) || defined(__vita__) || defined(__WIIU__)
    return 1;
#elif defined(_WIN32)
    return (int)GetCurrentProcessId();
#else
    return (int)getpid();
#endif
}
