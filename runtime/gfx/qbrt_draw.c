/*
 * PSET, POINT, LINE, CIRCLE and PAINT on 32-bit images.
 *
 * Port of sub_pset, func_point, sub_line, qb32_line, qb32_boxfill, lineclip,
 * fast_line, sub_circle, sub_paint (both overloads), sub_paint32 and
 * sub_paint32x from QB64-PE 4.5.0 internal/c/libqb.cpp, with their VIEW and
 * WINDOW branches (ADR-1334). Pinned by conformance/gfx_pset.bas,
 * gfx_line.bas, gfx_circle*.bas and gfx_paint*.bas.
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
#include <string.h>

void qbrt_pset(float x, float y, uint32_t col, int32_t passed) {
    qbrt_img *wp;
    int32_t x2, y2;
    if (qbrt_new_error)
        return;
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
    if (wp->clipping_or_scaling) {
        if (wp->clipping_or_scaling == 2) {
            x2 = (int32_t)(qbrt_qbr(wp->x * wp->scaling_x + wp->scaling_offset_x) + wp->view_offset_x);
            y2 = (int32_t)(qbrt_qbr(wp->y * wp->scaling_y + wp->scaling_offset_y) + wp->view_offset_y);
        } else {
            x2 = (int32_t)(qbrt_qbr(wp->x) + wp->view_offset_x);
            y2 = (int32_t)(qbrt_qbr(wp->y) + wp->view_offset_y);
        }
        qbrt_gfx_pset_view(wp, x2, y2, col);
        return;
    }
    x2 = (int32_t)qbrt_qbr(wp->x);
    if (x2 >= 0 && x2 < wp->width) {
        y2 = (int32_t)qbrt_qbr(wp->y);
        if (y2 >= 0 && y2 < wp->height)
            qbrt_gfx_pset(wp, x2, y2, col);
    }
}

/* sub_preset: PSET in the background colour unless one is given. */
void qbrt_preset(float x, float y, uint32_t col, int32_t passed) {
    if (qbrt_new_error)
        return;
    qbrt_gfx_init();
    if (!(passed & 2)) {
        col = qbrt_gfx_wp()->background_color;
        passed |= 2;
    }
    qbrt_pset(x, y, col, passed);
}

double qbrt_point(float x, float y, int32_t passed) {
    qbrt_img *rp;
    int32_t x2, y2;
    qbrt_gfx_init();
    if (!passed) {
        /* POINT(n): the graphics cursor of the write page, 0 and 1 rounded
         * (in the pixels of the window), 2 and 3 as they are */
        qbrt_img *wp = qbrt_gfx_wp();
        if (wp->text) {
            qbrt_error(5);
            return 0;
        }
        switch (qbrt_qbr_float_to_long(x)) {
        case 0:
            if (wp->clipping_or_scaling == 2)
                return qbrt_qbr_float_to_long(wp->x * wp->scaling_x + wp->scaling_offset_x);
            return qbrt_qbr_float_to_long(wp->x);
        case 1:
            if (wp->clipping_or_scaling == 2)
                return qbrt_qbr_float_to_long(wp->y * wp->scaling_y + wp->scaling_offset_y);
            return qbrt_qbr_float_to_long(wp->y);
        case 2: return wp->x;
        case 3: return wp->y;
        default: qbrt_error(5); return 0;
        }
    }
    rp = qbrt_gfx_rp();
    if (rp->text) {
        qbrt_error(5);
        return 0;
    }
    qbrt_gfx_map(rp, x, y, &x2, &y2);
    if (x2 >= rp->view_x1 && x2 <= rp->view_x2 && y2 >= rp->view_y1 && y2 <= rp->view_y2) {
        if (rp->px8)
            return (double)(rp->px8[(intptr_t)y2 * rp->width + x2] & rp->mask);
        return (double)rp->px[(intptr_t)y2 * rp->width + x2];
    }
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
    int32_t l, l2, mi = 1, x1, y1, x2, y2;
    float m = 0;
    clipped_line c;
    qbrt_gfx_map(wp, x1f, y1f, &x1, &y1);
    qbrt_gfx_map(wp, x2f, y2f, &x2, &y2);
    c = lineclip(x1, y1, x2, y2, wp->view_x1, wp->view_y1, wp->view_x2, wp->view_y2);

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
void qbrt_gfx_boxfill(qbrt_img *wp, float x1f, float y1f, float x2f, float y2f, uint32_t col) {
    int32_t x1, y1, x2, y2;
    int32_t t, x, y, xmin = wp->view_x1, ymin = wp->view_y1, xmax = wp->view_x2, ymax = wp->view_y2;
    qbrt_gfx_map(wp, x1f, y1f, &x1, &y1);
    qbrt_gfx_map(wp, x2f, y2f, &x2, &y2);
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
    if (x2 < xmin || x1 > xmax || y2 < ymin || y1 > ymax)
        return;
    if (x1 < xmin)
        x1 = xmin;
    if (y1 < ymin)
        y1 = ymin;
    if (x1 > xmax)
        x1 = xmax;
    if (y1 > ymax)
        y1 = ymax;
    if (x2 < xmin)
        x2 = xmin;
    if (y2 < ymin)
        y2 = ymin;
    if (x2 > xmax)
        x2 = xmax;
    if (y2 > ymax)
        y2 = ymax;
    if (wp->px8) {
        for (y = y1; y <= y2; y++)
            memset(wp->px8 + (intptr_t)y * wp->width + x1, (int)(col & wp->mask), (size_t)(x2 - x1 + 1));
        return;
    }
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

/* fast_line: a solid line between integer points, clipped to the image,
 * plotted with pset() (blending, no style). CIRCLE draws its radius lines
 * with it. */
static void fast_line(qbrt_img *wp, int32_t x1, int32_t y1, int32_t x2, int32_t y2, uint32_t col) {
    int32_t l, l2, mi = 1;
    float m = 0, x1f, y1f;
    clipped_line c = lineclip(x1, y1, x2, y2, wp->view_x1, wp->view_y1, wp->view_x2, wp->view_y2);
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
            qbrt_gfx_pset(wp, c.x1, c.y1, col);
            c.y1 += mi;
            x1f += m;
        }
    }
}

