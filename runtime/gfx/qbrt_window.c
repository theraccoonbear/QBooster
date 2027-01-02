/*
 * The window: _FULLSCREEN (statement and function), Alt+Enter, _SMOOTH,
 * _EXIT, _MOUSESHOW, _MOUSEX, _MOUSEY, _TITLE, _TITLE$; the file drop words,
 * _SCREENX, _SCREENY and _WINDOWHANDLE; _SCREENMOVE, _SCREENICON,
 * _SCREENEXISTS; $RESIZE, _RESIZE (statement and function), _RESIZEWIDTH,
 * _RESIZEHEIGHT, _SCALEDWIDTH and _SCALEDHEIGHT.
 *
 * sub__fullscreen, func__fullscreen, func__fullscreensmooth, func__mousex
 * and func__mousey are ports of QB64-PE 4.5.0 internal/c/libqb.cpp; the
 * full-screen mode the backend has applied stands for libqb's full_screen,
 * the request not yet applied for full_screen_set. For the mouse, the screen
 * as shown is the display page, or nothing with no window, under
 * $SCREENHIDE or before the window has shown a frame, where libqb has the
 * last frame it drew: so then _MOUSEX and _MOUSEY read -1 on a 32-bit display
 * page and 0 on a text page (window_console, win_exit_mouse,
 * win_mouse_text_hidden), and otherwise the pointer
 * position on the screen, clamped to the display page (win_mouse,
 * win_mouse_text, win_exit_mouse_shown, win_screenshow).
 *
 * Original code: Copyright 2007-2022 Galleon & The QB64 Team,
 * Copyright 2022-2023 QB64 Phoenix Edition Team. MIT License.
 */
#include "qbrt_gfx_internal.h"
#include "../core/qbrt.h"
#include "../platform.h"

#include <math.h>
#include <stdlib.h>
#include <string.h>

static int fs_request = -1; /* full_screen_set */
static int fs_smooth;

void qbrt_fullscreen(int32_t method, int32_t passed) {
    int x = 0;
    if (method == 0 || method == 2)
        x = 1;
    if (method == 3)
        x = 2;
    fs_smooth = (passed & 1) != 0;
    if (qbrt_plat_fullscreen_mode() != x) {
        fs_request = x;
        qbrt_plat_fullscreen_request(x, fs_smooth);
    }
}

int32_t qbrt_fullscreen_get(void) {
    int applied = qbrt_plat_fullscreen_mode();
    if (fs_request == applied)
        fs_request = -1;
    return fs_request != -1 ? fs_request : applied;
}

/* sub__title and func__title: libqb keeps the text with one NUL added and
 * reads it back as a C string, so a title is cut at its first NUL byte
 * (title_basic). With an error pending the title stays as it was
 * (title_arg_error). Every backend gets that C string; with no window it is
 * only remembered. */
static char *title;

void qbrt_title(qbrt_str *t) {
    char *copy;
    if (qbrt_new_error)
        return;
    copy = malloc((size_t)t->len + 1);
    if (!copy)
        return;
    memcpy(copy, t->chr, (size_t)t->len);
    copy[t->len] = 0;
    free(title);
    title = copy;
    qbrt_plat_window_title(title);
}

qbrt_str *qbrt_title_get(void) {
    return title ? qbrt_str_lit(title, (int32_t)strlen(title)) : qbrt_str_lit("", 0);
}

/* sub__filedrop, func__filedrop, sub__finishdrop, func__totaldroppedfiles,
 * func__droppedfile, func__screenx, func__screeny and func__windowhandle:
 * only on Windows does libqb take drops and read the window's handle (its place
 * also on macOS). func__filedrop is compiled everywhere, but the flag it returns
 * is set on Windows only. So elsewhere these are the results, with or without a
 * window (filedrop_console, filedrop_window). */
void qbrt_acceptfiledrop(int32_t on_off) {
    (void)on_off;
}

int32_t qbrt_acceptfiledrop_get(void) {
    return 0;
}

void qbrt_finishdrop(void) {
}

int32_t qbrt_totaldroppedfiles(void) {
    return 0;
}

