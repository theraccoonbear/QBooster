/*
 * _PRINTSTRING with the built-in fonts 8, 14 and 16 on graphics images; on a
 * text image (the console included) the text goes through LOCATE and PRINT.
 *
 * Port of the default-font path of sub__printstring from QB64-PE 4.5.0
 * internal/c/libqb.cpp. Pixels go through pset_and_clip at (x + column,
 * y + row), where x and y are the SINGLE arguments: the sum is truncated
 * toward zero, so fractional and negative positions can repeat a column
 * (conformance/gfx_printstring.bas, "fractional negative
 * positions").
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

void qbrt_printstring(float x, float y, qbrt_str *text, int32_t i, int32_t passed) {
    int32_t old_dest, k, c, row, col, h, vx1, vy1, vx2, vy2;
    qbrt_img *im;
    uint32_t color, background_color;

    if (qbrt_new_error)
        return;
    qbrt_gfx_init();
    old_dest = qbrt_dest_get();
    if (passed & 2) {
        qbrt_dest(i);
        k = qbrt_gfx_resolve(i);
        if (k < 0)
            goto done;
    } else {
        k = qbrt_gfx_write_index;
    }
    im = &qbrt_gfx_imgs[k];
    if (!text->len)
        goto done;
    if (im->text) {
        /* the image is the destination here: LOCATE to (y, x), the text, and
         * LOCATE back to POS and CSRLIN as they were */
        int32_t oldx = qbrt_pos(0), oldy = qbrt_csrlin();
        qbrt_locate(qbrt_gfx_trunc(y), qbrt_gfx_trunc(x), 0, 0, 0, 3);
        qbrt_print_raw(text, 0);
        qbrt_locate(oldy, oldx, 0, 0, 0, 3);
        goto done;
    }
    if (passed & 1) {
        im->x += x;
        im->y += y;
    } else {
        im->x = x;
        im->y = y;
    }
    color = im->color;
    background_color = im->background_color;
    h = (int32_t)im->font;
    vx1 = im->view_x1;
    vy1 = im->view_y1;
    vx2 = im->view_x2;
    vy2 = im->view_y2;
    for (c = 0; c < text->len; c++) {
        const uint8_t *rows;
        int ch = (unsigned char)text->chr[c];
        if (im->font == 8)
            rows = qbrt_font8[ch];
        else if (im->font == 14)
            rows = qbrt_font16[ch] + 1;
        else
            rows = qbrt_font16[ch];
        for (row = 0; row < h; row++) {
            int32_t py = qbrt_gfx_trunc(y + (float)row);
            for (col = 0; col < 8; col++) {
                int32_t px = qbrt_gfx_trunc(x + (float)col);
                int on = (rows[row] >> (7 - col)) & 1;
                switch (im->print_mode) {
                case 3:
                    qbrt_gfx_pset_box(im, px, py, on ? color : background_color, vx1, vy1, vx2, vy2);
                    break;
                case 1:
                    if (on)
                        qbrt_gfx_pset_box(im, px, py, color, vx1, vy1, vx2, vy2);
                    break;
                case 2:
                    if (!on)
                        qbrt_gfx_pset_box(im, px, py, background_color, vx1, vy1, vx2, vy2);
                    break;
                default:
                    break;
                }
            }
        }
        x += 8;
    }

done:
    if (passed & 2)
        qbrt_dest(old_dest);
}