/* sub_circle. One quarter is computed by rotating a unit vector and each
 * point is mirrored into the four quadrants with pset_and_clip, so a point
 * can be plotted more than once (visible with translucent colours:
 * gfx_circle_forms); each quadrant's copy is kept only when its running
 * angle lies inside the arc (or outside it when end < start). */
void qbrt_circle(double x, double y, double r, uint32_t col, double start, double end, double aspect, int32_t passed) {
    static const double pi = 3.1415926535897932, pi2 = 6.2831853071795865;
    qbrt_img *wp;
    int32_t line_to_start, line_from_end, ix, iy, pixels, i, tmpi, exclusive, x2, y2;
    int32_t lastplotted_x2, lastplotted_y2 = 0, lastchecked_x2, lastchecked_y2 = 0;
    int32_t vx1, vy1, vx2, vy2;
    double xspan, yspan, c, px, py, px2, sinb, cosb, tmp, arc1, arc2, arc3, arc4, arcinc;
    if (qbrt_new_error)
        return;
    qbrt_gfx_init();
    wp = qbrt_gfx_wp();
    vx1 = wp->view_x1;
    vy1 = wp->view_y1;
    vx2 = wp->view_x2;
    vy2 = wp->view_y2;
    if (wp->text) {
        qbrt_error(5);
        return;
    }

    if (!(passed & 4))
        start = 0;
    if (!(passed & 8))
        end = pi2;
    line_to_start = 0;
    if (start < 0) {
        line_to_start = 1;
        start = -start;
    }
    line_from_end = 0;
    if (end < 0) {
        line_from_end = 1;
        end = -end;
    }
    if (start > pi2 || end > pi2) {
        qbrt_error(5);
        return;
    }
    exclusive = 0;
    if (end < start) {
        tmp = start;
        start = end;
        end = tmp;
        tmpi = line_to_start;
        line_to_start = line_from_end;
        line_from_end = tmpi;
        exclusive = 1;
    }

    if (passed & 1) {
        x = wp->x + x;
        y = wp->y + y;
    }
    wp->x = (float)x;
    wp->y = (float)y;

    r = x + r;
    if (wp->clipping_or_scaling == 2) {
        x = x * wp->scaling_x + wp->scaling_offset_x + wp->view_offset_x;
        y = y * wp->scaling_y + wp->scaling_offset_y + wp->view_offset_y;
        r = r * wp->scaling_x + wp->scaling_offset_x + wp->view_offset_x;
    } else if (wp->clipping_or_scaling) {
        x = x + wp->view_offset_x;
        y = y + wp->view_offset_y;
        r = r + wp->view_offset_x;
    }
    ix = qbrt_gfx_trunc(x < 0 ? x - 0.5 : x + 0.5);
    iy = qbrt_gfx_trunc(y < 0 ? y - 0.5 : y + 0.5);
    r = fabs(r - x);

    xspan = r;
    yspan = r;
    if (!(passed & 16)) {
        aspect = 1;
        switch (wp->compatible_mode) {
        case 1:
        case 7:
        case 13: aspect = 4.0 * (200.0 / 320.0) / 3.0; break;
        case 2:
        case 8: aspect = 4.0 * (200.0 / 640.0) / 3.0; break;
        case 9:
        case 10: aspect = 4.0 * (350.0 / 640.0) / 3.0; break;
        case 11:
        case 12: aspect = 4.0 * (480.0 / 640.0) / 3.0; break;
        default: break;
        }
    }
    if (aspect >= 0) {
        if (aspect < 1)
            yspan *= aspect;
        if (aspect > 1)
            xspan /= aspect;
    } else if (aspect > -1) {
        yspan *= (1 + aspect);
    }

    if (x + xspan + 0.5 < wp->view_x1 || y + yspan + 0.5 < wp->view_y1 || x - xspan - 0.5 > wp->view_x2 ||
        y - yspan - 0.5 > wp->view_y2)
        return;

    if (!(passed & 2))
        col = wp->color;
    wp->draw_color = col;

    c = pi2 * r;
    pixels = qbrt_gfx_trunc(c / 4.0 + 0.5);
    arc1 = 0;
    arc2 = pi;
    arc3 = pi;
    arc4 = pi2;
    arcinc = (pi / 2) / (double)pixels;
    sinb = sin(arcinc);
    cosb = cos(arcinc);
    lastplotted_x2 = -1;
    lastchecked_x2 = -1;
    i = 0;

    if (line_to_start) {
        px = cos(start);
        py = sin(start);
        x2 = qbrt_gfx_trunc(px * xspan + 0.5);
        y2 = qbrt_gfx_trunc(py * yspan - 0.5);
        fast_line(wp, ix, iy, ix + x2, iy - y2, col);
    }

    px = 1;
    py = 0;

drawcircle:
    x2 = qbrt_gfx_trunc(px * xspan + 0.5);
    y2 = qbrt_gfx_trunc(py * yspan - 0.5);
    if (i == 0) {
        lastchecked_x2 = x2;
        lastchecked_y2 = y2;
        goto plot;
    }
    if (abs(x2 - lastplotted_x2) >= 2 || abs(y2 - lastplotted_y2) >= 2) {
    plot:
        if (exclusive) {
            if (arc1 <= start || arc1 >= end)
                qbrt_gfx_pset_box(wp, ix + lastchecked_x2, iy + lastchecked_y2, col, vx1, vy1, vx2, vy2);
            if (arc2 <= start || arc2 >= end)
                qbrt_gfx_pset_box(wp, ix - lastchecked_x2, iy + lastchecked_y2, col, vx1, vy1, vx2, vy2);
            if (arc3 <= start || arc3 >= end)
                qbrt_gfx_pset_box(wp, ix - lastchecked_x2, iy - lastchecked_y2, col, vx1, vy1, vx2, vy2);
            if (arc4 <= start || arc4 >= end)
                qbrt_gfx_pset_box(wp, ix + lastchecked_x2, iy - lastchecked_y2, col, vx1, vy1, vx2, vy2);
        } else {
            if (arc1 >= start && arc1 <= end)
                qbrt_gfx_pset_box(wp, ix + lastchecked_x2, iy + lastchecked_y2, col, vx1, vy1, vx2, vy2);
            if (arc2 >= start && arc2 <= end)
                qbrt_gfx_pset_box(wp, ix - lastchecked_x2, iy + lastchecked_y2, col, vx1, vy1, vx2, vy2);
            if (arc3 >= start && arc3 <= end)
                qbrt_gfx_pset_box(wp, ix - lastchecked_x2, iy - lastchecked_y2, col, vx1, vy1, vx2, vy2);
            if (arc4 >= start && arc4 <= end)
                qbrt_gfx_pset_box(wp, ix + lastchecked_x2, iy - lastchecked_y2, col, vx1, vy1, vx2, vy2);
        }
        if (i > pixels)
            goto allplotted;
        lastplotted_x2 = lastchecked_x2;
        lastplotted_y2 = lastchecked_y2;
    }
    lastchecked_x2 = x2;
    lastchecked_y2 = y2;
    if (i <= pixels) {
        i++;
        if (i > pixels)
            goto plot;
        px2 = px * cosb + py * sinb;
        py = py * cosb - px * sinb;
        px = px2;
        arc1 += arcinc;
        arc2 -= arcinc;
        arc3 += arcinc;
        arc4 -= arcinc;
        goto drawcircle;
    }
allplotted:
    if (line_from_end) {
        px = cos(end);
        py = sin(end);
        x2 = qbrt_gfx_trunc(px * xspan + 0.5);
        y2 = qbrt_gfx_trunc(py * yspan - 0.5);
        fast_line(wp, ix, iy, ix + x2, iy - y2, col);
    }
}