qbrt_str *qbrt_droppedfile(int32_t index, int32_t passed) {
    (void)index;
    (void)passed;
    return qbrt_str_lit("", 0);
}

int32_t qbrt_screenx(void) {
    return 0;
}

int32_t qbrt_screeny(void) {
    return 0;
}

uint64_t qbrt_windowhandle(void) {
    return 0;
}

/* sub__screenmove, sub_screenicon, func_screenicon and func_windowexists.
 * libqb's NEEDS_GLUT, error 5 while the program's window has not been started,
 * is compiled only into a program that has a window: under $SCREENHIDE it is
 * raised until _SCREENSHOW, in a $CONSOLE:ONLY program never
 * (screenmove_console, screenmove_hidden, screenmove_window). */
static int no_window_yet(void) {
    if (!qbrt_gfx_has_window() || qbrt_gfx_screen_shown())
        return 0;
    qbrt_error(5);
    return 1;
}

void qbrt_screenmove(int32_t x, int32_t y, int32_t passed) {
    if (qbrt_new_error)
        return;
    if (!passed || passed == 3) {
        qbrt_error(5);
        return;
    }
    if (qbrt_plat_fullscreen_mode() || no_window_yet() || !qbrt_gfx_has_window())
        return;
    qbrt_plat_window_move(x, y, passed == 1);
}

void qbrt_screenicon(void) {
    if (!no_window_yet() && qbrt_gfx_has_window())
        qbrt_plat_window_minimise();
}

int32_t qbrt_screenicon_get(void) {
    return 0;
}

int32_t qbrt_screenexists(void) {
    return qbrt_gfx_has_window() ? qbrt_gfx_screen_shown() : -1;
}

int32_t qbrt_desktopwidth(void) {
    int32_t w, h;
    qbrt_plat_desktop_size(&w, &h);
    return w;
}

int32_t qbrt_desktopheight(void) {
    int32_t w, h;
    qbrt_plat_desktop_size(&w, &h);
    return h;
}

int32_t qbrt_smooth_get(void) {
    return -fs_smooth;
}

int32_t qbrt_exit_get(void) {
    qbrt_yield(QBRT_YIELD_POLL);
    return qbrt_plat_exit_requests();
}

static void page_size(int32_t *w, int32_t *h) {
    qbrt_img *d = &qbrt_gfx_imgs[qbrt_gfx_display_index];
    *w = d->text ? d->width * qbrt_gfx_fontwidth(d->font) : d->width;
    *h = d->text ? d->height * qbrt_gfx_fontheight(d->font) : d->height;
}

/* The window's size and its resizes (docs/adr/1701-*.md), ports of libqb's
 * GLUT_RESHAPE_FUNC and of the part of GLUT_DISPLAY_REQUEST that gives the
 * window another size, with that size taken at once. They are kept here and not
 * in the backend, so that a program reads the same everywhere. libqb does this
 * when it draws a frame; here it is done when the program asks. */
static int win_w = 640, win_h = 400;           /* display_x, display_y */
static int win_prev_w = 640, win_prev_h = 400; /* display_x_prev, display_y_prev */
static int frame_w, frame_h;                   /* the frame last shown, 0 before one */
static int snapback = 1;                       /* resize_snapback: _RESIZE OFF */
static int snapback_w = 640, snapback_h = 400; /* resize_snapback_x, resize_snapback_y */
static int fit;                                /* resize_auto: 1 _STRETCH, 2 _SMOOTH */
static float fit_accepted = 640.0f / 400.0f;   /* resize_auto_accept_aspect */
static int resized, resized_w, resized_h;      /* resize_event, resize_event_x, resize_event_y */
static int scaled_w = 640, scaled_h = 400;     /* environment_2d__screen_scaled_width, _height */
static int was_full;                           /* full screen was in effect when last looked at */
/* No part of libqb: a $RESIZE:STRETCH or SMOOTH window is given a multiple of the
 * screen's size where the backend asks for that (qbrt_plat_window_enlarge,
 * docs/adr/1054-*.md), and its user's size outlasts full screen */
