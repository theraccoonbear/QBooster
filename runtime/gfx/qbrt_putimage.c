/*
 * _PUTIMAGE between 32-bit and palette images.
 *
 * Port of sub__putimage from QB64-PE 4.5.0 internal/c/libqb.cpp: the
 * software paths, an image onto itself included, without hardware images,
 * text sources, VIEW and WINDOW. Pinned by conformance/gfx_putimage.bas,
 * gfx_pal_putimage*.bas.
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

static void swap32(int32_t *a, int32_t *b) {
    int32_t t = *a;
    *a = *b;
    *b = t;
}

/* One pixel of the copy loops: a 32-bit source is blended (or copied when
 * either image has alpha off); a palette source is copied by index into a
 * palette destination, or through its palette into a 32-bit one, skipping
 * its clear colour (put_8*, put_8_32* in libqb). */
static inline void xfer(qbrt_img *d, intptr_t di, const qbrt_img *s, intptr_t si) {
    if (s->px8) {
        uint32_t c = s->px8[si];
        if (c == (uint32_t)s->transparent_color)
            return;
        if (d->px8)
            d->px8[di] = (uint8_t)c;
        else
            d->px[di] = s->pal[c];
    } else if (s->alpha_disabled || d->alpha_disabled) {
        d->px[di] = s->px[si];
    } else {
        qbrt_gfx_blendpx(d->px + di, s->px[si]);
    }
}

