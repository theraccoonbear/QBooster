/*
 * browser backend: the headless backend with a web page's canvas, keyboard,
 * mouse, gamepads and Web Audio over it (docs/adr/1066-*.md), built by
 * make TARGET=wasm BACKEND=browser. It is layered as the sdl2 backend is
 * (runtime/backends/sdl2/layer.h, docs/adr/1054-*.md): headless.c is
 * compiled a second time with the layer's renames, and this file defines the
 * calls the page replaces, reaching the headless versions under their
 * qbrt_headless_* names. Everything else (console text, files in
 * Emscripten's in-memory file system, time) is the headless code as is; the
 * page keeps some directories of that file system across visits, and HTTP is
 * runtime/backends/http/qbrt_http_fetch.c (docs/adr/1067-*.md).
 *
 * The C half only forwards: browser.js (linked with --js-library) holds the
 * page's state, draws frames, keeps the input queue and plays audio, and
 * steps the program from requestAnimationFrame and timers through
 * qbrt_browser_step, the host entry of platform.h section 9. Every platform
 * call is still made by the program, between the host's steps.
 *
 * What the page gives the program follows the sdl2 backend, which follows
 * qb64pe on Linux:
 *   - frames: _DISPLAY, and the display page while _AUTODISPLAY is on, at
 *     most every 16 ms when the program reads the clock or sleeps;
 *   - keys: the USB HID usage of KeyboardEvent.code (keys.js), the runtime's
 *     tables do the rest (qbrt_keys.c, docs/adr/1055-*.md);
 *   - the mouse: X11 button numbers and window pixels of the page's stage,
 *     with screen_place giving where the canvas is drawn in it; a touch on
 *     the canvas is the left button;
 *   - the clipboard: the program's own, offered to the system's; the system's
 *     when the user pastes (docs/adr/1709-*.md);
 *   - the window's size, QBRT_EV_RESIZE: that of the page, for a program with
 *     $RESIZE or _RESIZE ON (docs/adr/1701-*.md);
 *   - _MESSAGEBOX, _INPUTBOX$ and _COLORCHOOSERDIALOG: a box of the page's (docs/adr/1692-*.md, 1904-*.md); the other dialogs are
 *     answered as cancelled;
 *   - controllers: the browser's gamepads, and the touch controls (touch.js,
 *     docs/adr/1071-*.md) as an Xbox 360 pad under xpad;
 *   - audio: _SNDRATE is the AudioContext's rate; _SNDRAWLEN the frames
 *     scheduled and not yet played.
 */
#include "../../platform.h"
#include "../../core/qbrt.h"
#include "../sdl2/layer.h"

#include <emscripten.h>
#include <errno.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

/* The interval between two automatically displayed frames, as sdl2.c's. */
#define AUTO_NS 16000000u

/* browser.js */
void qbrt_browser_js_present(const uint32_t *bgra, int w, int h, int same);
void qbrt_browser_js_cursor(int shown, int x, int y, int w, int h);
int qbrt_browser_js_poll_input(int *ev);
int qbrt_browser_js_pad_poll(float *ev, char *name, int name_cap);
void qbrt_browser_js_title(const char *title);
void qbrt_browser_js_icon(const uint32_t *bgra, int w, int h);
void qbrt_browser_js_clipboard_set(const char *text);
char *qbrt_browser_js_clipboard_pasted(void);
void qbrt_browser_js_resize(int mode);
void qbrt_browser_js_fullscreen_request(int mode, int smooth);
int qbrt_browser_js_fullscreen_mode(void);
int qbrt_browser_js_desktop_width(void);
int qbrt_browser_js_desktop_height(void);
int qbrt_browser_js_screen_place(float *place);
double qbrt_browser_js_sleep_end(double ms);
int qbrt_browser_js_audio_rate(void);
void qbrt_browser_js_audio_push(int queue, const float *samples, int frames);
void qbrt_browser_js_audio_start(void);
double qbrt_browser_js_audio_queued(void);
void qbrt_browser_js_shutdown(void);
void qbrt_browser_js_console_flush(void);
int qbrt_browser_js_line_ready(void);
long qbrt_browser_js_read_line(char *buf, size_t cap);
int qbrt_browser_js_shell(const char *cmd, int nowait);
int qbrt_browser_js_shell_status(int *status);
int qbrt_browser_js_move(const char *from, const char *to);
int qbrt_browser_js_box(const char *title, const char *text, int icon, int buttons, int button, int ask, const char *initial, uint32_t colour);
int qbrt_browser_js_box_answer(void);
char *qbrt_browser_js_box_text(void);

