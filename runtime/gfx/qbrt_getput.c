/*
 * GET and PUT with graphics coordinates: a rectangle of pixels to and from an
 * array, on palette and 32-bit images.
 *
 * Port of sub_graphics_get and sub_graphics_put from QB64-PE 4.5.0
 * internal/c/libqb.cpp, without the VIEW and WINDOW branches (not
 * implemented). The array holds two 16-bit numbers (the width in bits, or in
 * pixels on a 32-bit image, and the height) and then the rows in the layout of
 * the image's bits per pixel: 1 and 2 bits packed, 4 bits as four planes per
 * row, 8 and 32 bits as they are. Pinned by conformance/gfx_getput*.bas.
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

#include <stdlib.h>
#include <string.h>

static int32_t bits_per_pixel(const qbrt_img *im) {
    if (!im->px8)
        return 32;
    switch (im->mask) {
    case 1: return 1;
    case 3: return 2;
    case 15: return 4;
    default: return 8;
    }
}

/* The buffer is the array's bytes as qb64pe lays them out, little-endian
 * numbers on any host (ADR-1431): a copy of the first n bytes (whole numbers
 * of w bytes, at most len) through qbrt_le_copy, padded with zeros to size. */
static uint8_t *buffer_in(const void *base, int64_t len, int32_t w, int64_t n, int64_t size, int64_t *copied) {
    uint8_t *buf;
    if (w < 1)
        w = 1;
    if (n > len)
        n = len;
    n = (n + w - 1) / w * w;
    if (n > len)
        n = len / w * w;
    buf = calloc((size_t)(size > n ? size : n) + 1, 1);
    if (!buf) {
        qbrt_error(7);
        return NULL;
    }
    qbrt_le_copy(buf, base, n, w);
    *copied = n;
    return buf;
}

/* sub_graphics_get. passed: 1 = STEP on the first point, 2 = STEP on the
 * second, 4 = the colour of pixels off the image (without it, a rectangle
 * that leaves the image is error 5). */
