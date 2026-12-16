/*
 * PSET, POINT, LINE and CIRCLE on 32-bit images.
 *
 * Port of sub_pset, func_point, sub_line, qb32_line, qb32_boxfill, lineclip
 * and sub_circle from QB64-PE 4.5.0 internal/c/libqb.cpp, without the VIEW
 * and WINDOW branches (not implemented). Pinned by conformance/gfx_pset.bas,
 * gfx_line.bas, gfx_circle.bas and gfx_circle_forms.bas.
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

#include <math.h>
#include <stdlib.h>

void qbrt_pset(float x, float y, uint32_t col, int32_t passed) {
    qbrt_img *wp;
    int32_t x2, y2;
    qbrt_gfx_init();
    wp = qbrt_gfx_wp();
    if (!wp->compatible_mode) {
        qbrt_error(5);
        return;
    }
    if (passed & 1) {
        wp->x += x;
        wp->y += y;
    } else {
        wp->x = x;
        wp->y = y;
    }
    if (!(passed & 2))
        col = wp->color;
    wp->draw_color = col;
    x2 = (int32_t)qbrt_qbr(wp->x);
    if (x2 >= 0 && x2 < wp->width) {
        y2 = (int32_t)qbrt_qbr(wp->y);
        if (y2 >= 0 && y2 < wp->height)
            qbrt_gfx_pset(wp, x2, y2, col);
    }
}

double qbrt_point(float x, float y) {
    qbrt_img *rp;
    int32_t x2, y2;
    qbrt_gfx_init();
    rp = qbrt_gfx_rp();
    if (rp->text) {
        qbrt_error(5);
        return 0;
    }
    x2 = qbrt_qbr_float_to_long(x);
    y2 = qbrt_qbr_float_to_long(y);
    if (x2 >= 0 && x2 < rp->width && y2 >= 0 && y2 < rp->height)
        return (double)rp->px[(intptr_t)y2 * rp->width + x2];
    return -1;
}

/* lineclip: the part of (x1,y1)-(x2,y2) inside the rectangle, with the
 * number of pixels skipped at the start (used to keep the style phase). */
typedef struct {
    int draw;
    int32_t x1, y1, x2, y2;
    int32_t skippixels;
} clipped_line;

static int32_t f2l(double v) { return qbrt_qbr_float_to_long((float)v); }

static void set_skip(clipped_line *c, int32_t ox, int32_t oy, int32_t nx, int32_t ny) {
    int32_t xdis = abs(ox - nx), ydis = abs(oy - ny);
    c->skippixels = xdis >= ydis ? xdis : ydis;
}

static clipped_line lineclip(int32_t x1, int32_t y1, int32_t x2, int32_t y2, int32_t xmin, int32_t ymin, int32_t xmax,
                             int32_t ymax) {
    clipped_line c = {0, 0, 0, 0, 0, 0};
    double mx, my, y, x;

    if (x1 >= xmin && x1 <= xmax && y1 >= ymin && y1 <= ymax) {
        if (x1 == x2 && y1 == y2)
            goto singlepoint;
        goto gotx1y1;
    }
    if (x1 == x2 && y1 == y2)
        return c;
    if ((x1 < xmin && x2 < xmin) || (x1 > xmax && x2 > xmax) || (y1 < ymin && y2 < ymin) || (y1 > ymax && y2 > ymax))
        return c;

    mx = (x2 - x1) / fabs((double)(y2 - y1));
    my = (y2 - y1) / fabs((double)(x2 - x1));
    if (x1 > xmax && mx < 0) { /* right wall from right */
        y = (double)y1 + ((double)x1 - (double)xmax) * my;
        if (y >= ymin && y <= ymax) {
            int32_t ox = x1, oy = y1;
            x1 = xmax;
            y1 = f2l(y);
            set_skip(&c, ox, oy, x1, y1);
            goto gotx1y1;
        }
    }
    if (x1 < xmin && mx > 0) { /* left wall from left */
        y = (double)y1 + ((double)xmin - (double)x1) * my;
        if (y >= ymin && y <= ymax) {
            int32_t ox = x1, oy = y1;
            x1 = xmin;
            y1 = f2l(y);
            set_skip(&c, ox, oy, x1, y1);
            goto gotx1y1;
        }
    }
    if (y1 < ymin && my > 0) { /* top wall from top */
        x = (double)x1 + ((double)ymin - (double)y1) * mx;
        if (x >= xmin && x <= xmax) {
            int32_t ox = x1, oy = y1;
            x1 = f2l(x);
            y1 = ymin;
            set_skip(&c, ox, oy, x1, y1);
            goto gotx1y1;
        }
    }
    if (y1 > ymax && my < 0) { /* bottom wall from bottom */
        x = (double)x1 + ((double)y1 - (double)ymax) * mx;
        if (x >= xmin && x <= xmax) {
            int32_t ox = x1, oy = y1;
            x1 = f2l(x);
            y1 = ymax;
            set_skip(&c, ox, oy, x1, y1);
            goto gotx1y1;
        }
    }
    return c;

gotx1y1:
    if (x2 >= xmin && x2 <= xmax && y2 >= ymin && y2 <= ymax)
        goto singlepoint;
    mx = (x1 - x2) / fabs((double)(y1 - y2));
    my = (y1 - y2) / fabs((double)(x1 - x2));
    if (x2 > xmax && mx < 0) {
        y = (double)y2 + ((double)x2 - (double)xmax) * my;
        if (y >= ymin && y <= ymax) {
            x2 = xmax;
            y2 = f2l(y);
            goto singlepoint;
        }
    }
    if (x2 < xmin && mx > 0) {
        y = (double)y2 + ((double)xmin - (double)x2) * my;
        if (y >= ymin && y <= ymax) {
            x2 = xmin;
            y2 = f2l(y);
            goto singlepoint;
        }
    }
    if (y2 < ymin && my > 0) {
        x = (double)x2 + ((double)ymin - (double)y2) * mx;
        if (x >= xmin && x <= xmax) {
            x2 = f2l(x);
            y2 = ymin;
            goto singlepoint;
        }
    }
    if (y2 > ymax && my < 0) {
        x = (double)x2 + ((double)y2 - (double)ymax) * mx;
        if (x >= xmin && x <= xmax) {
            x2 = f2l(x);
            y2 = ymax;
            goto singlepoint;
        }
    }
    return c;

singlepoint:
    c.draw = 1;
    c.x1 = x1;
    c.y1 = y1;
    c.x2 = x2;
    c.y2 = y2;
    return c;
}