static int enlarge;  /* wanted: the scaling is $RESIZE's, and the statement has not ended it */
static int enlarged; /* the window has such a size, which qb64pe would not give, and no user's */
static int framed;   /* a frame has been looked at */
static int before_w, before_h, before_insisted; /* the window before full screen */
static float shown_ideal; /* the shape of the screen last shown outside full screen */
/* Nor this: the system refused the size that the runtime set, so the one the window
 * has is left alone until the program changes its screen or the _RESIZE state */
static int insisted;

static void size_window(int w, int h) {
    resized_w = w;
    resized_h = h;
    resized = 1;
    insisted = 0;
    win_prev_w = win_w;
    win_prev_h = win_h;
    win_w = w;
    win_h = h;
}

/* glutReshapeWindow: freeglut calls the reshape function itself and again for the
 * server's event, so the size before is then the new one too (win_resize_screen_stretch),
 * and there is an event even when the window has that size already (win_resize_scaled_edge). */
static void reshape_window(int w, int h) {
    size_window(w, h);
    win_prev_w = w;
    win_prev_h = h;
    qbrt_plat_window_size(w, h);
}

#define WINDOW_MAX 32767 /* so that no product of two sides overflows */

static int window_side(float v) {
    return v < 1.0f ? 1 : v > (float)WINDOW_MAX ? WINDOW_MAX : (int)v;
}

/* _STRETCH and _SMOOTH: the window gets the screen's shape, by the side that the
 * user changed most (win_resize_scaled), by its width after a change of the
 * program's (win_resize_screen_stretch). 1 when it had another shape. */
static int fit_window(float ideal) {
    float shape = (float)win_w / (float)win_h;
    int w, h;
    if (shape == fit_accepted || shape == ideal)
        return 0;
    if (win_prev_h == win_h || (win_prev_w != win_w && abs(win_prev_h - win_h) < abs(win_prev_w - win_w))) {
        w = win_w;
        h = window_side((float)w / ideal);
    } else {
        h = win_h;
        w = window_side((float)h * ideal);
    }
    fit_accepted = (float)w / (float)h;
    reshape_window(w, h);
    return 1;
}

/* The size that the program's screen asks for: its own, or a multiple of it. 0 when
 * qb64pe's rules hold: no enlarging here. */
static int own_size(int *w, int *h) {
    int k = enlarge ? qbrt_plat_window_enlarge(frame_w, frame_h) : 0;
    *w = frame_w;
    *h = frame_h;
    if (k < 1)
        return 0;
    if (frame_w <= WINDOW_MAX / k && frame_h <= WINDOW_MAX / k) {
        *w *= k;
        *h *= k;
    }
    return 1;
}

static void give_own_size(int always) {
    int w, h, k = own_size(&w, &h);
    if (always || w != win_w || h != win_h)
        reshape_window(w, h);
    enlarged = k;
}

/* After full screen libqb gives the window the screen's size. An enlarged one gets
 * its multiple, or the size its user had chosen, in the shape of the screen of now,
 * when that is no smaller. */
static void leave_full_screen(float ideal) {
    int w, h, bw = before_w, bh = before_h;
    if (own_size(&w, &h) && !enlarged) {
        if (ideal != shown_ideal) {
            bh = window_side((float)bw / ideal);
            before_insisted = 0;
        }
        if (bw >= w && bh >= h) {
            fit_accepted = (float)bw / (float)bh;
            reshape_window(bw, bh);
            insisted = before_insisted;
            return;
        }
    }
    give_own_size(1);
}

/* The size of the picture in full screen: without the bars of _SQUAREPIXELS (mode 2). */
static void scale_full_screen(int mode) {
    float window = (float)win_w / (float)win_h, screen = (float)frame_w / (float)frame_h;
    scaled_w = win_w;
    scaled_h = win_h;
    if (mode == 2 && window > screen)
        scaled_w = window_side((float)win_h * screen);
    else if (mode == 2 && window < screen)
        scaled_h = window_side((float)win_w / screen);
}

/* While automatic display is off, the frame is the last _DISPLAY's (win_resize_display).
 * In full screen the window's size is the display's, and a SCREEN does not change it;
 * the window that comes back after it has the size of the screen of that moment
 * (win_resize_fullscreen, win_resize_fullscreen_screen; leave_full_screen). */