/* ---- PAINT ----------------------------------------------------------------
 * libqb fills breadth first from the start pixel, one pass per ring, each
 * node remembering which neighbours to look at; a pixel is looked at once.
 * The colour fills (sub_paint32, sub_paint32x) stop at the border colour
 * (the fill colour when none is given), comparing whole 32-bit values, alpha
 * included. */

typedef struct {
    int32_t *x, *y;
    uint8_t *t;
    size_t n, cap;
} paint_nodes;

static void paint_push(paint_nodes *b, int32_t x, int32_t y, uint8_t t) {
    if (b->n == b->cap) {
        b->cap = b->cap ? b->cap * 2 : 1024;
        b->x = realloc(b->x, b->cap * sizeof *b->x);
        b->y = realloc(b->y, b->cap * sizeof *b->y);
        b->t = realloc(b->t, b->cap);
        if (!b->x || !b->y || !b->t)
            abort();
    }
    b->x[b->n] = x;
    b->y[b->n] = y;
    b->t[b->n] = t;
    b->n++;
}

static void paint_free(paint_nodes *b) {
    free(b->x);
    free(b->y);
    free(b->t);
}

/* The pixel store a fill works on: 32-bit pixels, or (the tile fill on a
 * 32-bit image, whose libqb code indexes the pixel buffer as bytes) the
 * bytes of the first width*height of them in memory order, little-endian as
 * on the x86 qb64pe runs on. */
typedef struct {
    qbrt_img *im;
    int bytes;
} paint_surface;

static uint32_t surf_get(const paint_surface *s, uint32_t k) {
    if (s->im->px8)
        return s->im->px8[k];
    if (s->bytes)
        return (s->im->px[k >> 2] >> ((k & 3) * 8)) & 0xFF;
    return s->im->px[k];
}

static void surf_put(const paint_surface *s, uint32_t k, uint32_t v) {
    if (s->im->px8) {
        s->im->px8[k] = (uint8_t)v;
    } else if (s->bytes) {
        int sh = (int)(k & 3) * 8;
        s->im->px[k >> 2] = (s->im->px[k >> 2] & ~(0xFFu << sh)) | ((v & 0xFF) << sh);
    } else if (s->im->alpha_disabled) {
        s->im->px[k] = v;
    } else {
        qbrt_gfx_blendpx(s->im->px + k, v);
    }
}

/* How a fill decides and what it writes: the colour fills write col and
 * stop at border; the tile fill writes the tile's value for the pixel and
 * stops at border when one is given, else where the value differs from the
 * start pixel's. */