static uint32_t rotl32(uint32_t v, int32_t n) {
    n &= 31;
    return n ? (v << n) | (v >> (32 - n)) : v;
}

/* qb32_line */
static void line32(qbrt_img *wp, float x1f, float y1f, float x2f, float y2f, uint32_t col, uint32_t style) {
    int32_t l, l2, mi = 1;
    float m = 0;
    clipped_line c = lineclip(qbrt_qbr_float_to_long(x1f), qbrt_qbr_float_to_long(y1f), qbrt_qbr_float_to_long(x2f),
                              qbrt_qbr_float_to_long(y2f), 0, 0, wp->width - 1, wp->height - 1);

    style = (style & 65535) + (style << 16);
    style = rotl32(style, c.skippixels & 15);
    if (!c.draw)
        return;
    l = abs(c.x1 - c.x2);
    l2 = abs(c.y1 - c.y2);
    if (l > l2) {
        y1f = (float)c.y1;
        if (l) {
            m = ((float)c.y2 - (float)c.y1) / (float)l;
            mi = c.x2 >= c.x1 ? 1 : -1;
        }
        l++;
        while (l--) {
            c.y1 = qbrt_gfx_trunc(y1f < 0 ? y1f - 0.5f : y1f + 0.5f);
            if ((style = rotl32(style, 1)) & 1)
                qbrt_gfx_pset(wp, c.x1, c.y1, col);
            c.x1 += mi;
            y1f += m;
        }
    } else {
        x1f = (float)c.x1;
        if (l2) {
            m = ((float)c.x2 - (float)c.x1) / (float)l2;
            mi = c.y2 >= c.y1 ? 1 : -1;
        }
        l2++;
        while (l2--) {
            c.x1 = qbrt_gfx_trunc(x1f < 0 ? x1f - 0.5f : x1f + 0.5f);
            if ((style = rotl32(style, 1)) & 1)
                qbrt_gfx_pset(wp, c.x1, c.y1, col);
            c.y1 += mi;
            x1f += m;
        }
    }
}

/* qb32_boxfill */
static void boxfill32(qbrt_img *wp, float x1f, float y1f, float x2f, float y2f, uint32_t col) {
    int32_t x1 = qbrt_qbr_float_to_long(x1f), y1 = qbrt_qbr_float_to_long(y1f);
    int32_t x2 = qbrt_qbr_float_to_long(x2f), y2 = qbrt_qbr_float_to_long(y2f);
    int32_t t, x, y, xmax = wp->width - 1, ymax = wp->height - 1;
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
    if (x2 < 0 || x1 > xmax || y2 < 0 || y1 > ymax)
        return;
    if (x1 < 0)
        x1 = 0;
    if (y1 < 0)
        y1 = 0;
    if (x2 > xmax)
        x2 = xmax;
    if (y2 > ymax)
        y2 = ymax;
    for (y = y1; y <= y2; y++) {
        uint32_t *o = wp->px + (intptr_t)y * wp->width + x1;
        for (x = x1; x <= x2; x++, o++) {
            if (wp->alpha_disabled)
                *o = col;
            else
                qbrt_gfx_blendpx(o, col);
        }
    }
}

