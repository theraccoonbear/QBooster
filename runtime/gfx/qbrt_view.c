/*
 * VIEW, WINDOW and PMAP: the graphics viewport and the window coordinates of
 * an image (ADR-1334).
 *
 * Port of qbg_sub_view, qbg_sub_window and func_pmap from QB64-PE 4.5.0
 * internal/c/libqb.cpp. The drawing statements read the state through
 * qbrt_gfx_map and the viewport fields (qbrt_draw.c, qbrt_getput.c). Pinned by
 * conformance/gfx_view_*.bas, gfx_window_*.bas and gfx_pmap*.bas.
 *
 * Original code: Copyright 2007-2022 Galleon & The QB64 Team,
 * Copyright 2022-2023 QB64 Phoenix Edition Team. MIT License:
 *
 * Permission is hereby granted, free of charge, to any person obtaining a
 * copy of this software and associated documentation files (the
 * "Software"), to deal in the Software without restriction, including
 * without limitation the rights to use, copy, modify, merge, publish,
 * distribute, sublicense, and/or sell copies of the Software, and to permit
 * persons to whom the Software is furnished to do so, subject to the
 * following conditions: The above copyright notice and this permission
 * notice shall be included in all copies or substantial portions of the
 * Software. THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND.
 */
#include "qbrt_gfx_internal.h"
#include "../core/qbrt.h"

/* The frame VIEW's border colour draws: one pixel outside the viewport. */
static void view_border(qbrt_img *wp, uint32_t col) {
    int32_t bx, by;
    by = wp->view_y1 - 1;
    if (by >= 0 && by < wp->height)
        for (bx = wp->view_x1 - 1; bx <= wp->view_x2; bx++)
            if (bx >= 0 && bx < wp->width)
                qbrt_gfx_pset(wp, bx, by, col);
    by = wp->view_y2 + 1;
    if (by >= 0 && by < wp->height)
        for (bx = wp->view_x1 - 1; bx <= wp->view_x2; bx++)
            if (bx >= 0 && bx < wp->width)
                qbrt_gfx_pset(wp, bx, by, col);
    bx = wp->view_x1 - 1;
    if (bx >= 0 && bx < wp->width)
        for (by = wp->view_y1 - 1; by <= wp->view_y2; by++)
            if (by >= 0 && by < wp->height)
                qbrt_gfx_pset(wp, bx, by, col);
    bx = wp->view_x2 + 1;
    if (bx >= 0 && bx < wp->width)
        for (by = wp->view_y1 - 1; by <= wp->view_y2 + 1; by++)
            if (by >= 0 && by < wp->height)
                qbrt_gfx_pset(wp, bx, by, col);
}

/* qbg_sub_view; passed: 1 = the rectangle, 2 = SCREEN, 4 = fill colour, 8 =
 * border colour. */
void qbrt_view(int32_t x1, int32_t y1, int32_t x2, int32_t y2, uint32_t fillcolor, uint32_t bordercolor, int32_t passed) {
    qbrt_img *wp;
    int32_t t;
    if (qbrt_new_error)
        return;
    qbrt_gfx_init();
    wp = qbrt_gfx_wp();
    if (passed & 1) {
        if (x1 < 0 || x1 >= wp->width || y1 < 0 || y1 >= wp->height || x2 < 0 || x2 >= wp->width || y2 < 0 ||
            y2 >= wp->height) {
            qbrt_error(5);
            return;
        }
    } else if (passed & 14) {
        qbrt_error(5);
        return;
    }
    if (wp->text && (passed & 12)) {
        qbrt_unimplemented("VIEW with a fill or border colour on a text page or image");
        return;
    }

    wp->draw_ta = 0.0;
    wp->draw_scale = 1.0;

    if (passed & 1) {
        if (x2 < x1) {
            t = x1;
            x1 = x2;
            x2 = t;
        }
        if (y2 < y1) {
            t = y1;
            y1 = y2;
            y2 = t;
        }
        wp->view_x1 = x1;
        wp->view_y1 = y1;
        wp->view_x2 = x2;
        wp->view_y2 = y2;
        if (!(passed & 2)) {
            wp->view_offset_x = x1;
            wp->view_offset_y = y1;
        } else {
            wp->view_offset_x = 0;
            wp->view_offset_y = 0;
        }
        if (!wp->clipping_or_scaling)
            wp->clipping_or_scaling = 1;
    } else {
        wp->view_x1 = 0;
        wp->view_y1 = 0;
        wp->view_x2 = wp->width - 1;
        wp->view_y2 = wp->height - 1;
        wp->view_offset_x = 0;
        wp->view_offset_y = 0;
        if (wp->clipping_or_scaling == 1)
            wp->clipping_or_scaling = 0;
    }

    if (passed & 4)
        qbrt_gfx_boxfill(wp, wp->window_x1, wp->window_y1, wp->window_x2, wp->window_y2, fillcolor);
    if (passed & 8)
        view_border(wp, bordercolor);
}