void qbrt_graphics_get(float x1f, float y1f, float x2f, float y2f, void *base, int64_t len, int32_t w8, uint32_t mask,
                       int32_t passed) {
    /* col2 is static in libqb: the 2-bit branch writes it, stale, as the last
     * byte of a row whose width is not a multiple of 4 */
    static uint32_t col2;
    qbrt_img *rp;
    int32_t x1, y1, x2, y2, z, w, h, bits, x, y, sx, sy, x3, y3, z2;
    int64_t bytes, real, copied = 0;
    uint32_t col, off, col1, col3, col4, byte;
    uint8_t *buf, *cp, *cp1, *cp2, *cp3, *cp4;
    uint16_t dims[2];

    if (qbrt_new_error)
        return;
    qbrt_gfx_init();
    rp = qbrt_gfx_rp();
    if (rp->text) {
        qbrt_error(5);
        return;
    }
    if (passed & 1) {
        x1f = rp->x + x1f;
        y1f = rp->y + y1f;
    }
    rp->x = x1f;
    rp->y = y1f;
    if (passed & 2) {
        x2f = rp->x + x2f;
        y2f = rp->y + y2f;
    }
    rp->x = x2f;
    rp->y = y2f;
    x1 = qbrt_qbr_float_to_long(x1f);
    y1 = qbrt_qbr_float_to_long(y1f);
    x2 = qbrt_qbr_float_to_long(x2f);
    y2 = qbrt_qbr_float_to_long(y2f);
    if (x2 < x1) {
        z = x1;
        x1 = x2;
        x2 = z;
    }
    if (y2 < y1) {
        z = y1;
        y1 = y2;
        y2 = z;
    }
    sx = rp->width;
    sy = rp->height;
    if (!(passed & 4)) {
        if (x1 < 0 || y1 < 0 || x2 >= sx || y2 >= sy) {
            qbrt_error(5);
            return;
        }
    }
    w = x2 - x1 + 1;
    h = y2 - y1 + 1;
    bits = bits_per_pixel(rp);

    /* bytes: libqb's size check; real: what the loops write */
    switch (bits) {
    case 1:
        z = (w + 7) >> 3;
        bytes = (int64_t)z * h + 4;
        real = bytes;
        break;
    case 2:
        z = (w + 7) >> 3;
        bytes = (int64_t)z * h + 4;
        real = (int64_t)((w + 3) >> 2) * h + 4;
        break;
    case 4:
        z = (w + 7) >> 3;
        bytes = (int64_t)z * 4 * h + 4;
        real = bytes;
        break;
    case 8:
        bytes = (int64_t)w * h + 4;
        real = bytes;
        break;
    default:
        bytes = (int64_t)w * h * 4 + 4;
        real = bytes;
    }
    if (bytes > len) {
        qbrt_error(5);
        return;
    }
    /* a 2-bit row can be longer than the check allows; libqb writes past
     * the array there, the copy back below stops at its end */
    buf = buffer_in(base, len, w8, real, real, &copied);
    if (!buf)
        return;
    cp = buf + 4;

    if (bits == 1) {
        mask &= 1;
        dims[0] = (uint16_t)w;
        dims[1] = (uint16_t)h;
        for (y = y1; y <= y2; y++) {
            z2 = 128;
            col2 = 0;
            off = (uint32_t)(y * sx + x1);
            for (x = x1; x <= x2; x++) {
                if (x >= 0 && y >= 0 && x < sx && y < sy)
                    col = rp->px8[off];
                else
                    col = mask;
                if (col)
                    col2 |= (uint32_t)z2;
                z2 >>= 1;
                if (!z2) {
                    z2 = 128;
                    *cp++ = (uint8_t)col2;
                    col2 = 0;
                }
                off++;
            }
            if (z2 != 128)
                *cp++ = (uint8_t)col2;
        }
    } else if (bits == 2) {
        mask &= 3;
        dims[0] = (uint16_t)(w * 2);
        dims[1] = (uint16_t)h;
        for (y = y1; y <= y2; y++) {
            byte = 0;
            x3 = 0;
            off = (uint32_t)(y * sx + x1);
            for (x = x1; x <= x2; x++) {
                if (x >= 0 && y >= 0 && x < sx && y < sy)
                    col = rp->px8[off];
                else
                    col = mask;
                byte <<= 2;
                byte |= col;
                if ((x3 & 3) == 3) {
                    *cp++ = (uint8_t)byte;
                    byte = 0;
                }
                x3++;
                off++;
            }
            if (x3 & 3)
                *cp++ = (uint8_t)col2;
        }
    } else if (bits == 4) {
        mask &= 15;
        dims[0] = (uint16_t)w;
        dims[1] = (uint16_t)h;
        y3 = 0;
        for (y = y1; y <= y2; y++) {
            z2 = 128;
            off = (uint32_t)(y * sx + x1);
            cp1 = cp + y3 * z * 4;
            cp2 = cp + y3 * z * 4 + z;
            cp3 = cp + y3 * z * 4 + z * 2;
            cp4 = cp + y3 * z * 4 + z * 3;
            col1 = 0;
            col2 = 0;
            col3 = 0;
            col4 = 0;
            for (x = x1; x <= x2; x++) {
                if (x >= 0 && y >= 0 && x < sx && y < sy)
                    col = rp->px8[off];
                else
                    col = mask;
                if (col & 1)
                    col1 |= (uint32_t)z2;
                if (col & 2)
                    col2 |= (uint32_t)z2;
                if (col & 4)
                    col3 |= (uint32_t)z2;
                if (col & 8)
                    col4 |= (uint32_t)z2;
                z2 >>= 1;
                if (!z2) {
                    z2 = 128;
                    *cp1++ = (uint8_t)col1;
                    *cp2++ = (uint8_t)col2;
                    *cp3++ = (uint8_t)col3;
                    *cp4++ = (uint8_t)col4;
                    col1 = 0;
                    col2 = 0;
                    col3 = 0;
                    col4 = 0;
                }
                off++;
            }
            if (z2 != 128) {
                *cp1 = (uint8_t)col1;
                *cp2 = (uint8_t)col2;
                *cp3 = (uint8_t)col3;
                *cp4 = (uint8_t)col4;
            }
            y3++;
        }
    } else if (bits == 8) {
        mask &= 255;
        dims[0] = (uint16_t)(w * 8);
        dims[1] = (uint16_t)h;
        for (y = y1; y <= y2; y++) {
            off = (uint32_t)(y * sx + x1);
            for (x = x1; x <= x2; x++) {
                if (x >= 0 && y >= 0 && x < sx && y < sy)
                    col = rp->px8[off];
                else
                    col = mask;
                *cp++ = (uint8_t)col;
                off++;
            }
        }
    } else {
        dims[0] = (uint16_t)w; /* the width in pixels, not bits */
        dims[1] = (uint16_t)h;
        for (y = y1; y <= y2; y++) {
            off = (uint32_t)(y * sx + x1);
            for (x = x1; x <= x2; x++) {
                if (x >= 0 && y >= 0 && x < sx && y < sy)
                    col = rp->px[off];
                else
                    col = mask;
                cp[0] = (uint8_t)col;
                cp[1] = (uint8_t)(col >> 8);
                cp[2] = (uint8_t)(col >> 16);
                cp[3] = (uint8_t)(col >> 24);
                cp += 4;
                off++;
            }
        }
    }
    buf[0] = (uint8_t)dims[0];
    buf[1] = (uint8_t)(dims[0] >> 8);
    buf[2] = (uint8_t)dims[1];
    buf[3] = (uint8_t)(dims[1] >> 8);
    qbrt_le_copy(base, buf, copied, w8 < 1 ? 1 : w8);
    free(buf);
}