void qbrt_putimage(double f_dx1, double f_dy1, double f_dx2, double f_dy2, int32_t src, int32_t dst, double f_sx1,
                   double f_sy1, double f_sx2, double f_sy2, int32_t passed) {
    int32_t si, di;
    qbrt_img *s, *d;
    int32_t sw, sh, dw, dh;
    int32_t sx1, sy1, sx2, sy2, dx1, dy1, dx2, dy2;
    int32_t w, h, x, y, xx, yy, xdir, dskip, sskip;
    int32_t flip = 0, mirror = 0;
    int32_t srcClipX1, srcClipY1, srcClipX2, srcClipY2, dstClipX1, dstClipY1, dstClipX2, dstClipY2;
    double mx, my, fx, fy, fsx1, fsy1, fsx2, fsy2;
    intptr_t soff, doff, srow;

    qbrt_gfx_init();
    si = (passed & 8) ? qbrt_gfx_resolve(src) : qbrt_gfx_read_index;
    if (si < 0)
        return;
    di = (passed & 32) ? qbrt_gfx_resolve(dst) : qbrt_gfx_write_index;
    if (di < 0)
        return;
    s = &qbrt_gfx_imgs[si];
    d = &qbrt_gfx_imgs[di];
    if (!s->text && d->text) {
        qbrt_error(5);
        return;
    }
    if (s->text) {
        qbrt_unimplemented("_PUTIMAGE from a text image");
        return;
    }
    if (!s->px8 && d->px8) {
        qbrt_error(5);
        return;
    }
    if (si == di) {
        /* libqb puts a copy (func__copyimage) and frees it, but passes the
         * destination index where a handle is expected: a destination image
         * -k names SCREEN page k, made if missing, and the copy goes there;
         * without a destination argument the copy is of page 0. Only a page
         * given by number is put onto itself (conformance/gfx_pal_putimage_self). */
        int32_t d0 = (passed & 32) && dst < 0 ? -dst : dst;
        int32_t t = qbrt_copyimage(d0, 0, 0);
        if (qbrt_new_error)
            return;
        qbrt_putimage(f_dx1, f_dy1, f_dx2, f_dy2, t, d0, f_sx1, f_sy1, f_sx2, f_sy2, passed | 8);
        /* sub__freeimage does nothing while an error is pending */
        if (!qbrt_new_error)
            qbrt_freeimage(t, 1);
        return;
    }

    sw = s->width;
    sh = s->height;
    dw = d->width;
    dh = d->height;

    if (passed & 2) {
        f_dx1 = d->x + f_dx1;
        f_dy1 = d->y + f_dy1;
    }
    if (passed & 16) {
        f_dx2 = f_dx1 + f_dx2;
        f_dy2 = f_dy1 + f_dy2;
    }
    if (passed & 256) {
        f_sx1 = s->x + f_sx1;
        f_sy1 = s->y + f_sy1;
    }
    if (passed & 1024) {
        f_sx2 = f_sx1 + f_sx2;
        f_sy2 = f_sy1 + f_sy2;
    }

    /* the graphics cursors, for a later STEP */
    if (passed & 4) {
        d->x = (float)f_dx2;
        d->y = (float)f_dy2;
    } else if (passed & 1) {
        if (passed & 512) {
            d->x = (float)(f_dx1 + fabs(f_sx2 - f_sx1));
            d->y = (float)(f_dy1 + fabs(f_sy2 - f_sy1));
        } else {
            d->x = (float)(f_dx1 + fabs(sw - f_sx1));
            d->y = (float)(f_dy1 + fabs(sh - f_sy1));
        }
    } else {
        d->x = (float)dw;
        d->y = (float)dh;
    }
    if (passed & 512) {
        s->x = (float)f_sx2;
        s->y = (float)f_sy2;
    } else {
        s->x = (float)sw;
        s->y = (float)sh;
    }

    dx1 = dy1 = dx2 = dy2 = 0;
    if (passed & 1) {
        dx1 = qbrt_qbr_float_to_long((float)f_dx1);
        dy1 = qbrt_qbr_float_to_long((float)f_dy1);
        if (passed & 4) {
            dx2 = qbrt_qbr_float_to_long((float)f_dx2);
            dy2 = qbrt_qbr_float_to_long((float)f_dy2);
        }
    }
    sx1 = sy1 = sx2 = sy2 = 0;
    if (passed & 64) {
        sx1 = qbrt_qbr_float_to_long((float)f_sx1);
        sy1 = qbrt_qbr_float_to_long((float)f_sy1);
        if (passed & 512) {
            sx2 = qbrt_qbr_float_to_long((float)f_sx2);
            sy2 = qbrt_qbr_float_to_long((float)f_sy2);
        }
    }

    srcClipX1 = 0;
    srcClipY1 = 0;
    srcClipX2 = sw - 1;
    srcClipY2 = sh - 1;
    dstClipX1 = 0;
    dstClipY1 = 0;
    dstClipX2 = dw - 1;
    dstClipY2 = dh - 1;

    if ((passed & 4) && (passed & 512)) {
        if (abs(dx2 - dx1) == abs(sx2 - sx1) && abs(dy2 - dy1) == abs(sy2 - sy1))
            goto reverse;
        goto stretch;
    }
    if (passed & 4) {
        if (passed & 64) {
            sx2 = sx1 + abs(dx2 - dx1);
            sy2 = sy1 + abs(dy2 - dy1);
            goto reverse;
        }
        sx2 = sw - 1;
        sy2 = sh - 1;
        if (abs(dx2 - dx1) + 1 == sw && abs(dy2 - dy1) + 1 == sh)
            goto reverse;
        goto stretch;
    }
    if (passed & 512) {
        if (passed & 1) {
            dx2 = dx1 + abs(sx2 - sx1);
            dy2 = dy1 + abs(sy2 - sy1);
            goto reverse;
        }
        dx2 = dw - 1;
        dy2 = dh - 1;
        if (abs(sx2 - sx1) + 1 == dw && abs(sy2 - sy1) + 1 == dh)
            goto reverse;
        goto stretch;
    }
    if (passed & 64) {
        qbrt_error(5);
        return;
    }
    if (passed & 1) {
        sx2 = sw - 1;
        sy2 = sh - 1;
        dx2 = dx1 + sx2;
        dy2 = dy1 + sy2;
        goto clip;
    }

    /* no coordinates: the whole source onto the whole destination */
    sx2 = sw - 1;
    sy2 = sh - 1;
    dx2 = dw - 1;
    dy2 = dh - 1;
    if (sx2 == dx2 && sy2 == dy2)
        goto noflip;
    w = dx2 - dx1;
    h = dy2 - dy1;
    fsx1 = sx1;
    fsy1 = sy1;
    fsx2 = sx2;
    fsy2 = sy2;
    fsx1 -= 0.499999;
    fsx2 += 0.499999;
    fsy1 -= 0.499999;
    fsy2 += 0.499999;
    mx = w ? (fsx2 - fsx1) / ((double)w) : 0.0;
    my = h ? (fsy2 - fsy1) / ((double)h) : 0.0;
    goto stretch_noreverse_noclip;

stretch:
    if (dx2 < dx1 && sx2 > sx1)
        mirror = 1;
    if (sx2 < sx1 && dx2 > dx1)
        mirror = 1;
    if (dx2 < dx1)
        swap32(&dx1, &dx2);
    if (sx2 < sx1)
        swap32(&sx1, &sx2);
    if (dy2 < dy1 && sy2 > sy1)
        flip = 1;
    if (sy2 < sy1 && dy2 > dy1)
        flip = 1;
    if (dy2 < dy1)
        swap32(&dy1, &dy2);
    if (sy2 < sy1)
        swap32(&sy1, &sy2);

    w = dx2 - dx1;
    h = dy2 - dy1;
    /* "pull" the corners so every source pixel is evenly represented */
    fsx1 = sx1 - 0.499999;
    fsx2 = sx2 + 0.499999;
    fsy1 = sy1 - 0.499999;
    fsy2 = sy2 + 0.499999;
    mx = w ? (fsx2 - fsx1) / ((double)w) : 0.0;
    my = h ? (fsy2 - fsy1) / ((double)h) : 0.0;

    if (dx1 < dstClipX1) {
        if (mirror)
            fsx2 += ((double)(dx1 - dstClipX1)) * mx;
        else
            fsx1 -= ((double)(dx1 - dstClipX1)) * mx;
        dx1 = dstClipX1;
    }
    if (dy1 < dstClipY1) {
        if (flip)
            fsy2 += ((double)(dy1 - dstClipY1)) * my;
        else
            fsy1 -= ((double)(dy1 - dstClipY1)) * my;
        dy1 = dstClipY1;
    }
    if (dx2 > dstClipX2) {
        if (mirror)
            fsx1 += ((double)(dx2 - dstClipX2)) * mx;
        else
            fsx2 -= ((double)(dx2 - dstClipX2)) * mx;
        dx2 = dstClipX2;
    }
    if (dy2 > dstClipY2) {
        if (flip)
            fsy1 += ((double)(dy2 - dstClipY2)) * my;
        else
            fsy2 -= ((double)(dy2 - dstClipY2)) * my;
        dy2 = dstClipY2;
    }
    if (w) {
        if (fsx1 < (((double)srcClipX1) - 0.4999999)) {
            x = qbrt_gfx_trunc(((((double)srcClipX1) - 0.499999) - fsx1) / mx + 1.0);
            if (mirror)
                dx2 -= x;
            else
                dx1 += x;
            fsx1 += ((double)x) * mx;
        }
        if (fsx2 > (((double)srcClipX2) + 0.4999999)) {
            x = qbrt_gfx_trunc((fsx2 - (((double)srcClipX2) + 0.499999)) / mx + 1.0);
            if (mirror)
                dx1 += x;
            else
                dx2 -= x;
            fsx2 -= (((double)x) * mx);
        }
    }
    if (h) {
        if (fsy1 < (((double)srcClipY1) - 0.4999999)) {
            y = qbrt_gfx_trunc(((((double)srcClipY1) - 0.499999) - fsy1) / my + 1.0);
            if (flip)
                dy2 -= y;
            else
                dy1 += y;
            fsy1 += ((double)y) * my;
        }
        if (fsy2 > (((double)srcClipY2) + 0.4999999)) {
            y = qbrt_gfx_trunc((fsy2 - (((double)srcClipY2) + 0.499999)) / my + 1.0);
            if (flip)
                dy1 += y;
            else
                dy2 -= y;
            fsy2 -= (((double)y) * my);
        }
    }
    if (dx1 > dx2 || dy1 > dy2)
        return;

stretch_noreverse_noclip:
    w = dx2 - dx1 + 1;
    h = dy2 - dy1 + 1;
    if (flip) {
        if (mirror) {
            doff = (intptr_t)dy2 * dw + dx2;
            dskip = -dw + w;
        } else {
            doff = (intptr_t)dy2 * dw + dx1;
            dskip = -dw - w;
        }
    } else {
        if (mirror) {
            doff = (intptr_t)dy1 * dw + dx2;
            dskip = dw + w;
        } else {
            doff = (intptr_t)dy1 * dw + dx1;
            dskip = dw - w;
        }
    }
    xdir = mirror ? -1 : 1;
    yy = h;
    fy = fsy1;
    fsx1 -= mx;
    if (!s->px8) {
        const uint32_t *ulp;
        uint32_t *dp = d->px + doff;
        if (s->alpha_disabled || d->alpha_disabled) {
            do {
                xx = w;
                ulp = s->px + (intptr_t)sw * qbrt_qbr_double_to_long(fy);
                fx = fsx1;
                do {
                    fx += mx;
                    *dp = ulp[qbrt_qbr_double_to_long(fx)];
                    dp += xdir;
                } while (--xx);
                dp += dskip;
                fy += my;
            } while (--yy);
        } else {
            do {
                xx = w;
                ulp = s->px + (intptr_t)sw * qbrt_qbr_double_to_long(fy);
                fx = fsx1;
                do {
                    fx += mx;
                    qbrt_gfx_blendpx(dp, ulp[qbrt_qbr_double_to_long(fx)]);
                    dp += xdir;
                } while (--xx);
                dp += dskip;
                fy += my;
            } while (--yy);
        }
        return;
    }
    do {
        xx = w;
        srow = (intptr_t)sw * qbrt_qbr_double_to_long(fy);
        fx = fsx1;
        do {
            fx += mx;
            xfer(d, doff, s, srow + qbrt_qbr_double_to_long(fx));
            doff += xdir;
        } while (--xx);
        doff += dskip;
        fy += my;
    } while (--yy);
    return;

reverse:
    if (dx2 < dx1 && sx2 > sx1)
        mirror = 1;
    if (sx2 < sx1 && dx2 > dx1)
        mirror = 1;
    if (dx2 < dx1)
        swap32(&dx1, &dx2);
    if (sx2 < sx1)
        swap32(&sx1, &sx2);
    if (dy2 < dy1 && sy2 > sy1)
        flip = 1;
    if (sy2 < sy1 && dy2 > dy1)
        flip = 1;
    if (dy2 < dy1)
        swap32(&dy1, &dy2);
    if (sy2 < sy1)
        swap32(&sy1, &sy2);

clip:
    if (dx1 < dstClipX1) {
        if (mirror)
            sx2 += (dx1 - dstClipX1);
        else
            sx1 -= (dx1 - dstClipX1);
        dx1 = dstClipX1;
    }
    if (dy1 < dstClipY1) {
        if (flip)
            sy2 += (dy1 - dstClipY1);
        else
            sy1 -= (dy1 - dstClipY1);
        dy1 = dstClipY1;
    }
    if (dx2 > dstClipX2) {
        if (mirror)
            sx1 += (dx2 - dstClipX2);
        else
            sx2 -= (dx2 - dstClipX2);
        dx2 = dstClipX2;
    }
    if (dy2 > dstClipY2) {
        if (flip)
            sy1 += (dy2 - dstClipY2);
        else
            sy2 -= (dy2 - dstClipY2);
        dy2 = dstClipY2;
    }
    if (sx1 < srcClipX1) {
        if (mirror)
            dx2 += (sx1 - srcClipX1);
        else
            dx1 -= (sx1 - srcClipX1);
        sx1 = srcClipX1;
    }
    if (sy1 < srcClipY1) {
        if (flip)
            dy2 += (sy1 - srcClipY1);
        else
            dy1 -= (sy1 - srcClipY1);
        sy1 = srcClipY1;
    }
    if (sx2 > srcClipX2) {
        if (mirror)
            dx1 += (sx2 - srcClipX2);
        else
            dx2 -= (sx2 - srcClipX2);
        sx2 = srcClipX2;
    }
    if (sy2 > srcClipY2) {
        if (flip)
            dy1 += (sy2 - srcClipY2);
        else
            dy2 -= (sy2 - srcClipY2);
        sy2 = srcClipY2;
    }
    if (dx1 > dx2 || dy1 > dy2)
        return;

    if (mirror) {
        w = dx2 - dx1 + 1;
        doff = (intptr_t)dy1 * dw + dx1;
        dskip = dw - w;
        if (flip) {
            soff = (intptr_t)sy2 * sw + sx2;
            sskip = -sw + w;
        } else {
            soff = (intptr_t)sy1 * sw + sx2;
            sskip = w + sw;
        }
        h = dy2 - dy1 + 1;
        if (!s->px8) {
            const uint32_t *sp = s->px + soff;
            uint32_t *dp = d->px + doff;
            int copy = s->alpha_disabled || d->alpha_disabled;
            do {
                xx = w;
                do {
                    if (copy)
                        *dp = *sp;
                    else
                        qbrt_gfx_blendpx(dp, *sp);
                    dp++;
                    sp--;
                } while (--xx);
                sp += sskip;
                dp += dskip;
            } while (--h);
            return;
        }
        do {
            xx = w;
            do {
                xfer(d, doff, s, soff);
                doff++;
                soff--;
            } while (--xx);
            soff += sskip;
            doff += dskip;
        } while (--h);
        return;
    }

noflip:
    w = dx2 - dx1 + 1;
    doff = (intptr_t)dy1 * dw + dx1;
    dskip = dw - w;
    if (flip) {
        soff = (intptr_t)sy2 * sw + sx1;
        sskip = -w - sw;
    } else {
        soff = (intptr_t)sy1 * sw + sx1;
        sskip = sw - w;
    }
    h = dy2 - dy1 + 1;
    if (!s->px8) {
        const uint32_t *sp = s->px + soff;
        uint32_t *dp = d->px + doff;
        if (s->alpha_disabled || d->alpha_disabled) {
            do {
                memcpy(dp, sp, (size_t)w * sizeof *dp);
                sp += w + sskip;
                dp += w + dskip;
            } while (--h);
        } else {
            do {
                xx = w;
                do {
                    qbrt_gfx_blendpx(dp, *sp);
                    dp++;
                    sp++;
                } while (--xx);
                sp += sskip;
                dp += dskip;
            } while (--h);
        }
        return;
    }
    do {
        xx = w;
        do {
            xfer(d, doff, s, soff);
            doff++;
            soff++;
        } while (--xx);
        soff += sskip;
        doff += dskip;
    } while (--h);
}