/* qbg_sub_window; passed: 1 = the rectangle, 2 = SCREEN. */
void qbrt_window(float x1, float y1, float x2, float y2, int32_t passed) {
    qbrt_img *wp;
    float t, old_x, old_y;
    if (qbrt_new_error)
        return;
    qbrt_gfx_init();
    wp = qbrt_gfx_wp();
    if (wp->text || (!(passed & 1) && (passed & 2))) {
        qbrt_error(5);
        return;
    }

    /* the cursor in viewport coordinates, to be put back in window ones */
    if (wp->clipping_or_scaling == 2) {
        old_x = wp->x * wp->scaling_x + wp->scaling_offset_x;
        old_y = wp->y * wp->scaling_y + wp->scaling_offset_y;
    } else {
        old_x = wp->x;
        old_y = wp->y;
    }

    if (passed & 1) {
        if (x1 == x2 || y1 == y2) {
            qbrt_error(5);
            return;
        }
        if (x1 > x2) {
            t = x1;
            x1 = x2;
            x2 = t;
        }
        if (y1 > y2) {
            t = y1;
            y1 = y2;
            y2 = t;
        }
        if (!(passed & 2)) {
            t = y1;
            y1 = y2;
            y2 = t;
        }
        wp->clipping_or_scaling = 2;
        if (passed & 2) {
            wp->scaling_x = ((float)(wp->view_x2 - wp->view_x1)) / (x2 - x1);
            wp->scaling_y = ((float)(wp->view_y2 - wp->view_y1)) / (y2 - y1);
            wp->scaling_offset_x = wp->view_x1 - wp->view_offset_x - x1 * wp->scaling_x;
            wp->scaling_offset_y = wp->view_y1 - wp->view_offset_y - y1 * wp->scaling_y;
        } else if (wp->view_offset_x == wp->view_x1 && wp->view_offset_y == wp->view_y1) {
            wp->scaling_x = ((float)(wp->view_x2 - wp->view_x1)) / (x2 - x1);
            wp->scaling_y = ((float)(wp->view_y2 - wp->view_y1)) / (y2 - y1);
            wp->scaling_offset_x = wp->view_x1 - wp->view_offset_x - x1 * wp->scaling_x;
            wp->scaling_offset_y = wp->view_y1 - wp->view_offset_y - y1 * wp->scaling_y;
        } else {
            /* VIEW SCREEN: window coordinates stay screen-based */
            wp->scaling_x = ((float)(wp->width - 1)) / (x2 - x1);
            wp->scaling_y = ((float)(wp->height - 1)) / (y2 - y1);
            wp->scaling_offset_x = -x1 * wp->scaling_x;
            wp->scaling_offset_y = -y1 * wp->scaling_y;
        }
        wp->window_x1 = x1;
        wp->window_x2 = x2;
        wp->window_y1 = y1;
        wp->window_y2 = y2;

        if (x1 == 0 && y1 == 0 && x2 == (float)(wp->width - 1) && y2 == (float)(wp->height - 1) && wp->scaling_x == 1 &&
            wp->scaling_y == 1 && wp->scaling_offset_x == 0 && wp->scaling_offset_y == 0)
            goto restore_default;

        wp->x = (old_x - wp->scaling_offset_x) / wp->scaling_x;
        wp->y = (old_y - wp->scaling_offset_y) / wp->scaling_y;
        return;
    }

restore_default:
    wp->clipping_or_scaling = 1;
    wp->scaling_x = 1;
    wp->scaling_y = 1;
    wp->scaling_offset_x = 0;
    wp->scaling_offset_y = 0;
    wp->window_x1 = 0;
    wp->window_x2 = (float)(wp->width - 1);
    wp->window_y1 = 0;
    wp->window_y2 = (float)(wp->height - 1);
    if (wp->view_x1 == 0 && wp->view_y1 == 0 && wp->view_x2 == wp->width - 1 && wp->view_y2 == wp->height - 1 &&
        wp->view_offset_x == 0 && wp->view_offset_y == 0)
        wp->clipping_or_scaling = 0;
    wp->x = old_x;
    wp->y = old_y;
}

/* func_pmap: 0 and 1 map a window coordinate to a viewport pixel (rounded),
 * 2 and 3 a pixel back to the window; the scaling is read whether or not a
 * WINDOW is set. */
float qbrt_pmap(float val, int32_t option) {
    qbrt_img *wp;
    if (qbrt_new_error)
        return 0;
    qbrt_gfx_init();
    wp = qbrt_gfx_wp();
    if (!wp->text) {
        if (option == 0)
            return (float)qbrt_qbr_float_to_long(val * wp->scaling_x + wp->scaling_offset_x);
        if (option == 1)
            return (float)qbrt_qbr_float_to_long(val * wp->scaling_y + wp->scaling_offset_y);
        if (option == 2)
            return (float)((((double)qbrt_qbr_float_to_long(val)) - wp->scaling_offset_x) / wp->scaling_x);
        if (option == 3)
            return (float)((((double)qbrt_qbr_float_to_long(val)) - wp->scaling_offset_y) / wp->scaling_y);
    }
    qbrt_error(5);
    return 0;
}