typedef struct {
    uint32_t col, border;
    int tile, border_given;
    uint32_t start_value;
    const uint8_t *tiles; /* tile[x][y] at tiles[x * 64 + y] */
    int32_t sx, sy;
} paint_rule;

static uint32_t rule_value(const paint_rule *r, int32_t x, int32_t y) {
    return r->tile ? r->tiles[(x % r->sx) * 64 + y % r->sy] : r->col;
}

static int rule_fills(const paint_rule *r, uint32_t v) {
    if (r->tile && !r->border_given)
        return v == r->start_value;
    return v != r->border;
}

static void flood(const paint_surface *s, const paint_rule *r, int32_t ix, int32_t iy) {
    static const int32_t dx[4] = {-1, 1, 0, 0}, dy[4] = {0, 0, -1, 1};
    static const uint8_t next[4] = {13, 14, 7, 11}; /* every direction but the one back */
    int32_t w = s->im->width, h = s->im->height;
    int32_t vx1 = s->im->view_x1, vy1 = s->im->view_y1, vx2 = s->im->view_x2, vy2 = s->im->view_y2;
    paint_nodes a = {0}, b = {0}, t;
    uint8_t *done = calloc((size_t)w * (size_t)h, 1);
    size_t i;
    int k;
    if (!done)
        abort();
    paint_push(&a, ix, iy, 15);
    surf_put(s, (uint32_t)(iy * w + ix), rule_value(r, ix, iy));
    done[iy * w + ix] = 1;
    while (a.n) {
        b.n = 0;
        for (i = 0; i < a.n; i++) {
            for (k = 0; k < 4; k++) {
                int32_t x2, y2;
                uint32_t off;
                if (!(a.t[i] & (1 << k)))
                    continue;
                x2 = a.x[i] + dx[k];
                y2 = a.y[i] + dy[k];
                if (x2 < vx1 || x2 > vx2 || y2 < vy1 || y2 > vy2)
                    continue;
                off = (uint32_t)(y2 * w + x2);
                if (done[off])
                    continue;
                done[off] = 1;
                if (rule_fills(r, surf_get(s, off))) {
                    surf_put(s, off, rule_value(r, x2, y2));
                    paint_push(&b, x2, y2, next[k]);
                }
            }
        }
        t = a;
        a = b;
        b = t;
    }
    paint_free(&a);
    paint_free(&b);
    free(done);
}

/* The STEP and cursor update shared by both overloads; returns 0 when the
 * start pixel is off the image. */
static int paint_start(qbrt_img *wp, float x, float y, int32_t passed, int32_t *ix, int32_t *iy) {
    if (passed & 1) {
        wp->x += x;
        wp->y += y;
    } else {
        wp->x = x;
        wp->y = y;
    }
    qbrt_gfx_map(wp, wp->x, wp->y, ix, iy);
    return *ix >= wp->view_x1 && *iy >= wp->view_y1 && *ix <= wp->view_x2 && *iy <= wp->view_y2;
}

/* sub_paint (numeric overload), sub_paint32 and sub_paint32x */
void qbrt_paint(float x, float y, uint32_t fillcol, uint32_t bordercol, qbrt_str *background, int32_t passed) {
    qbrt_img *wp;
    paint_surface s;
    paint_rule r = {0};
    int32_t ix, iy;
    (void)background;
    if (qbrt_new_error)
        return;
    qbrt_gfx_init();
    wp = qbrt_gfx_wp();
    if (wp->text || (passed & 8)) {
        qbrt_error(5);
        return;
    }
    if (!(passed & 2))
        fillcol = wp->color;
    if (!(passed & 4))
        bordercol = fillcol;
    if (wp->px8) {
        fillcol &= wp->mask;
        bordercol &= wp->mask;
    }
    wp->draw_color = fillcol;
    if (!paint_start(wp, x, y, passed, &ix, &iy))
        return;
    s.im = wp;
    s.bytes = 0;
    if (surf_get(&s, (uint32_t)(iy * wp->width + ix)) == bordercol)
        return;
    r.col = fillcol;
    r.border = bordercol;
    flood(&s, &r, ix, iy);
}

/* The tile pattern's pixel values (getptsize_* and getptcol_*): per mode,
 * bits per pixel 1 (mode 2), 2 (mode 1), 8 (mode 13), else 4 planes of
 * one byte each per row. */
static void tile_size(int32_t mode, const qbrt_str *pt, int32_t *sx, int32_t *sy) {
    switch (mode) {
    case 1: *sx = 4, *sy = pt->len; break;
    case 2: *sx = 8, *sy = pt->len; break;
    case 13: *sx = 1, *sy = pt->len; break;
    default:
        *sx = 8;
        *sy = pt->len >> 2;
        if ((*sy << 2) < pt->len)
            ++*sy;
        break;
    }
}

static uint32_t tile_col(int32_t mode, const qbrt_str *pt, int32_t x, int32_t y) {
    const uint8_t *c = (const uint8_t *)pt->chr;
    uint32_t clr = 0;
    int i;
    switch (mode) {
    case 1: return (c[y] >> ((3 - x) << 1)) & 0x03;
    case 2: return (c[y] >> (7 - x)) & 1;
    case 13: return c[y];
    default:
        for (i = 0; i < 4; ++i) {
            uint8_t byte = (i + (y << 2)) >= pt->len ? 0 : c[i + (y << 2)];
            if (byte & (1 << (7 - x)))
                clr |= 1u << i;
        }
        return clr;
    }
}

/* sub_paint (qbs* overload). On a 32-bit image libqb fills the bytes of the
 * pixel buffer (paint_surface), and on a text image the bytes of its cells. */