/* sub_graphics_put. option: 0 none (XOR), 1 PSET, 2 PRESET, 3 AND, 4 OR,
 * 5 XOR. passed: 1 = STEP, 2 = _CLIP (without it, a rectangle that leaves
 * the image is error 5), 4 = the colour left out. */
void qbrt_graphics_put(float x1f, float y1f, void *base, int64_t len, int32_t w8, int32_t option, uint32_t mask,
                       int32_t passed) {
    qbrt_img *wp;
    int32_t step = 0, clip = 0;
    int32_t x1, y1, x2, y2, z, w, h, bits, x, y, sx, sy, x3;
    int64_t bytes, copied = 0;
    uint32_t col, col1, col2, col3, col4, pixelmask;
    uint8_t *buf, *cp, *cp1, *cp2, *cp3, *cp4;
    int32_t y3;

    if (qbrt_new_error)
        return;
    if (passed & 1) {
        step = 1;
        passed -= 1;
    }
    if (passed & 2) {
        clip = 1;
        passed -= 2;
    }
    qbrt_gfx_init();
    wp = qbrt_gfx_wp();
    if (wp->text) {
        qbrt_error(5);
        return;
    }
    if (step) {
        x1f += wp->x;
        y1f += wp->y;
        wp->x = x1f;
        wp->y = y1f;
    }
    x1 = qbrt_qbr_float_to_long(x1f);
    y1 = qbrt_qbr_float_to_long(y1f);
    sx = wp->width;
    sy = wp->height;
    bits = bits_per_pixel(wp);
    if (len < 4) {
        qbrt_error(5);
        return;
    }
    buf = buffer_in(base, len, w8, 4, 4, &copied);
    if (!buf)
        return;
    w = buf[0] | buf[1] << 8;
    h = buf[2] | buf[3] << 8;
    free(buf);
    z = w;
    if (bits == 2) {
        if (w & 1) {
            qbrt_error(5);
            return;
        }
        w >>= 1;
    }
    if (bits == 8) {
        if (w & 7) {
            qbrt_error(5);
            return;
        }
        w >>= 3;
    }
    x2 = x1 + w - 1;
    y2 = y1 + h - 1;
    if (!clip) {
        if (x1 < 0 || y1 < 0 || x2 >= sx || y2 >= sy) {
            qbrt_error(5);
            return;
        }
    }
    if (bits == 32)
        z *= 32;
    z = (z + 7) >> 3;
    bytes = (int64_t)h * z;
    if (bits == 4)
        bytes *= 4;
    if (bytes + 4 > len) {
        qbrt_error(5);
        return;
    }
    buf = buffer_in(base, len, w8, bytes + 4, bytes + 4, &copied);
    if (!buf)
        return;
    cp = buf + 4;
    pixelmask = wp->px8 ? wp->mask : 0xFFFFFFFFu;

#define PUT_OP(lv)                                                                                                     \
    do {                                                                                                               \
        if (!passed || col != mask) {                                                                                  \
            switch (option) {                                                                                          \
            case 0: (lv) ^= col; break;                                                                                \
            case 1: (lv) = col; break;                                                                                 \
            case 2: (lv) = (~col) & pixelmask; break;                                                                  \
            case 3: (lv) &= col; break;                                                                                \
            case 4: (lv) |= col; break;                                                                                \
            case 5: (lv) ^= col; break;                                                                                \
            }                                                                                                          \
        }                                                                                                              \
    } while (0)

    if (bits == 1 || bits == 2) {
        int32_t per = bits == 1 ? 8 : 4;
        mask &= bits == 1 ? 1u : 3u;
        col2 = 0;
        for (y = y1; y <= y2; y++) {
            x3 = 0;
            for (x = x1; x <= x2; x++) {
                if (!(x3--)) {
                    x3 = per - 1;
                    col2 = *cp++;
                }
                if (x >= 0 && y >= 0 && x < sx && y < sy) {
                    uint8_t *px = &wp->px8[(intptr_t)y * sx + x];
                    col = bits == 1 ? (col2 >> x3) & 1 : (col2 >> (x3 << 1)) & 3;
                    PUT_OP(*px);
                }
            }
        }
    } else if (bits == 4) {
        mask &= 15;
        y3 = 0;
        col1 = col2 = col3 = col4 = 0;
        for (y = y1; y <= y2; y++) {
            cp1 = cp + y3 * z * 4;
            cp2 = cp + y3 * z * 4 + z;
            cp3 = cp + y3 * z * 4 + z * 2;
            cp4 = cp + y3 * z * 4 + z * 3;
            x3 = 0;
            for (x = x1; x <= x2; x++) {
                if (!(x3--)) {
                    x3 = 7;
                    col1 = *cp1++;
                    col2 = (uint32_t)(*cp2++) << 1;
                    col3 = (uint32_t)(*cp3++) << 2;
                    col4 = (uint32_t)(*cp4++) << 3;
                }
                if (x >= 0 && y >= 0 && x < sx && y < sy) {
                    uint8_t *px = &wp->px8[(intptr_t)y * sx + x];
                    col = ((col1 >> x3) & 1) | ((col2 >> x3) & 2) | ((col3 >> x3) & 4) | ((col4 >> x3) & 8);
                    PUT_OP(*px);
                }
            }
            y3++;
        }
    } else if (bits == 8) {
        mask &= 255;
        for (y = y1; y <= y2; y++) {
            for (x = x1; x <= x2; x++) {
                if (x >= 0 && y >= 0 && x < sx && y < sy) {
                    uint8_t *px = &wp->px8[(intptr_t)y * sx + x];
                    col = *cp;
                    PUT_OP(*px);
                }
                cp++;
            }
        }
    } else {
        for (y = y1; y <= y2; y++) {
            for (x = x1; x <= x2; x++) {
                if (x >= 0 && y >= 0 && x < sx && y < sy) {
                    uint32_t *px = &wp->px[(intptr_t)y * sx + x];
                    col = (uint32_t)cp[0] | (uint32_t)cp[1] << 8 | (uint32_t)cp[2] << 16 | (uint32_t)cp[3] << 24;
                    PUT_OP(*px);
                }
                cp += 4;
            }
        }
    }
#undef PUT_OP
    free(buf);
}