static uint64_t last_show;

/* The last frame of automatic display; seen_w is 0 when the canvas has
 * another one. */
static uint32_t *seen;
static size_t seen_cap;
static int seen_w, seen_h;

/* 1 when the canvas has this frame already; else it is kept as the last one. */
static int seen_before(const uint32_t *bgra, int w, int h) {
    size_t n = (size_t)w * (size_t)h, i = 0;
    if (w == seen_w && h == seen_h) {
        while (i < n && bgra[i] == seen[i])
            i++;
        if (i == n)
            return 1;
    }
    if (n > seen_cap) {
        free(seen);
        seen = malloc(n * sizeof *seen);
        seen_cap = seen ? n : 0;
    }
    seen_w = seen ? w : 0;
    seen_h = h;
    if (seen)
        memcpy(seen + i, bgra + i, (n - i) * sizeof *seen);
    return 0;
}

/* Most automatic frames are the same as the one before (#796), so those are
 * compared; the frames of _DISPLAY seldom are, and are not. */
static void show(const uint32_t *bgra, int w, int h, int automatic) {
    int32_t box[4] = {0, 0, 0, 0};
    int cursor, same = 0;
    if (w <= 0 || h <= 0)
        return;
    if (automatic)
        same = seen_before(bgra, w, h);
    else
        seen_w = 0;
    qbrt_browser_js_present(bgra, w, h, same);
    cursor = qbrt_gfx_window_cursor(box);
    qbrt_browser_js_cursor(cursor, box[0], box[1], box[2], box[3]);
    last_show = qbrt_headless_time_ns();
}

/* Automatic display: the display page, at most once every AUTO_NS, while
 * _AUTODISPLAY is on (sdl2.c's auto_display). A text page asks for the clock
 * to blink (plat_ticks_ms in qbrt_image.c), which comes back here and must not
 * show the same frame a second time. */
static void auto_display(uint64_t now) {
    static int busy;
    const uint32_t *px;
    int w, h, autodisp;
    if (busy || now - last_show < AUTO_NS)
        return;
    busy = 1;
    if (qbrt_gfx_window_page(&px, &w, &h, &autodisp) && autodisp)
        show(px, w, h, 1);
    busy = 0;
}

static void console_flush(void) {
    fflush(stdout);
    fflush(stderr);
    qbrt_browser_js_console_flush();
}

/* Console input is a line that a person types into the page (docs/adr/1830-*.md).
 * The first check without one asks the page for it, with the text of the
 * unfinished line, a prompt, which stays unfinished: hence no console_flush.
 * Descriptor 0 is never read. */
int qbrt_plat_console_line_ready(uint64_t wait_ns) {
    (void)wait_ns;
    fflush(stdout);
    return qbrt_browser_js_line_ready();
}

long qbrt_plat_console_read_line(char *buf, size_t cap) {
    return cap == 0 ? -1 : qbrt_browser_js_read_line(buf, cap);
}

/* SHELL: the page's own function when it gave one to Module.qbrtStart, else -1,
 * as in every page before (docs/adr/1343-*.md, 1711-*.md). The function may take
 * time: qbrt_plat_shell_pending answers 1 until it has a status. */
static int shell_runs;

int qbrt_plat_shell(const char *cmd, int *exit_status) {
    /* not console_flush: an unfinished line goes on after the command */
    fflush(stdout);
    shell_runs = qbrt_browser_js_shell(cmd, 0);
    (void)exit_status;
    return -1;
}

int qbrt_plat_shell_pending(int *raw, int *exit_status) {
    int status;
    if (!shell_runs)
        return 0;
    if (!qbrt_browser_js_shell_status(&status))
        return 1;
    shell_runs = 0;
    /* a wait status, as system() gives it */
    *raw = status < 0 ? -1 : (status & 255) << 8;
    if (exit_status)
        *exit_status = status < 0 ? -1 : status & 255;
    return 0;
}