void qbrt_paint_tile(float x, float y, qbrt_str *fill, uint32_t bordercol, qbrt_str *background, int32_t passed) {
    qbrt_img *wp;
    paint_surface s;
    paint_rule r = {0};
    uint8_t tiles[8 * 64];
    int32_t ix, iy, tx, ty;
    (void)background;
    if (qbrt_new_error)
        return;
    qbrt_gfx_init();
    wp = qbrt_gfx_wp();
    if (!(passed & 2) || fill->len == 0) {
        qbrt_error(5);
        return;
    }
    tile_size(wp->compatible_mode, fill, &r.sx, &r.sy);
    if (r.sy > 64) {
        qbrt_unimplemented("PAINT with a tile pattern of more than 64 rows");
        return;
    }
    for (tx = 0; tx < r.sx; ++tx)
        for (ty = 0; ty < r.sy; ++ty)
            tiles[tx * 64 + ty] = (uint8_t)(tile_col(wp->compatible_mode, fill, tx, ty) & (wp->px8 ? wp->mask : 255u));
    if (!paint_start(wp, x, y, passed, &ix, &iy))
        return;
    if (wp->text) {
        /* libqb fills the cell bytes as pixels inside the image's view, which
         * imgframe leaves at (0, 0)-(0, 0) on a text image: only a start at
         * (0, 0) writes, one byte, the character of the first cell */
        if (wp->view_x2 || wp->view_y2 || wp->view_x1 || wp->view_y1) {
            qbrt_unimplemented("PAINT with a tile pattern on a text image after VIEW");
            return;
        }
        if (ix || iy || ((passed & 4) && wp->cells[0] == (bordercol & 0xFFFFu)))
            return;
        wp->cells[0] = tiles[0];
        return;
    }
    s.im = wp;
    s.bytes = 1;
    r.tile = 1;
    r.tiles = tiles;
    r.border = wp->px8 ? bordercol & wp->mask : bordercol;
    r.border_given = (passed & 4) != 0;
    r.start_value = surf_get(&s, (uint32_t)(iy * wp->width + ix));
    if (r.border_given && r.start_value == r.border)
        return;
    flood(&s, &r, ix, iy);
}

void qbrt_line(float x1, float y1, float x2, float y2, uint32_t col, int32_t bf, uint32_t style, int32_t passed) {
    qbrt_img *wp;
    if (qbrt_new_error)
        return;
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
        qbrt_gfx_boxfill(wp, x1, y1, x2, y2, col);
    }
}

/* ---- VARPTR$ and DRAW ---------------------------------------------------- */

/* VARPTR$ (func_varptr_helper): a 3 byte string, the type byte (1 BYTE,
 * 2 INTEGER, 3 STRING, 4 SINGLE, 5 _INTEGER64, 6 _FLOAT, 8 DOUBLE, 20 LONG,
 * plus 128 for _UNSIGNED) and a 16-bit offset. qb64pe's offset is the
 * variable's place in its DOS data segment, which qbooster has no equivalent
 * of; here it is a handle for the variable's address (ADR-1597). */
typedef struct {
    void *p;       /* a numeric variable, a qbrt_str * (fixlen 0) or a STRING * n's bytes; NULL: free */
    int32_t fixlen;
    int32_t next;  /* the next entry of the same hash, or the next free one; -1: none */
    uint8_t type;  /* the type byte */
} varptr_entry;

/* The entries are found by the variable's address through varptr_first, so a
 * look-up reads only the entries of one hash, however many there are. */
#define VARPTR_SLOTS 65536
static varptr_entry *varptr_tab;
static int32_t *varptr_first; /* by hash; -1: none */
static int32_t varptr_n;      /* entries used so far */
static int32_t varptr_free = -1; /* the free entries, the longest free first */
static int32_t varptr_free_last;
int qbrt_varptr_used;

static uint32_t varptr_hash(const void *p) {
    return (uint32_t)(((uintptr_t)p >> 3) * 2654435761u >> 8) & (VARPTR_SLOTS - 1);
}

static int varptr_init(void) {
    varptr_tab = malloc(VARPTR_SLOTS * sizeof *varptr_tab);
    varptr_first = malloc(VARPTR_SLOTS * sizeof *varptr_first);
    if (!varptr_tab || !varptr_first) {
        free(varptr_tab);
        free(varptr_first);
        varptr_tab = NULL;
        varptr_first = NULL;
        return 0;
    }
    memset(varptr_first, 0xff, VARPTR_SLOTS * sizeof *varptr_first);
    qbrt_varptr_used = 1;
    return 1;
}

qbrt_str *qbrt_varptr_str(int32_t type, void *p, int32_t fixlen) {
    char b[3];
    int32_t *first, i;
    if (!varptr_tab && !varptr_init()) {
        qbrt_error(7);
        return qbrt_str_lit("", 0);
    }
    first = &varptr_first[varptr_hash(p)];
    for (i = *first; i >= 0; i = varptr_tab[i].next)
        if (varptr_tab[i].p == p && varptr_tab[i].fixlen == fixlen && varptr_tab[i].type == type)
            break;
    if (i < 0) {
        /* never-used entries first, then the longest free one, so that the name of a variable
         * that is gone stays one of nothing for long */
        if (varptr_n < VARPTR_SLOTS) {
            i = varptr_n++;
        } else if (varptr_free >= 0) {
            i = varptr_free;
            varptr_free = varptr_tab[i].next;
        } else {
            qbrt_error(7);
            return qbrt_str_lit("", 0);
        }
        varptr_tab[i].p = p;
        varptr_tab[i].fixlen = fixlen;
        varptr_tab[i].type = (uint8_t)type;
        varptr_tab[i].next = *first;
        *first = i;
    }
    b[0] = (char)type;
    b[1] = (char)(i & 255);
    b[2] = (char)(i >> 8);
    return qbrt_str_lit(b, 3);
}

