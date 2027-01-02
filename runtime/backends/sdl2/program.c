/*
 * sdl2 backend: the platform calls the window layer replaces (layer.h), on
 * the program's side. This file includes no SDL header: every SDL call is a
 * host operation of sdl2.c or pads.c, run through qbrt_host_call, so in
 * host-driven mode the window, its events and presentation, the audio
 * device and the controllers are all handled on the host's thread
 * (docs/adr/1222-*.md). What the program sees is decided here, on its own
 * side, at the same points as straight through: when the window's events
 * are read, when automatic display shows the display page, when a close
 * request ends the program.
 */
#include "../../platform.h"
#include "../../core/qbrt.h"
#include "layer.h"

#include <stdint.h>

/* How often the window's events are read while the program runs without
 * presenting (TIMER, _DELAY, _LIMIT). */
#define PUMP_NS 4000000u
/* The shortest interval between two automatically displayed frames. */
#define AUTO_NS 16000000u

static uint64_t last_pump;
static int exit_blocked, exit_value;
static int audio;     /* 1 device open, -1 none, 0 not tried */
static int audio_freq;

/* Runs a host operation, then acts on the close requests it read: closing
 * the window ends the program as SYSTEM does, unless the program has called
 * _EXIT, which then reports it. */
static void host(void (*op)(void *), void *arg) {
    qbrt_host_call(op, arg);
    if (!qbrt_sdl2_closes)
        return;
    qbrt_sdl2_closes = 0;
    if (!exit_blocked)
        qbrt_system(0);
    exit_value |= 1;
}

static void pump(void) {
    if (qbrt_sdl2_video == 1 || qbrt_sdl2_clipboard == 1)
        host(qbrt_sdl2_op_pump, NULL);
}

/* Fetches the size that waits, as an event. A change of the program's own comes
 * first: it gives the window its size, and the one that waited may be gone then. */
static int take_size(qbrt_input_event *ev) {
    qbrt_sdl2_input in;
    if (!qbrt_sdl2_resized)
        return 0;
    qbrt_gfx_window_settle();
    in.ev = ev;
    in.size_only = 1;
    host(qbrt_sdl2_op_input, &in);
    return in.got;
}

/* Hands a new size on to the runtime at once: a program that reads no input must
 * see its window go back to the screen's size or shape too. */
static void pass_size(void) {
    qbrt_input_event ev;
    if (take_size(&ev))
        qbrt_window_resized(ev.x, ev.y, ev.value);
}

static void pump_window(void) {
    pump();
    pass_size();
}

/* With no window, or a display page the window does not show (a text
 * page), the headless answer. A page the window will show counts as not
 * shown until the window has drawn it. */
int qbrt_plat_screen_place(int32_t *x1, int32_t *y1, float *x_scale, float *y_scale) {
    const uint32_t *px;
    int w, h, autodisp;
    qbrt_sdl2_place p;
    if (qbrt_sdl2_video < 0 || !qbrt_gfx_window_page(&px, &w, &h, &autodisp))
        return qbrt_headless_screen_place(x1, y1, x_scale, y_scale);
    host(qbrt_sdl2_op_place, &p);
    if (!p.shown) {
        qbrt_headless_screen_place(x1, y1, x_scale, y_scale);
        return 0;
    }
    *x1 = p.x1;
    *y1 = p.y1;
    *x_scale = p.x_scale;
    *y_scale = p.y_scale;
    return 1;
}

/* The window's input first, then the headless backend's input script. */
int qbrt_plat_poll_input(qbrt_input_event *ev) {
    qbrt_sdl2_input in;
    if (qbrt_sdl2_video == 1) {
        in.ev = ev;
        in.size_only = 0;
        host(qbrt_sdl2_op_input, &in);
        if (in.got || take_size(ev))
            return 1;
    }
    if (!qbrt_headless_poll_input(ev))
        return 0;
    /* the script's "resize W H" gives the real window that size too */
    if (ev->type == QBRT_EV_RESIZE && qbrt_sdl2_video == 1)
        qbrt_plat_window_size(ev->x, ev->y);
    return 1;
}

/* A window's keys can always arrive, also in the moments before the first page is shown
 * in it; with no window, the input script's. */
int qbrt_plat_key_can_arrive(void) {
    const uint32_t *px;
    int w, h, autodisp;
    return qbrt_sdl2_video == 1 || (qbrt_sdl2_video == 0 && qbrt_gfx_window_page(&px, &w, &h, &autodisp)) ||
           qbrt_headless_key_can_arrive();
}