int qbrt_plat_shell_nowait(const char *cmd) {
    fflush(stdout);
    return qbrt_browser_js_shell(cmd, 1) ? 0 : -1;
}

/* _MESSAGEBOX, _INPUTBOX$ and _COLORCHOOSERDIALOG: a dialog element over the stage, for the last two with a
 * field (docs/adr/1692-*.md, 1904-*.md). */
static const qbrt_dialog *box;

int qbrt_plat_dialog_start(const qbrt_dialog *d) {
    int ask = d->kind == QBRT_DIALOG_COLOUR ? 3 : d->kind == QBRT_DIALOG_INPUT ? 1 + d->password : 0;
    if (d->kind != QBRT_DIALOG_MESSAGE && !ask)
        return 0;
    box = d;
    /* not console_flush: an unfinished line goes on after the box */
    fflush(stdout);
    return qbrt_browser_js_box(d->title, d->text, ask ? QBRT_ICON_QUESTION : d->icon, ask ? QBRT_BUTTONS_OKCANCEL : d->buttons,
                               ask ? 1 : d->button, ask, d->initial, d->colour);
}

int qbrt_plat_dialog_poll(qbrt_dialog_answer *a) {
    int button = qbrt_browser_js_box_answer();
    char *text;
    if (button < 0)
        return 0;
    a->button = button;
    if (!button || box->kind == QBRT_DIALOG_MESSAGE)
        return 1;
    text = qbrt_browser_js_box_text();
    if (box->kind == QBRT_DIALOG_COLOUR) {
        a->colour = text ? 0xFF000000u | (uint32_t)strtoul(text + 1, NULL, 16) : 0;
        free(text);
        return 1;
    }
    if (!text && (text = malloc(strlen(box->initial) + 1)))
        strcpy(text, box->initial);
    a->text = text;
    return 1;
}

static int ends_in_slash(const char *path) {
    size_t n = strlen(path);
    return n > 0 && path[n - 1] == '/';
}

/* The folder a new name is to be made in exists. */
static int has_folder(const char *path) {
    char dir[4096]; /* PATH_MAX */
    size_t n = strlen(path);
    if (n == 0 || n >= sizeof dir)
        return 0;
    while (n > 0 && path[n - 1] == '/')
        n--;
    while (n > 0 && path[n - 1] != '/')
        n--;
    if (n == 0)
        return 1;
    memcpy(dir, path, n);
    dir[n] = '\0';
    return qbrt_plat_path_kind(dir) == 2;
}

/* A file's name with a slash after it is no name of a file to rename()
 * (ENOTDIR, after ENOENT for the folder of the new name); Emscripten's does
 * not look at the slash (conformance cases name_slash, name_slash_order). A
 * kept directory is a mount of its own, and rename() does not go from one to
 * another (docs/adr/1067-*.md). */
int qbrt_plat_rename(const char *from, const char *to) {
    int r;
    if ((ends_in_slash(from) || ends_in_slash(to)) && qbrt_plat_path_kind(from) == 1 && has_folder(to))
        return QBRT_PE_OTHER;
    r = qbrt_headless_rename(from, to);
    if (r == 0 || errno != EXDEV)
        return r;
    switch (qbrt_browser_js_move(from, to)) {
    case 0: return 0;
    case 1: return QBRT_PE_NOT_FOUND;
    case 2: return QBRT_PE_INVALID;
    default: return QBRT_PE_OTHER;
    }
}

void qbrt_plat_present_frame(const uint32_t *bgra, int w, int h) {
    const uint32_t *px;
    int pw, ph, autodisp;
    qbrt_headless_present_frame(bgra, w, h);
    if (qbrt_gfx_window_page(&px, &pw, &ph, &autodisp))
        show(bgra, w, h, 0);
}

void qbrt_plat_present_window(const uint32_t *bgra, int w, int h) {
    show(bgra, w, h, 0);
}

void qbrt_plat_window_show(void) {
}

void qbrt_plat_window_title(const char *title) {
    qbrt_browser_js_title(title);
}

void qbrt_plat_window_icon(const uint32_t *bgra, int w, int h) {
    qbrt_browser_js_icon(bgra, w, h);
}