void qbrt_varptr_drop(const void *p) {
    int32_t *at, i;
    if (!varptr_tab)
        return;
    at = &varptr_first[varptr_hash(p)];
    while ((i = *at) >= 0) {
        if (varptr_tab[i].p != p) {
            at = &varptr_tab[i].next;
            continue;
        }
        *at = varptr_tab[i].next;
        varptr_tab[i].p = NULL;
        varptr_tab[i].next = -1;
        if (varptr_free < 0)
            varptr_free = i;
        else
            varptr_tab[varptr_free_last].next = i;
        varptr_free_last = i;
    }
}

/* The variable a VARPTR$ string names, or NULL when its offset is no handle of one of its type */
static const varptr_entry *varptr_find(const uint8_t *ref) {
    int32_t i = ref[2] * 256 + ref[1];
    if (i >= varptr_n || !varptr_tab[i].p || varptr_tab[i].type != ref[0])
        return NULL;
    return &varptr_tab[i];
}

int qbrt_varptr_num(const uint8_t *ref, int play, long double *v) {
    const varptr_entry *e = varptr_find(ref);
    if (!e || ref[0] == 3)
        return 0;
    switch (ref[0]) {
    case 1: *v = *(const int8_t *)e->p; return 1;
    case 1 + 128: *v = *(const uint8_t *)e->p; return 1;
    case 2: *v = *(const int16_t *)e->p; return 1;
    case 2 + 128: *v = *(const uint16_t *)e->p; return 1;
    case 4: *v = *(const float *)e->p; return 1;
    case 5: *v = (long double)*(const int64_t *)e->p; return 1;
    case 5 + 128: /* PSG::Play reads it as signed (play_varptr_errors), draw_num does not */
        *v = play ? (long double)*(const int64_t *)e->p : (long double)*(const uint64_t *)e->p;
        return 1;
    case 6: *v = *(const long double *)e->p; return 1;
    case 8: *v = *(const double *)e->p; return 1;
    case 20: *v = *(const int32_t *)e->p; return 1;
    case 20 + 128: *v = *(const uint32_t *)e->p; return 1;
    }
    /* PSG::Play's reading of a _BIT * n: the _UNSIGNED ones are taken as signed, the others not; n = 64
     * has the type byte of n = 0 and reads 0 (varptr_bit) */
    int n = ref[0] & 63;
    if (!play || !(ref[0] & 64) || n > 56)
        return 0;
    uint64_t bits = (n > 32 ? *(const uint64_t *)e->p : *(const uint32_t *)e->p) & ((UINT64_C(1) << n) - 1);
    *v = (long double)bits;
    if (n && (ref[0] & 128) && bits >> (n - 1))
        *v -= (long double)(UINT64_C(1) << n);
    return 1;
}

int qbrt_varptr_bytes(const uint8_t *ref, const uint8_t **bytes, int32_t *len) {
    const varptr_entry *e = ref[0] == 3 ? varptr_find(ref) : NULL;
    if (!e)
        return 0;
    if (e->fixlen) {
        *bytes = (const uint8_t *)e->p;
        *len = e->fixlen;
    } else {
        const qbrt_str *s = (const qbrt_str *)e->p;
        *bytes = (const uint8_t *)s->chr;
        *len = s->len;
    }
    return 1;
}

/* The state sub_draw shares with draw_num (sub_draw_cp, sub_draw_i, ...). */
typedef struct {
    const uint8_t *cp;
    int32_t len, i;
    int invalid, undefined;
} draw_state;

/* draw_num: a number of a DRAW command: digits with an optional decimal
 * point and sign (spaces and tabs skipped before them), or '=' and a VARPTR$
 * string. invalid and undefined are libqb's draw_num_invalid and
 * draw_num_undefined. */
static double draw_num(draw_state *ds) {
    int dp = 0, vptr = 0;
    double d = 0, dp_mult = 0.1, sgn = 1;
    ds->invalid = 0;
    ds->undefined = 1;
    for (;;) {
        int c;
        if (ds->i >= ds->len)
            return d * sgn;
        c = ds->cp[ds->i];
        if (vptr) {
            long double v;
            if (ds->i + 2 >= ds->len || !qbrt_varptr_num(ds->cp + ds->i, 0, &v)) {
                ds->invalid = 1;
                return 0;
            }
            ds->i += 3;
            ds->invalid = 0;
            ds->undefined = 0;
            return (double)v;
        }
        if (c == 32 || c == 9) {
            ds->i++;
        } else if (c >= '0' && c <= '9') {
            c -= '0';
            if (dp) {
                d += (double)c * dp_mult;
                dp_mult /= 10.0;
            } else {
                d = d * 10 + c;
            }
            ds->undefined = 0;
            ds->invalid = 0;
            ds->i++;
        } else if (c == '-') {
            if (dp || !ds->undefined)
                return d * sgn;
            sgn = -sgn;
            ds->invalid = 1;
            ds->i++;
        } else if (c == '+') {
            if (dp || !ds->undefined)
                return d * sgn;
            ds->invalid = 1;
            ds->i++;
        } else if (c == '.') {
            if (dp)
                return d * sgn;
            dp = 1;
            dp_mult = 0.1;
            if (!ds->undefined)
                ds->invalid = 1;
            ds->i++;
        } else if (c == '=') {
            if (ds->invalid || dp || !ds->undefined) {
                ds->invalid = 1;
                return 0;
            }
            vptr = 1;
            ds->i++;
        } else {
            return d * sgn;
        }
    }
}

