/*
 * INPUT and LINE INPUT on a page or an image: what qbs_input does there besides
 * reading keys, which core/qbrt_cinput.c shares with the console (docs/adr/1599-*.md).
 *
 * Port of QB64-PE 4.5.0 internal/c/libqb.cpp: qbs_input (the copies of the
 * destination, the box cursor, the backspace redraw, automatic display).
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

/* the statement that is reading: INPUT cannot run inside another INPUT */
static struct {
    int active, autodisplay;
    int32_t dest;           /* the image, 0 when no INPUT waits */
    int32_t saved, scratch; /* two copies of it, as libqb makes them: _NEWIMAGE after INPUT reuses their numbers */
    int32_t cursor_x, cursor_y;
    uint8_t holding_cursor, cursor_show;
    int box; /* the box cursor is drawn */
} in;

void qbrt_gfx_input_begin(void) {
    const qbrt_img *wp;
    in.autodisplay = qbrt_gfx_autodisplay_on();
    in.dest = qbrt_dest_get();
    in.saved = qbrt_copyimage(in.dest, 0, 0);
    if (in.saved == -1)
        qbrt_error(516);
    in.scratch = qbrt_copyimage(in.dest, 0, 0);
    if (in.scratch == -1)
        qbrt_error(517);
    wp = qbrt_gfx_wp();
    in.cursor_x = wp->cursor_x;
    in.cursor_y = wp->cursor_y;
    in.holding_cursor = wp->holding_cursor;
    in.cursor_show = wp->cursor_show;
    qbrt_gfx_wp()->cursor_show = 1;
    in.box = 0;
    in.active = 1;
}

/* A line that blinks, where libqb does not invert the whole cell. */
static int thin_cursor(const qbrt_img *im) {
    return im->font >= 32 || im->compatible_mode == 256 || im->compatible_mode == 32;
}

void qbrt_gfx_input_cursor(int on) {
    qbrt_img *wp = qbrt_gfx_wp();
    int32_t x, y, x0, y0, w, h;
    if (wp->text)
        return;
    if (on && thin_cursor(wp) && (qbrt_gfx_ticks_ms() & 512))
        on = 0;
    if (on == in.box)
        return;
    in.box = on;
    w = thin_cursor(wp) ? 1 : qbrt_gfx_fontwidth(wp->font);
    h = qbrt_gfx_fontheight(wp->font);
    x0 = (wp->cursor_x - 1) * qbrt_gfx_fontwidth(wp->font);
    y0 = (wp->cursor_y - 1) * h;
    for (y = y0; y < y0 + h && y < wp->height; y++)
        for (x = x0; x < x0 + w && x < wp->width; x++) {
            size_t at = (size_t)y * (size_t)wp->width + (size_t)x;
            if (wp->px8)
                wp->px8[at] = (uint8_t)((wp->px8[at] ^ wp->color) & wp->mask);
            else
                wp->px[at] ^= wp->color;
        }
}

void qbrt_gfx_input_redraw(const char *s, int32_t len) {
    int32_t i;
    qbrt_img *wp;
    qbrt_pcopy(in.saved, in.scratch);
    qbrt_dest(in.scratch);
    wp = qbrt_gfx_wp();
    wp->cursor_x = in.cursor_x;
    wp->cursor_y = in.cursor_y;
    wp->holding_cursor = in.holding_cursor;
    for (i = 0; i < len; i++)
        qbrt_gfx_page_print(s + i, 1, 0);
    qbrt_dest(in.dest);
    qbrt_pcopy(in.scratch, in.dest);
    /* the image's own holding_cursor stays, as in libqb: after a Backspace at the
     * last column the next key goes to the next row (conformance/win_input_wrap) */
    wp = qbrt_gfx_wp();
    wp->cursor_x = qbrt_gfx_imgs[-in.scratch].cursor_x;
    wp->cursor_y = qbrt_gfx_imgs[-in.scratch].cursor_y;
}

void qbrt_gfx_input_end(int newline) {
    if (newline)
        qbrt_gfx_page_print("", 0, 1);
    qbrt_gfx_wp()->cursor_show = in.cursor_show;
    in.active = 0;
    qbrt_freeimage(in.saved, 1);
    qbrt_freeimage(in.scratch, 1);
    if (!in.autodisplay)
        qbrt_gfx_autodisplay_off();
}

int qbrt_gfx_input_box(const qbrt_img *im, int32_t box[4]) {
    if (!in.active || im->text || im != &qbrt_gfx_imgs[-in.dest])
        return 0;
    box[2] = qbrt_gfx_fontwidth(im->font);
    box[3] = qbrt_gfx_fontheight(im->font);
    box[0] = (im->cursor_x - 1) * box[2];
    box[1] = (im->cursor_y - 1) * box[3];
    return 1;
}
