/*
 * The window: _FULLSCREEN (statement and function), _SMOOTH, _EXIT,
 * _MOUSESHOW, _MOUSEINPUT, _MOUSEX, _MOUSEY.
 *
 * sub__fullscreen, func__fullscreen and func__fullscreensmooth are ports of
 * QB64-PE 4.5.0 internal/c/libqb.cpp; the full-screen mode the backend has
 * applied stands for libqb's full_screen, the request not yet applied for
 * full_screen_set. The mouse values are pinned by cases, not ported: with no
 * mouse message, _MOUSEX and _MOUSEY read 0 while the display page is a text
 * page (win_mouse_text_hidden, window_console), -1 on a 32-bit display page under
 * $SCREENHIDE (win_exit_mouse, win_mouse_text_hidden), and otherwise the
 * pointer position clamped to the display page (win_exit_mouse_shown,
 * win_screenshow), which is 0 before any message.
 *
 * Original code: Copyright 2007-2022 Galleon & The QB64 Team,
 * Copyright 2022-2023 QB64 Phoenix Edition Team. MIT License.
 */
#include "qbrt_gfx_internal.h"
#include "../core/qbrt.h"
#include "../platform.h"

static int fs_request = -1; /* full_screen_set */
static int fs_smooth;
static int32_t mouse_x, mouse_y;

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

int32_t qbrt_smooth_get(void) {
    return -fs_smooth;
}

int32_t qbrt_exit_get(void) {
    qbrt_yield(QBRT_YIELD_POLL);
    return qbrt_plat_exit_requests();
}

void qbrt_resize_stretch(void) {
    qbrt_plat_window_resize_stretch();
}

void qbrt_mouseshow(void) {
}

int32_t qbrt_mouseinput(void) {
    int32_t x, y;
    qbrt_yield(QBRT_YIELD_POLL);
    if (!qbrt_plat_mouse_poll(&x, &y))
        return 0;
    mouse_x = x;
    mouse_y = y;
    return -1;
}

static float mouse_coord(int32_t v, int32_t extent) {
    qbrt_img *d = &qbrt_gfx_imgs[qbrt_gfx_display_index];
    if (d->text)
        return 0;
    if (qbrt_gfx_screen_hidden())
        return -1;
    if (v >= extent)
        v = extent - 1;
    if (v < 0)
        v = 0;
    return (float)v;
}

float qbrt_mousex(void) {
    qbrt_gfx_init();
    return mouse_coord(mouse_x, qbrt_gfx_imgs[qbrt_gfx_display_index].width);
}

float qbrt_mousey(void) {
    qbrt_gfx_init();
    return mouse_coord(mouse_y, qbrt_gfx_imgs[qbrt_gfx_display_index].height);
}