/* The unit vectors of U, R, E and F for an angle (the TA rotation of sub_draw). */
static void draw_vectors(double r, double ta, double *vx, double *vy, double *hx, double *hy, double *ex, double *ey,
                         double *fx, double *fy) {
    *vx = 0, *vy = -1, *ex = r, *ey = -1, *hx = r, *hy = 0, *fx = r, *fy = 1;
    if (ta) {
        double d = ta * 0.0174532925199433, s = sin(d), c = cos(d), x, y;
        x = *vx, y = *vy;
        *vx = x * c + y * s, *vy = y * c - x * s;
        x = *hx, y = *hy;
        *hx = x * c + y * s, *hy = y * c - x * s;
        x = *ex, y = *ey;
        *ex = x * c + y * s, *ey = y * c - x * s;
        x = *fx, y = *fy;
        *fx = x * c + y * s, *fy = y * c - x * s;
    }
}

#define DRAW_STACK 8192

/* c64 = d for a double: truncation, INT64_MIN when out of range, as the
 * x86-64 cvttsd2si does */
static int64_t trunc64(double d) {
    if (!(d > -9223372036854775808.0 && d < 9223372036854775808.0))
        return INT64_MIN;
    return (int64_t)d;
}

/* The graphics cursor a pixel position stands for (sub_draw's "revert px,py"). */
static void draw_unmap(const qbrt_img *wp, double px, double py, double *x, double *y) {
    if (wp->clipping_or_scaling == 2) {
        *x = (px - wp->view_offset_x - wp->scaling_offset_x) / wp->scaling_x;
        *y = (py - wp->view_offset_y - wp->scaling_offset_y) / wp->scaling_y;
    } else if (wp->clipping_or_scaling) {
        *x = px - wp->view_offset_x;
        *y = py - wp->view_offset_y;
    } else {
        *x = px;
        *y = py;
    }
}