static void window_settle(void) {
    int new_frame, full, w, h;
    float ideal;
    if (!qbrt_gfx_screen_shown())
        return;
    qbrt_gfx_init();
    if (qbrt_autodisplay_get())
        page_size(&frame_w, &frame_h);
    if (!frame_w)
        return;
    full = qbrt_plat_fullscreen_mode();
    if (full) {
        if (!was_full) {
            before_w = win_w;
            before_h = win_h;
            before_insisted = insisted;
        }
        was_full = 1;
        scale_full_screen(full);
        return;
    }
    new_frame = frame_w != snapback_w || frame_h != snapback_h;
    snapback_w = frame_w;
    snapback_h = frame_h;
    ideal = (float)frame_w / (float)frame_h;
    if (was_full) {
        was_full = 0;
        leave_full_screen(ideal);
    } else if ((enlarged ? new_frame : !framed) && own_size(&w, &h)) {
        give_own_size(0);
    } else if (insisted && !new_frame) {
        ; /* the window stays as it is */
    } else if (fit && fit_window(ideal)) {
        ;
    } else if (snapback || new_frame) {
        give_own_size(0);
    }
    framed = 1;
    shown_ideal = ideal;
    scaled_w = fit ? win_w : frame_w;
    scaled_h = fit ? win_h : frame_h;
}

void qbrt_gfx_window_frame(void) {
    if (!qbrt_gfx_screen_shown())
        return;
    page_size(&frame_w, &frame_h);
    window_settle();
}

void qbrt_gfx_window_settle(void) {
    window_settle();
}

void qbrt_window_resized(int32_t w, int32_t h, int stays) {
    if (w < 1 || h < 1 || w > WINDOW_MAX || h > WINDOW_MAX || !qbrt_gfx_screen_shown())
        return;
    window_settle();
    if (w == win_w && h == win_h) { /* no event (win_resize_latest) */
        if (!stays && insisted) {   /* but the backend asks to try again */
            insisted = 0;
            window_settle();
        }
        return;
    }
    if (!stays && !qbrt_plat_fullscreen_mode())
        enlarged = 0;
    size_window(w, h);
    insisted = stays;
    window_settle();
}

void qbrt_gfx_window_scale(float *x_scale, float *y_scale) {
    window_settle();
    *x_scale = frame_w ? (float)scaled_w / (float)frame_w : 1.0f;
    *y_scale = frame_h ? (float)scaled_h / (float)frame_h : 1.0f;
}

static void tell_resize_mode(void) {
    qbrt_plat_window_resize(snapback ? QBRT_RESIZE_OFF : fit == 1 ? QBRT_RESIZE_STRETCH : fit == 2 ? QBRT_RESIZE_SMOOTH : QBRT_RESIZE_ON);
}

void qbrt_resize(int mode) {
    snapback = mode == QBRT_RESIZE_OFF;
    fit = mode == QBRT_RESIZE_STRETCH ? 1 : mode == QBRT_RESIZE_SMOOTH ? 2 : 0;
    enlarge = fit != 0;
    enlarged = framed = 0;
    tell_resize_mode();
}

void qbrt_resize_set(int32_t on_off, int32_t stretch_smooth) {
    window_settle();
    if (on_off)
        snapback = on_off == 2;
    fit = stretch_smooth;
    insisted = 0;
    tell_resize_mode();
    if (fit && !snapback)
        return;
    /* the window that was enlarged for the scaling goes back to the screen's size with it */
    enlarge = 0;
    if (enlarged && !qbrt_plat_fullscreen_mode() && (win_w != frame_w || win_h != frame_h))
        reshape_window(frame_w, frame_h);
    enlarged = 0;
}

/* func__resize: 0 under _RESIZE OFF, and the event waits for ON (win_resize_statement). */
int32_t qbrt_resize_get(void) {
    int was;
    qbrt_input_pump();
    window_settle();
    if (snapback)
        return 0;
    was = resized;
    resized = 0;
    return -was;
}

int32_t qbrt_resizewidth(void) {
    qbrt_input_pump();
    window_settle();
    return resized_w;
}