int qbrt_plat_pad_poll(qbrt_pad_event *ev) {
    qbrt_sdl2_pad p;
    if (qbrt_headless_pad_poll(ev))
        return 1;
    p.ev = ev;
    host(qbrt_sdl2_op_pad_poll, &p);
    return p.got;
}

/* Automatic display: the display page, at most once every AUTO_NS, while
 * _AUTODISPLAY is on and the program has a shown window. Only the window
 * gets these frames, not the headless frame output. */
static void auto_display(uint64_t now) {
    qbrt_sdl2_frame f;
    int autodisp;
    if (qbrt_sdl2_video < 0 || now - qbrt_sdl2_last_show < AUTO_NS)
        return;
    if (!qbrt_gfx_window_page(&f.px, &f.w, &f.h, &autodisp) || !autodisp)
        return;
    f.pump = 0;
    qbrt_gfx_window_settle();
    host(qbrt_sdl2_op_show, &f);
}

static void pump_if_due(uint64_t now) {
    if (qbrt_sdl2_video < 0 || now - last_pump < PUMP_NS)
        return;
    last_pump = now;
    auto_display(now);
    pump_window();
}

/* A $CONSOLE:ONLY program can present a 32-bit screen too, but it has no
 * window to show it in. */
void qbrt_plat_present_frame(const uint32_t *bgra, int w, int h) {
    const uint32_t *px;
    int pw, ph, autodisp;
    qbrt_sdl2_frame f;
    qbrt_headless_present_frame(bgra, w, h);
    if (!qbrt_gfx_window_page(&px, &pw, &ph, &autodisp))
        return;
    f.px = bgra;
    f.w = w;
    f.h = h;
    f.pump = 1;
    host(qbrt_sdl2_op_show, &f);
    pass_size();
}

void qbrt_plat_present_window(const uint32_t *bgra, int w, int h) {
    qbrt_sdl2_frame f;
    f.px = bgra;
    f.w = w;
    f.h = h;
    f.pump = 1;
    host(qbrt_sdl2_op_show, &f);
    pass_size();
}

void qbrt_plat_window_show(void) {
}

void qbrt_plat_window_title(const char *title) {
    host(qbrt_sdl2_op_title, (void *)title);
}

void qbrt_plat_window_icon(const uint32_t *bgra, int w, int h) {
    qbrt_sdl2_frame f;
    f.px = bgra;
    f.w = w;
    f.h = h;
    f.pump = 0;
    host(qbrt_sdl2_op_icon, &f);
}

void qbrt_plat_window_move(int32_t x, int32_t y, int middle) {
    qbrt_sdl2_move m;
    m.x = x;
    m.y = y;
    m.middle = middle;
    host(qbrt_sdl2_op_move, &m);
}

void qbrt_plat_window_minimise(void) {
    host(qbrt_sdl2_op_minimise, NULL);
}

void qbrt_plat_clipboard_set_text(const char *text) {
    host(qbrt_sdl2_op_clipboard_set, (void *)text);
}

char *qbrt_plat_clipboard_text(void) {
    char *text = NULL;
    host(qbrt_sdl2_op_clipboard_get, &text);
    return text;
}

static int message_button;
static int asking; /* QBRT_DIALOG_MESSAGE, or another kind: a tool shows it */

/* _MESSAGEBOX is SDL's, which returns when it is answered; the others run on
 * the program's side, as a process it polls. */
int qbrt_plat_dialog_start(const qbrt_dialog *d) {
    int usable;
    host(qbrt_sdl2_op_dialogs, &usable);
    if (!usable)
        return 0;
    asking = d->kind;
    if (d->kind == QBRT_DIALOG_MESSAGE) {
        qbrt_sdl2_message m;
        m.d = d;
        host(qbrt_sdl2_op_message, &m);
        message_button = m.button;
        return 1;
    }
    return qbrt_sdl2_tool_start(d);
}

int qbrt_plat_dialog_poll(qbrt_dialog_answer *a) {
    if (asking != QBRT_DIALOG_MESSAGE)
        return qbrt_sdl2_tool_poll(a);
    a->button = message_button;
    return 1;
}

void qbrt_plat_window_resize(int mode) {
    host(qbrt_sdl2_op_resize, &mode);
}

void qbrt_plat_window_size(int w, int h) {
    qbrt_sdl2_size sz;
    sz.w = w;
    sz.h = h;
    host(qbrt_sdl2_op_size, &sz);
}