/* The clipboard as the program sees it (docs/adr/1709-*.md): the text it set
 * last, or one the user has pasted since. */
static char *clipboard;

void qbrt_plat_clipboard_set_text(const char *text) {
    size_t n = strlen(text) + 1;
    char *copy = malloc(n);
    if (!copy)
        return;
    memcpy(copy, text, n);
    free(clipboard);
    clipboard = copy;
    qbrt_browser_js_clipboard_set(text);
}

char *qbrt_plat_clipboard_text(void) {
    char *pasted = qbrt_browser_js_clipboard_pasted(), *copy;
    const char *text;
    size_t n;
    if (pasted) {
        free(clipboard);
        clipboard = pasted;
    }
    text = clipboard ? clipboard : "";
    n = strlen(text) + 1;
    copy = malloc(n);
    if (copy)
        memcpy(copy, text, n);
    return copy;
}

/* A page does not move its window or minimise it (docs/adr/1700-*.md). */
void qbrt_plat_window_move(int32_t x, int32_t y, int middle) {
    (void)x;
    (void)y;
    (void)middle;
}

void qbrt_plat_window_minimise(void) {
}

void qbrt_plat_window_resize(int mode) {
    qbrt_browser_js_resize(mode);
}

/* The page has the say over the window's size: it reports the one that it has room
 * for (docs/adr/1701-*.md), and draws a screen of any other as well. */
void qbrt_plat_window_size(int w, int h) {
    (void)w;
    (void)h;
}

int qbrt_plat_window_enlarge(int w, int h) {
    (void)w;
    (void)h;
    return 0;
}

void qbrt_plat_fullscreen_request(int mode, int smooth) {
    qbrt_browser_js_fullscreen_request(mode, smooth);
}

int qbrt_plat_fullscreen_mode(void) {
    return qbrt_browser_js_fullscreen_mode();
}

void qbrt_plat_desktop_size(int32_t *w, int32_t *h) {
    *w = qbrt_browser_js_desktop_width();
    *h = qbrt_browser_js_desktop_height();
}

/* A page has no close button the program can see: leaving it ends it. */
int qbrt_plat_exit_requests(void) {
    return 0;
}

/* Where the canvas is drawn in the stage; 0 until a frame has been shown. */
int qbrt_plat_screen_place(int32_t *x1, int32_t *y1, float *x_scale, float *y_scale) {
    float p[4];
    const uint32_t *px;
    int w, h, autodisp;
    if (!qbrt_gfx_window_page(&px, &w, &h, &autodisp))
        return qbrt_headless_screen_place(x1, y1, x_scale, y_scale);
    if (!qbrt_browser_js_screen_place(p)) {
        qbrt_headless_screen_place(x1, y1, x_scale, y_scale);
        return 0;
    }
    *x1 = (int32_t)p[0];
    *y1 = (int32_t)p[1];
    *x_scale = p[2];
    *y_scale = p[3];
    return 1;
}

/* The page's events first, then the headless backend's input script. */
int qbrt_plat_poll_input(qbrt_input_event *ev) {
    int e[6];
    if (qbrt_browser_js_poll_input(e)) {
        memset(ev, 0, sizeof *ev);
        ev->type = e[0];
        ev->code = e[1];
        ev->value = e[2];
        ev->mods = e[3];
        ev->x = e[4];
        ev->y = e[5];
        return 1;
    }
    return qbrt_headless_poll_input(ev);
}

/* The page's keys can always arrive. */
int qbrt_plat_key_can_arrive(void) {
    return 1;
}

/* Gamepads (navigator.getGamepads) first, then the headless pad script. */
int qbrt_plat_pad_poll(qbrt_pad_event *ev) {
    static char name[256];
    float e[8];
    if (qbrt_browser_js_pad_poll(e, name, (int)sizeof name)) {
        memset(ev, 0, sizeof *ev);
        ev->type = (int)e[0];
        ev->pad = (int)e[1];
        ev->index = (int)e[2];
        ev->value = e[3];
        ev->buttons = (int)e[4];
        ev->axes = (int)e[5];
        ev->vendor = (int)e[6];
        ev->product = (int)e[7];
        ev->name = name;
        return 1;
    }
    return qbrt_headless_pad_poll(ev);
}