/* sub_circle for a full circle: no STEP, arc or aspect (qbooster rejects
 * them), so start = 0, end = 2*pi and every arc test of the port passes;
 * the aspect of a 32-bit image is 1. Points are plotted per quadrant with
 * pset_and_clip, so a point can be plotted more than once (visible with
 * translucent colours: gfx_circle_forms). */
void qbrt_circle(double x, double y, double r, uint32_t col, int32_t passed) {
    static const double pi = 3.1415926535897932, pi2 = 6.2831853071795865;
    qbrt_img *wp;
    int32_t ix, iy, pixels, i, x2, y2;
    int32_t lastplotted_x2, lastplotted_y2, lastchecked_x2 = 0, lastchecked_y2 = 0;
    double c, px, py, px2, sinb, cosb, arcinc;
    qbrt_gfx_init();
    wp = qbrt_gfx_wp();
    if (wp->text) {
        qbrt_error(5);
        return;
    }
    wp->x = (float)x;
    wp->y = (float)y;
    r = x + r;
    ix = qbrt_gfx_trunc(x < 0 ? x - 0.5 : x + 0.5);
    iy = qbrt_gfx_trunc(y < 0 ? y - 0.5 : y + 0.5);
    r = fabs(r - x);

    if (x + r + 0.5 < 0 || y + r + 0.5 < 0 || x - r - 0.5 > wp->width - 1 || y - r - 0.5 > wp->height - 1)
        return;

    if (!(passed & 2))
        col = wp->color;
    wp->draw_color = col;

    c = pi2 * r;
    pixels = qbrt_gfx_trunc(c / 4.0 + 0.5);
    arcinc = (pi / 2) / (double)pixels;
    sinb = sin(arcinc);
    cosb = cos(arcinc);
    lastplotted_x2 = -1;
    lastplotted_y2 = 0;
    i = 0;
    px = 1;
    py = 0;

    for (;;) {
        x2 = qbrt_gfx_trunc(px * r + 0.5);
        y2 = qbrt_gfx_trunc(py * r - 0.5);
        if (i == 0) {
            lastchecked_x2 = x2;
            lastchecked_y2 = y2;
        }
        if (i == 0 || abs(x2 - lastplotted_x2) >= 2 || abs(y2 - lastplotted_y2) >= 2) {
        plot:
            qbrt_gfx_pset_clip(wp, ix + lastchecked_x2, iy + lastchecked_y2, col);
            qbrt_gfx_pset_clip(wp, ix - lastchecked_x2, iy + lastchecked_y2, col);
            qbrt_gfx_pset_clip(wp, ix - lastchecked_x2, iy - lastchecked_y2, col);
            qbrt_gfx_pset_clip(wp, ix + lastchecked_x2, iy - lastchecked_y2, col);
            if (i > pixels)
                return;
            lastplotted_x2 = lastchecked_x2;
            lastplotted_y2 = lastchecked_y2;
        }
        lastchecked_x2 = x2;
        lastchecked_y2 = y2;
        if (i > pixels)
            return;
        i++;
        if (i > pixels)
            goto plot;
        px2 = px * cosb + py * sinb;
        py = py * cosb - px * sinb;
        px = px2;
    }
}

void qbrt_line(float x1, float y1, float x2, float y2, uint32_t col, int32_t bf, uint32_t style, int32_t passed) {
    qbrt_img *wp;
    qbrt_gfx_init();
    wp = qbrt_gfx_wp();
    if (wp->text) {
        qbrt_error(5);
        return;
    }
    if (passed & 1) {
        if (passed & 4) {
            x1 = wp->x + x1;
            y1 = wp->y + y1;
        }
        wp->x = x1;
        wp->y = y1;
    } else {
        x1 = wp->x;
        y1 = wp->y;
    }
    if (passed & 2) {
        x2 = wp->x + x2;
        y2 = wp->y + y2;
    }
    wp->x = x2;
    wp->y = y2;

    if ((passed & 16) == 0)
        style = 0xFFFF;
    if ((passed & 8) == 0)
        col = wp->color;
    wp->draw_color = col;
    if (bf == 0) {
        line32(wp, x1, y1, x2, y2, col, style);
    } else if (bf == 1) {
        line32(wp, x1, y1, x2, y1, col, style);
        line32(wp, x2, y1, x2, y2, col, style);
        line32(wp, x2, y2, x1, y2, col, style);
        line32(wp, x1, y2, x1, y1, col, style);
    } else if (bf == 2) {
        boxfill32(wp, x1, y1, x2, y2, col);
    }
}