/* QBRT_WINDOW_ENLARGE=0 opens every window at the screen's own size, as qb64pe
 * does: for comparing the two. */
int qbrt_plat_window_enlarge(int w, int h) {
    const char *e = qbrt_plat_getenv("QBRT_WINDOW_ENLARGE");
    qbrt_sdl2_size sz;
    if (qbrt_sdl2_video < 0 || (e && e[0] == '0' && !e[1]))
        return 1;
    sz.w = w;
    sz.h = h;
    host(qbrt_sdl2_op_enlarge, &sz);
    return sz.times;
}

void qbrt_plat_fullscreen_request(int mode, int smooth) {
    qbrt_sdl2_fullscreen fs;
    fs.mode = mode;
    fs.smooth = smooth;
    host(qbrt_sdl2_op_fullscreen, &fs);
}

int qbrt_plat_fullscreen_mode(void) {
    qbrt_sdl2_fullscreen fs;
    host(qbrt_sdl2_op_fullscreen_mode, &fs);
    return fs.mode;
}

void qbrt_plat_desktop_size(int32_t *w, int32_t *h) {
    qbrt_sdl2_size sz;
    host(qbrt_sdl2_op_desktop, &sz);
    *w = sz.w;
    *h = sz.h;
}

int qbrt_plat_exit_requests(void) {
    int x;
    exit_blocked = 1;
    pump();
    x = exit_value;
    exit_value = 0;
    return x;
}

uint64_t qbrt_plat_time_ns(void) {
    uint64_t now = qbrt_headless_time_ns();
    pump_if_due(now);
    return now;
}

void qbrt_plat_sleep_ns(uint64_t ns) {
    uint64_t end, now;
    if (qbrt_sdl2_video < 0) {
        qbrt_headless_sleep_ns(ns);
        return;
    }
    end = qbrt_headless_time_ns() + ns;
    for (now = qbrt_headless_time_ns(); now < end; now = qbrt_headless_time_ns()) {
        last_pump = now;
        auto_display(now);
        pump_window();
        qbrt_headless_sleep_ns(end - now < PUMP_NS ? end - now : PUMP_NS);
    }
    /* a sleep that came back late has ended the wait: the page has not been looked at since */
    auto_display(now);
}

/* Audio (docs/adr/1057-*.md, sdl2.c): every pushed frame goes through the
 * headless backend first, so QBRT_AUDIO_WAV captures exactly what is
 * queued. Once the device has been tried, its rate is known here; with no
 * device the headless queue answers without a host operation. */
static void audio_op(void (*op)(void *), qbrt_sdl2_audio *a) {
    host(op, a);
    if (audio == 0 && a->rate)
        qbrt_headless_audio_drain_realtime();
    audio = a->rate ? 1 : -1;
    audio_freq = a->rate;
}

size_t qbrt_plat_push_audio(const float *samples, size_t frames, int rate) {
    qbrt_sdl2_audio a;
    qbrt_headless_push_audio(samples, frames, rate);
    if (frames && audio >= 0) {
        a.samples = samples;
        a.frames = frames;
        audio_op(qbrt_sdl2_op_audio_push, &a);
    }
    return frames;
}

int qbrt_plat_audio_rate(void) {
    qbrt_sdl2_audio a;
    if (audio == 0)
        audio_op(qbrt_sdl2_op_audio_rate, &a);
    return audio == 1 ? audio_freq : qbrt_headless_audio_rate();
}

int qbrt_plat_audio_live(void) {
    qbrt_plat_audio_rate(); /* opens the device if it has not been tried */
    return audio == 1 || qbrt_headless_audio_live();
}

void qbrt_plat_push_voices(const qbrt_plat_voice voices[QBRT_AUDIO_VOICES], int rate) {
    qbrt_sdl2_audio a;
    qbrt_headless_push_voices(voices, rate);
    if (audio == 1) {
        a.voices = voices;
        audio_op(qbrt_sdl2_op_audio_push_voices, &a);
    }
}

size_t qbrt_plat_audio_queued(void) {
    qbrt_sdl2_audio a;
    if (audio < 0)
        return qbrt_headless_audio_queued();
    audio_op(qbrt_sdl2_op_audio_queued, &a);
    return audio == 1 ? a.frames : qbrt_headless_audio_queued();
}

void qbrt_plat_shutdown(void) {
    qbrt_sdl2_tool_stop();
    host(qbrt_sdl2_op_shutdown, NULL);
    audio = -1;
    qbrt_headless_shutdown();
}