int32_t qbrt_resizeheight(void) {
    qbrt_input_pump();
    window_settle();
    return resized_h;
}

int32_t qbrt_scaledwidth(void) {
    qbrt_input_pump();
    window_settle();
    return scaled_w;
}

int32_t qbrt_scaledheight(void) {
    qbrt_input_pump();
    window_settle();
    return scaled_h;
}

void qbrt_mouseshow(void) {
}

/* libqb's keydown, ALT+ENTER, with fullscreen_allowedmode 0 (there is no
 * _ALLOWFULLSCREEN): the next of off, _STRETCH, _STRETCH _SMOOTH,
 * _SQUAREPIXELS, _SQUAREPIXELS _SMOOTH (win_alt_enter). */
void qbrt_fullscreen_alt_enter(void) {
    static const int modes[5] = {0, 1, 1, 2, 2}, smooth[5] = {0, 0, 1, 0, 1};
    int mode = qbrt_fullscreen_get(), combo = 0;
    if (mode == 1)
        combo = fs_smooth ? 2 : 1;
    else if (mode == 2)
        combo = fs_smooth ? 4 : 3;
    combo = combo == 4 ? 0 : combo + 1;
    fs_smooth = smooth[combo];
    if (qbrt_plat_fullscreen_mode() != modes[combo]) {
        fs_request = modes[combo];
        qbrt_plat_fullscreen_request(modes[combo], fs_smooth);
    }
}

/* func__mousex and func__mousey: the pointer's window pixel to the screen
 * pixel under it (screen_place: libqb's environment_2d__screen_x1 and
 * _x_scale; extent: the size of the screen as shown, 0 while it is not),
 * clamped to the display page; on a text page the character cell. */
static float mouse_coord(int32_t v, int32_t place, float scale, int32_t extent, int32_t page, int32_t cell) {
    float f;
    int32_t x2;
    v -= place;
    v = qbrt_qbr_float_to_long((((float)v + 0.5f) / scale) - 0.5f);
    if (v < 0)
        v = 0;
    if (v >= extent)
        v = extent - 1;
    if (cell)
        page *= cell;
    if (v >= page)
        v = page - 1;
    if (!cell)
        return (float)v;
    f = (float)v;
    f = f / (float)cell + 0.5f;
    x2 = qbrt_qbr_float_to_long(f);
    if (x2 > v)
        f -= 0.001f;
    if (x2 < v)
        f += 0.001f;
    return (float)floor(f + 0.5);
}

/* The display page's size in pixels and where the window shows it; the size
 * is 0 while no frame of it has been shown. */
static void shown_screen(int32_t *w, int32_t *h, int32_t *x1, int32_t *y1, float *xs, float *ys) {
    int shown = qbrt_plat_screen_place(x1, y1, xs, ys);
    *w = *h = 0;
    if (!qbrt_gfx_screen_shown() || !shown)
        return;
    page_size(w, h);
}

void qbrt_screen_shown_size(int32_t *w, int32_t *h) {
    int32_t x1, y1;
    float xs, ys;
    qbrt_gfx_init();
    shown_screen(w, h, &x1, &y1, &xs, &ys);
}

float qbrt_mousex(void) {
    qbrt_img *d;
    int32_t x, y, x1, y1, w, h;
    float xs, ys;
    qbrt_gfx_init();
    d = &qbrt_gfx_imgs[qbrt_gfx_display_index];
    qbrt_mouse_pos(&x, &y);
    shown_screen(&w, &h, &x1, &y1, &xs, &ys);
    return mouse_coord(x, x1, xs, w, d->width, d->text ? qbrt_gfx_fontwidth(d->font) : 0);
}

float qbrt_mousey(void) {
    qbrt_img *d;
    int32_t x, y, x1, y1, w, h;
    float xs, ys;
    qbrt_gfx_init();
    d = &qbrt_gfx_imgs[qbrt_gfx_display_index];
    qbrt_mouse_pos(&x, &y);
    shown_screen(&w, &h, &x1, &y1, &xs, &ys);
    return mouse_coord(y, y1, ys, h, d->height, d->text ? qbrt_gfx_fontheight(d->font) : 0);
}
