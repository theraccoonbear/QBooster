/*
 * The window: _FULLSCREEN (statement and function), Alt+Enter, _SMOOTH,
 * _EXIT, _MOUSESHOW, _MOUSEX, _MOUSEY, _TITLE, _TITLE$; the file drop words,
 * _SCREENX, _SCREENY and _WINDOWHANDLE; _SCREENMOVE, _SCREENICON,
 * _SCREENEXISTS.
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

void qbrt_resize(int mode) {
    qbrt_plat_window_resize(mode);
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
    qbrt_img *d = &qbrt_gfx_imgs[qbrt_gfx_display_index];
    int shown = qbrt_plat_screen_place(x1, y1, xs, ys);
    *w = *h = 0;
    if (!qbrt_gfx_screen_shown() || !shown)
        return;
    *w = d->text ? d->width * qbrt_gfx_fontwidth(d->font) : d->width;
    *h = d->text ? d->height * qbrt_gfx_fontheight(d->font) : d->height;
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