/* sub_draw */
void qbrt_draw(qbrt_str *s) {
    qbrt_img *wp;
    double r = 1, ir = 1, vx, vy, hx, hy, ex, ey, fx, fy, xx, yy, px, py, px2, py2, d;
    double draw_ta, draw_scale;
    uint32_t col;
    int32_t c, prefix_b = 0, prefix_n = 0, stacksize = 0;
    int64_t c64, c64c;
    draw_state ds;
    static const uint8_t *stack_cp[DRAW_STACK];
    static int32_t stack_len[DRAW_STACK], stack_i[DRAW_STACK];

    if (qbrt_new_error)
        return;
    qbrt_gfx_init();
    wp = qbrt_gfx_wp();
    if (wp->text) {
        qbrt_error(5);
        return;
    }
    draw_ta = wp->draw_ta;
    draw_scale = wp->draw_scale;

    /* aspect ratio: 32-bit and 256-colour images are square; the legacy modes
     * assume a 4:3 monitor of their own resolution */
    switch (wp->compatible_mode) {
    case 1: case 7: case 13: r = 4.0 / ((3.0 / 200.0) * 320.0); break;
    case 2: case 8: r = 4.0 / ((3.0 / 200.0) * 640.0); break;
    case 9: case 10: r = 4.0 / ((3.0 / 350.0) * 640.0); break;
    case 11: case 12: r = 4.0 / ((3.0 / 480.0) * 640.0); break;
    default: break;
    }
    ir = 1 / r;
    draw_vectors(r, draw_ta, &vx, &vy, &hx, &hy, &ex, &ey, &fx, &fy);

    /* the position in pixels of the image, as the viewport and window put it */
    if (wp->clipping_or_scaling == 2) {
        px = wp->x * wp->scaling_x + wp->scaling_offset_x + wp->view_offset_x;
        py = wp->y * wp->scaling_y + wp->scaling_offset_y + wp->view_offset_y;
    } else if (wp->clipping_or_scaling) {
        px = wp->x + wp->view_offset_x;
        py = wp->y + wp->view_offset_y;
    } else {
        px = wp->x;
        py = wp->y;
    }
    col = wp->draw_color;

    ds.cp = (const uint8_t *)s->chr;
    ds.len = s->len;
    ds.i = 0;

    for (;;) {
        if (ds.i >= ds.len) {
            if (stacksize) {
                stacksize--;
                ds.cp = stack_cp[stacksize];
                ds.len = stack_len[stacksize];
                ds.i = stack_i[stacksize];
                continue;
            }
            draw_unmap(wp, px, py, &px, &py);
            wp->x = (float)px;
            wp->y = (float)py;
            return;
        }
        c = ds.cp[ds.i];
        if (c >= 97 && c <= 122)
            c -= 32;

        switch (c) {
        case 'M': {
            int rel;
            do {
                ds.i++;
                if (ds.i >= ds.len) {
                    qbrt_error(5);
                    return;
                }
                c = ds.cp[ds.i];
            } while (c == 32 || c == 9);
            rel = c == '+' || c == '-';
            px2 = draw_num(&ds);
            if (ds.invalid || ds.undefined) {
                qbrt_error(5);
                return;
            }
            if (ds.i >= ds.len || ds.cp[ds.i] != ',') {
                qbrt_error(5);
                return;
            }
            ds.i++;
            py2 = draw_num(&ds);
            if (ds.invalid || ds.undefined) {
                qbrt_error(5);
                return;
            }
            if (rel) {
                xx = (px2 * ir) * hx - (py2 * ir) * vx;
                yy = px2 * hy - py2 * vy;
                px2 = px + xx * draw_scale;
                py2 = py + yy * draw_scale;
            }
            if (!prefix_b)
                fast_line(wp, (int32_t)qbrt_qbr(px), (int32_t)qbrt_qbr(py), (int32_t)qbrt_qbr(px2), (int32_t)qbrt_qbr(py2), col);
            if (!prefix_n) {
                px = px2;
                py = py2;
            }
            prefix_b = 0;
            prefix_n = 0;
            continue;
        }
        case 'T':
            do {
                ds.i++;
                if (ds.i >= ds.len) {
                    qbrt_error(5);
                    return;
                }
                c = ds.cp[ds.i];
            } while (c == 32 || c == 9);
            if (c != 'A' && c != 'a') {
                qbrt_error(5);
                return;
            }
            ds.i++;
            d = draw_num(&ds);
            if (ds.invalid || ds.undefined) {
                qbrt_error(5);
                return;
            }
            draw_ta = d;
            wp->draw_ta = draw_ta;
            draw_vectors(r, draw_ta, &vx, &vy, &hx, &hy, &ex, &ey, &fx, &fy);
            continue;
        case 'A':
            ds.i++;
            d = draw_num(&ds);
            if (ds.invalid || ds.undefined || (d != 0 && d != 1 && d != 2 && d != 3)) {
                qbrt_error(5);
                return;
            }
            draw_ta = d * 90;
            wp->draw_ta = draw_ta;
            draw_vectors(r, draw_ta, &vx, &vy, &hx, &hy, &ex, &ey, &fx, &fy);
            continue;
        case 'U': xx = vx, yy = vy; goto udlr;
        case 'D': xx = -vx, yy = -vy; goto udlr;
        case 'L': xx = -hx, yy = -hy; goto udlr;
        case 'R': xx = hx, yy = hy; goto udlr;
        case 'E': xx = ex, yy = ey; goto udlr;
        case 'F': xx = fx, yy = fy; goto udlr;
        case 'G': xx = -ex, yy = -ey; goto udlr;
        case 'H': xx = -fx, yy = -fy; goto udlr;
        case 'C':
            ds.i++;
            d = draw_num(&ds);
            if (ds.invalid || ds.undefined) {
                qbrt_error(5);
                return;
            }
            c64 = trunc64(d);
            if ((double)c64 != d) {
                qbrt_error(5);
                return;
            }
            col = (uint32_t)c64;
            wp->draw_color = col;
            continue;
        case 'B':
            prefix_b = 1;
            ds.i++;
            continue;
        case 'N':
            prefix_n = 1;
            ds.i++;
            continue;
        case 'S':
            ds.i++;
            d = draw_num(&ds);
            if (ds.invalid || ds.undefined || d < 0) {
                qbrt_error(5);
                return;
            }
            draw_scale = d / 4.0;
            wp->draw_scale = draw_scale;
            continue;
        case 'P':
            ds.i++;
            d = draw_num(&ds);
            if (ds.invalid || ds.undefined) {
                qbrt_error(5);
                return;
            }
            c64c = trunc64(d);
            if ((double)c64c != d) {
                qbrt_error(5);
                return;
            }
            if (ds.i >= ds.len || ds.cp[ds.i] != ',') {
                qbrt_error(5);
                return;
            }
            ds.i++;
            d = draw_num(&ds);
            if (ds.invalid || ds.undefined) {
                qbrt_error(5);
                return;
            }
            c64 = trunc64(d);
            if ((double)c64 != d) {
                qbrt_error(5);
                return;
            }
            draw_unmap(wp, px, py, &xx, &yy);
            qbrt_paint((float)xx, (float)yy, (uint32_t)c64c, (uint32_t)c64, NULL, 2 + 4);
            col = (uint32_t)c64c;
            continue;
        case 'X': {
            const uint8_t *xp;
            int32_t xlen;
            ds.i++;
            if (ds.i + 2 >= ds.len || !qbrt_varptr_bytes(ds.cp + ds.i, &xp, &xlen)) {
                qbrt_error(5);
                return;
            }
            ds.i += 3;
            if (stacksize == DRAW_STACK) {
                qbrt_error(6);
                return;
            }
            stack_cp[stacksize] = ds.cp;
            stack_len[stacksize] = ds.len;
            stack_i[stacksize] = ds.i;
            stacksize++;
            ds.i = 0;
            ds.cp = xp;
            ds.len = xlen;
            continue;
        }
        case 32:
        case 9:
        case ';':
            ds.i++;
            continue;
        default:
            qbrt_error(5);
            return;
        }

    udlr:
        ds.i++;
        d = draw_num(&ds);
        if (ds.invalid) {
            qbrt_error(5);
            return;
        }
        if (ds.undefined)
            d = 1;
        xx *= d;
        yy *= d;
        xx = xx * ir;
        px2 = px + xx * draw_scale;
        py2 = py + yy * draw_scale;
        if (!prefix_b)
            fast_line(wp, (int32_t)qbrt_qbr(px), (int32_t)qbrt_qbr(py), (int32_t)qbrt_qbr(px2), (int32_t)qbrt_qbr(py2), col);
        if (!prefix_n) {
            px = px2;
            py = py2;
        }
        prefix_b = 0;
        prefix_n = 0;
    }
}