uint64_t qbrt_plat_time_ns(void) {
    uint64_t now = qbrt_headless_time_ns();
    auto_display(now);
    return now;
}

/* The host waits between steps (browser.js schedules the next step wait_ns
 * after a wait yield), so a sleep only waits out what is left of it then:
 * browser.js gives the end as the time of that yield plus ns, or now plus
 * ns when the sleep did not follow a wait yield. The rest is spun out. */
void qbrt_plat_sleep_ns(uint64_t ns) {
    double end = qbrt_browser_js_sleep_end((double)ns / 1e6);
    while (emscripten_get_now() < end)
        auto_display(qbrt_headless_time_ns());
    auto_display(qbrt_headless_time_ns());
}

/* Audio (docs/adr/1057-*.md): every frame goes through the headless backend
 * first, so QBRT_AUDIO_WAV works as elsewhere; then to Web Audio when the
 * page has an AudioContext, else the headless queue drains in real time, as
 * the sdl2 backend does without a device. */
static int audio; /* 1 Web Audio, -1 headless queue, 0 not tried */

static int audio_ready(void) {
    if (audio)
        return audio == 1;
    audio = qbrt_headless_audio_drain() != 0 && qbrt_browser_js_audio_rate() > 0 ? 1 : -1;
    if (qbrt_headless_audio_drain() != 0)
        qbrt_headless_audio_drain_realtime();
    return audio == 1;
}

size_t qbrt_plat_push_audio(const float *samples, size_t frames, int rate) {
    qbrt_headless_push_audio(samples, frames, rate);
    if (frames && audio_ready()) {
        qbrt_browser_js_audio_push(QBRT_AUDIO_VOICES, samples, (int)frames);
        qbrt_browser_js_audio_start();
    }
    return frames;
}

int qbrt_plat_audio_live(void) {
    return audio_ready() || qbrt_headless_audio_live();
}

void qbrt_plat_push_voices(const qbrt_plat_voice voices[QBRT_AUDIO_VOICES], int rate) {
    int n = 0;
    qbrt_headless_push_voices(voices, rate);
    if (!audio_ready())
        return;
    for (int v = 0; v < QBRT_AUDIO_VOICES; v++)
        if (voices[v].frames) {
            qbrt_browser_js_audio_push(v, voices[v].samples, (int)voices[v].frames);
            n++;
        }
    if (n)
        qbrt_browser_js_audio_start();
}

int qbrt_plat_audio_rate(void) {
    return audio_ready() ? qbrt_browser_js_audio_rate() : qbrt_headless_audio_rate();
}

size_t qbrt_plat_audio_queued(void) {
    if (!audio_ready())
        return qbrt_headless_audio_queued();
    return (size_t)qbrt_browser_js_audio_queued();
}

void qbrt_plat_shutdown(void) {
    qbrt_browser_js_shutdown();
    qbrt_headless_shutdown();
    console_flush();
}

/* --- the host entry for browser.js --------------------------------------- */

static qbrt_host_step_info last_step;

/* Creates the program's context; argv as the page gives it. 0 or -1. */
EMSCRIPTEN_KEEPALIVE int qbrt_browser_start(int argc, char **argv, double poll_budget_ns) {
    if (poll_budget_ns >= 0)
        qbrt_host_set_poll_budget((uint64_t)poll_budget_ns);
    return qbrt_host_start(argc, argv);
}

/* One step: returns QBRT_STEP_*; the wait and exit status are read after. */
EMSCRIPTEN_KEEPALIVE int qbrt_browser_step(void) {
    qbrt_host_step(&last_step);
    return last_step.kind;
}

/* The wait of the last QBRT_STEP_WAIT in ms; -1 for QBRT_WAIT_INPUT. */
EMSCRIPTEN_KEEPALIVE double qbrt_browser_wait_ms(void) {
    if (last_step.wait_ns == QBRT_WAIT_INPUT)
        return -1;
    return (double)last_step.wait_ns / 1e6;
}

EMSCRIPTEN_KEEPALIVE int qbrt_browser_exit_code(void) {
    return last_step.exit_code;
}
