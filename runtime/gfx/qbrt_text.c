/*
 * Text on pages and images: PRINT's cursor, character cells of text images,
 * glyphs on graphics images, scrolling, LOCATE, CSRLIN, POS, VIEW PRINT, the
 * CLS methods, and the cursor TAB and SPC read.
 *
 * Port of QB64-PE 4.5.0 internal/c/libqb.cpp: printchr (built-in fonts),
 * newline, makefit, tab, qbs_print (all but the console), qbg_sub_locate,
 * func_csrlin, func_pos, qbg_sub_view_print, sub_cls, selectfont and the text
 * part of imgframe. A text image keeps libqb's layout: a character byte and an
 * attribute byte per cell ((colour & 15) + background * 16 + (colour & 16) * 8),
 * rows top to bottom. The console image has cells too, which PRINT, LOCATE and
 * CLS never touch: on the console they write escape sequences and text to the
 * stream (conformance/gfx_locate_console, print_csrlin_pos).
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
#include "../platform.h"

#include <stdio.h>
#include <stdlib.h>
#include <string.h>

/* width8050switch: until the first SCREEN (other than a lone SCREEN 0) or
 * WIDTH, a LOCATE past the last row switches the text screen to 80 by 50 */
static int width8050switch = 1;

void qbrt_gfx_width8050_off(void) {
    width8050switch = 0;
}

void qbrt_gfx_text_home(qbrt_img *im) {
    im->cursor_x = 1;
    im->cursor_y = 1;
    im->top_row = 1;
    im->bottom_row = (im->text ? im->height : im->height / qbrt_gfx_fontheight(im->font)) - 1;
    if (im->bottom_row <= 0)
        im->bottom_row = 1;
}

void qbrt_gfx_selectfont(qbrt_img *im, uint32_t font) {
    im->font = font;
    qbrt_gfx_text_home(im);
}

void qbrt_gfx_cells_blank(qbrt_img *im) {
    size_t i, n = (size_t)im->width * (size_t)im->height;
    for (i = 0; i < n; i++) {
        im->cells[2 * i] = 32;
        im->cells[2 * i + 1] = 7;
    }
}

/* columns and rows of character cells */
static int32_t cols(const qbrt_img *im) {
    return im->text ? im->width : im->width / qbrt_gfx_fontwidth(im->font);
}

static int32_t rows(const qbrt_img *im) {
    return im->text ? im->height : im->height / qbrt_gfx_fontheight(im->font);
}

static void fill_cells(qbrt_img *im, int32_t first_row, int32_t nrows, uint8_t attr) {
    size_t i, start = (size_t)first_row * (size_t)im->width, n = (size_t)nrows * (size_t)im->width;
    for (i = start; i < start + n; i++) {
        im->cells[2 * i] = 32;
        im->cells[2 * i + 1] = attr;
    }
}

/* rows y0 to y0 + n - 1 of pixels, unblended (memset and fast_boxfill with
 * alpha off), kept inside the image */
static void fill_pixel_rows(qbrt_img *im, int32_t y0, int32_t n, uint32_t col) {
    size_t i, start, count;
    if (y0 < 0) {
        n += y0;
        y0 = 0;
    }
    if (y0 + n > im->height)
        n = im->height - y0;
    if (n <= 0)
        return;
    start = (size_t)y0 * (size_t)im->width;
    count = (size_t)n * (size_t)im->width;
    if (im->px8) {
        memset(im->px8 + start, (int)(uint8_t)col, count);
    } else {
        for (i = 0; i < count; i++)
            im->px[start + i] = col;
    }
}

static uint8_t text_attr(const qbrt_img *im, uint32_t bg) {
    return (uint8_t)((im->color & 0xF) + (bg & 7) * 16 + (im->color & 16) * 8);
}

/* newline: the cursor to the start of the next row, scrolling the VIEW PRINT
 * rows up one row past the bottom one */
static void newline(qbrt_img *wp) {
    wp->cursor_y++;
    wp->cursor_x = 1;
    if (wp->cursor_y <= wp->bottom_row)
        return;
    if (wp->text) {
        size_t rowb = (size_t)wp->width * 2;
        memmove(wp->cells + (size_t)(wp->top_row - 1) * rowb, wp->cells + (size_t)wp->top_row * rowb,
                (size_t)(wp->bottom_row - wp->top_row) * rowb);
        fill_cells(wp, wp->bottom_row - 1, 1, text_attr(wp, wp->background_color));
    } else {
        int32_t fh = qbrt_gfx_fontheight(wp->font);
        size_t bpp = wp->px8 ? 1 : 4, rowb = (size_t)wp->width * (size_t)fh * bpp;
        uint8_t *base = wp->px8 ? wp->px8 : (uint8_t *)wp->px;
        size_t total = (size_t)wp->width * (size_t)wp->height * bpp;
        size_t dst = (size_t)(wp->top_row - 1) * rowb, src = (size_t)wp->top_row * rowb;
        size_t n = (size_t)(wp->bottom_row - wp->top_row) * rowb;
        /* libqb moves whole font rows; an image whose height is not a multiple of
         * the font height loses nothing here, as the rows moved lie inside it */
        if (src + n <= total)
            memmove(base + dst, base + src, n);
        fill_pixel_rows(wp, (wp->bottom_row - 1) * fh, fh, wp->background_color);
    }
    wp->cursor_y = wp->bottom_row;
}

/* printchr with the built-in fonts: a cell of a text image, or the glyph
 * through pset (blended on a 32-bit image unless _DONTBLEND) at the cursor */
static void printchr(qbrt_img *wp, int ch) {
    int32_t x, y, h, x2, y2;
    const uint8_t *glyph;
    uint32_t color = wp->color, background_color = wp->background_color;
    int64_t total;
    if (wp->text) {
        int64_t i = ((int64_t)(wp->cursor_y - 1) * wp->width + wp->cursor_x - 1) * 2;
        if (i >= 0 && i + 1 < (int64_t)wp->width * wp->height * 2) {
            wp->cells[i] = (uint8_t)ch;
            wp->cells[i + 1] = (uint8_t)((color & 0xF) + background_color * 16 + (color & 16) * 8);
        }
        return;
    }
    x = qbrt_gfx_fontwidth(wp->font) * (wp->cursor_x - 1);
    y = (wp->cursor_y - 1) * qbrt_gfx_fontheight(wp->font);
    h = qbrt_gfx_fontheight(wp->font);
    if (wp->font == 8)
        glyph = qbrt_font8[ch];
    else if (wp->font == 14)
        glyph = qbrt_font16[ch] + 1;
    else
        glyph = qbrt_font16[ch];
    total = (int64_t)wp->width * wp->height;
    for (y2 = 0; y2 < h; y2++) {
        for (x2 = 0; x2 < 8; x2++) {
            int on = (glyph[y2] >> (7 - x2)) & 1;
            /* pset() writes at y * width + x without clipping */
            int64_t at = (int64_t)(y + y2) * wp->width + x + x2;
            if (at < 0 || at >= total)
                continue;
            switch (wp->print_mode) {
            case 3: qbrt_gfx_pset(wp, x + x2, y + y2, on ? color : background_color); break;
            case 1:
                if (on)
                    qbrt_gfx_pset(wp, x + x2, y + y2, color);
                break;
            case 2:
                if (!on)
                    qbrt_gfx_pset(wp, x + x2, y + y2, background_color);
                break;
            default: break;
            }
        }
    }
}

void qbrt_gfx_page_makefit(int32_t len) {
    qbrt_img *wp = qbrt_gfx_wp();
    if (wp->holding_cursor || wp->cursor_x == 1)
        return;
    if (wp->text) {
        if ((int64_t)wp->cursor_x + len - 1 > wp->width)
            newline(wp);
    } else {
        int64_t fw = qbrt_gfx_fontwidth(wp->font);
        if (fw * (wp->cursor_x - 1) + fw * len > wp->width)
            newline(wp);
    }
}

void qbrt_gfx_page_print(const char *s, int32_t len, int finish) {
    qbrt_img *wp = qbrt_gfx_wp();
    int32_t i, entered_new_line = 0, ncols;
    int controls = !qbrt_controlchr();
    if (wp->holding_cursor) {
        if (len) {
            wp->holding_cursor = 0;
            newline(wp);
        } else if (finish) {
            wp->holding_cursor = 0;
        }
    }
    for (i = 0; i < len; i++) {
        int ch = (unsigned char)s[i];
        entered_new_line = 0;
        ncols = cols(wp);
        if (controls) {
            switch (ch) {
            case 28: /* the cursor right, wrapping, unless at the end of the last row */
                if (wp->cursor_y >= wp->bottom_row && wp->cursor_x >= ncols)
                    continue;
                wp->cursor_x++;
                if (wp->cursor_x > ncols) {
                    wp->cursor_y++;
                    wp->cursor_x = 1;
                }
                continue;
            case 29: /* the cursor left, wrapping */
                if ((wp->cursor_y == wp->top_row || wp->cursor_y > wp->bottom_row) && wp->cursor_x == 1)
                    continue;
                wp->cursor_x--;
                if (wp->cursor_x < 1) {
                    wp->cursor_y--;
                    wp->cursor_x = ncols;
                }
                continue;
            case 30: /* up a row inside VIEW PRINT */
                if (wp->cursor_y > wp->top_row && wp->cursor_y <= wp->bottom_row)
                    wp->cursor_y--;
                continue;
            case 31: /* down a row inside VIEW PRINT */
                if (wp->cursor_y >= wp->top_row && wp->cursor_y < wp->bottom_row)
                    wp->cursor_y++;
                continue;
            case 12: /* form feed: CLS */
                qbrt_gfx_page_cls(0, 0, 0);
                continue;
            case 11: /* the top left of VIEW PRINT */
                wp->cursor_x = 1;
                wp->cursor_y = wp->top_row;
                continue;
            case 9: /* spaces up to the column after the next multiple of 8 */
                if (wp->cursor_x % 8)
                    i--;
                ch = 32;
                break;
            case 7: /* sub_beep: BEEP is not implemented, and nothing is printed */
                continue;
            case 10:
            case 13: newline(wp); continue;
            default: break;
            }
        }
        printchr(wp, ch);
        wp->cursor_x++;
        if (!wp->text) {
            int32_t fw = qbrt_gfx_fontwidth(wp->font);
            if (fw * (wp->cursor_x - 1) > wp->width - fw) {
                if (!finish && i == len - 1) {
                    wp->cursor_x = wp->width / fw;
                    wp->holding_cursor = 1;
                    continue;
                }
                newline(wp);
                entered_new_line = 1;
            }
        } else if (wp->cursor_x > wp->width) {
            if (!finish && i == len - 1) {
                wp->cursor_x--;
                wp->holding_cursor = 1;
                continue;
            }
            newline(wp);
            entered_new_line = 1;
        }
    }
    if (finish && !entered_new_line)
        newline(wp);
}

void qbrt_gfx_page_tab(void) {
    qbrt_img *wp = qbrt_gfx_wp();
    int32_t w;
    if (wp->holding_cursor) {
        newline(wp);
        wp->holding_cursor = 0;
        return;
    }
    w = cols(wp);
    qbrt_gfx_page_print(" ", 1, 0);
    while (wp->cursor_x != 1 && (((wp->cursor_x - 1) % 14) || wp->cursor_x > w - 13) && wp->cursor_x < w)
        qbrt_gfx_page_print(" ", 1, 0);
}

void qbrt_gfx_page_cls(int32_t method, uint32_t bg, int32_t passed) {
    qbrt_img *wp = qbrt_gfx_wp();
    uint8_t attr = 0;
    if (passed & 2) {
        uint32_t mask = wp->text ? 0xFFFFu : wp->mask;
        if (!wp->px && bg > mask) {
            qbrt_error(5);
            return;
        }
    } else {
        bg = wp->background_color;
    }
    if ((passed & 1) && (method < 0 || method > 2)) {
        qbrt_error(5);
        return;
    }
    wp->cursor_y = wp->top_row;
    wp->cursor_x = 1;
    wp->draw_ta = 0.0;
    wp->draw_scale = 1.0;
    if (wp->text) {
        attr = text_attr(wp, bg);
        if (!(passed & 1)) {
            fill_cells(wp, wp->top_row - 1, wp->bottom_row - wp->top_row + 1, attr);
            fill_cells(wp, wp->height - 1, 1, attr);
        } else if (method == 0) {
            fill_cells(wp, 0, wp->height, attr);
        } else if (method == 2) {
            fill_cells(wp, wp->top_row - 1, wp->bottom_row - wp->top_row + 1, attr);
        }
        return;
    }
    if ((passed & 1) && method == 2) {
        int32_t fh = qbrt_gfx_fontheight(wp->font);
        fill_pixel_rows(wp, fh * (wp->top_row - 1), fh * (wp->bottom_row - wp->top_row + 1), bg);
        return;
    }
    /* no method, 0 and 1: the whole image, or with a VIEW or WINDOW (no
     * method and 1) the window's rectangle, which the viewport clips; the
     * graphics cursor goes to the centre of the viewport
     * (conformance/gfx_cls_image, gfx_cls_image_method, gfx_view_cls) */
    if (wp->clipping_or_scaling && (!(passed & 1) || method == 1)) {
        uint8_t alpha_disabled = wp->alpha_disabled;
        wp->alpha_disabled = 1;
        qbrt_gfx_boxfill(wp, wp->window_x1, wp->window_y1, wp->window_x2, wp->window_y2, bg);
        wp->alpha_disabled = alpha_disabled;
    } else {
        fill_pixel_rows(wp, 0, wp->height, bg);
    }
    if (wp->clipping_or_scaling == 2) {
        wp->x = (float)(wp->view_x2 - wp->view_x1 + 1) / wp->scaling_x / 2.0f + wp->scaling_offset_x;
        wp->y = (float)(wp->view_y2 - wp->view_y1 + 1) / wp->scaling_y / 2.0f + wp->scaling_offset_y;
    } else {
        wp->x = (float)(wp->view_x2 - wp->view_x1 + 1) / 2.0f;
        wp->y = (float)(wp->view_y2 - wp->view_y1 + 1) / 2.0f;
    }
}

void qbrt_locate(int32_t row, int32_t column, int32_t cursor, int32_t start, int32_t stop, int32_t passed) {
    qbrt_img *wp;
    int32_t h, w;
    if (qbrt_new_error)
        return;
    qbrt_gfx_init();
    wp = qbrt_gfx_wp();
    if (wp->console) {
        /* qbg_sub_locate (not Windows): only a row and a column together move
         * the cursor, unchecked; cursor, start and stop are ignored
         * (conformance/gfx_locate_console) */
        if ((passed & 3) == 3) {
            char seq[32];
            int n = snprintf(seq, sizeof seq, "\033[%ld;%ldH", (long)row, (long)column);
            qbrt_plat_console_write(seq, (size_t)n);
        }
        return;
    }
    h = rows(wp);
    w = cols(wp);
    if (passed & 1) {
        if (row < wp->top_row) {
            qbrt_error(5);
            return;
        }
        if (row != h && row > wp->bottom_row) {
            if (width8050switch && row <= 50) {
                qbrt_unimplemented("LOCATE past the last row before any SCREEN or WIDTH (the switch to WIDTH 80, 50)");
                return;
            }
            width8050switch = 0;
            qbrt_error(5);
            return;
        }
    }
    if (((passed & 2) && (column < 1 || column > w)) || ((passed & 4) && (cursor < 0 || cursor > 1)) ||
        ((passed & 8) && (start < 0 || start > 31)) || ((passed & 16) && (stop < 0 || stop > 31))) {
        qbrt_error(5);
        return;
    }
    if (passed & 1) {
        wp->cursor_y = row;
        wp->holding_cursor = 0;
    }
    if (passed & 2) {
        wp->cursor_x = column;
        wp->holding_cursor = 0;
    }
    if (!(passed & 3) && wp->holding_cursor)
        wp->holding_cursor = 2;
    if (passed & 4)
        wp->cursor_show = (uint8_t)(cursor != 0);
    if (passed & 8)
        wp->cursor_first = (uint8_t)start;
    if (passed & 16)
        wp->cursor_last = (uint8_t)stop;
    if (passed & (4 | 8 | 16))
        qbrt_gfx_link_cursor(wp, passed);
}

int32_t qbrt_gfx_text_cursor(const char *what, int32_t *column, int32_t *width) {
    const qbrt_img *wp;
    qbrt_gfx_init();
    wp = qbrt_gfx_wp();
    *width = cols(wp);
    if (*width < 1) {
        /* libqb divides by the width in characters: an image narrower than one
         * character stops qb64pe with a division by zero */
        char msg[80];
        snprintf(msg, sizeof msg, "%s on an image narrower than one character", what);
        qbrt_unimplemented(msg);
        return -1;
    }
    /* func_tab and func_spc read cursor_x itself, a held cursor included; on the
     * console (not Windows) it stays at column 1 (conformance/print_tab) */
    *column = wp->cursor_x;
    return 0;
}

/* func_csrlin, func_pos: on the console (not Windows) the cursor stays at
 * column 1, and only VIEW PRINT moves its row (conformance/print_csrlin_pos,
 * console_view_print) */
int32_t qbrt_csrlin(void) {
    const qbrt_img *wp;
    qbrt_gfx_init();
    wp = qbrt_gfx_wp();
    if (wp->holding_cursor)
        return wp->cursor_y >= wp->bottom_row ? wp->bottom_row : wp->cursor_y + 1;
    return wp->cursor_y;
}

int32_t qbrt_pos(int32_t ignore) {
    const qbrt_img *wp;
    (void)ignore;
    qbrt_gfx_init();
    wp = qbrt_gfx_wp();
    return wp->holding_cursor ? 1 : wp->cursor_x;
}

/* func_screen: the character code (or attribute) at row y, column x of the
 * read page. A text image answers from its cells; a graphics image matches the
 * glyph at that cell against the 8x8, 8x14 and 8x16 fonts, as libqb does
 * (conformance/screen_fn_*). */
uint32_t qbrt_screen_fn(int32_t y, int32_t x, int32_t returncol, int32_t passed) {
    const qbrt_img *rp;
    uint8_t chr[16 * 8];
    uint32_t firstcol = 0;
    int32_t fw, fh, cx, cy, i, n, any = 0, x3, y3;
    if (qbrt_new_error)
        return 0;
    qbrt_gfx_init();
    rp = qbrt_gfx_rp();
    if (!passed)
        returncol = 0;
    if (rp->text) {
        if (y < 1 || y > rp->height || x < 1 || x > rp->width) {
            qbrt_error(5);
            return 0;
        }
        return rp->cells[((int64_t)(y - 1) * rp->width + x - 1) * 2 + (returncol ? 1 : 0)];
    }
    if (rp->font != 8 && rp->font != 14 && rp->font != 16) {
        qbrt_error(5);
        return 0;
    }
    fw = qbrt_gfx_fontwidth(rp->font);
    fh = qbrt_gfx_fontheight(rp->font);
    cx = rp->width / fw;
    cy = rp->height / fh;
    if (y < 1 || y > cy || x < 1 || x > cx) {
        qbrt_error(5);
        return 0;
    }
    n = 0;
    y3 = (y - 1) * fh;
    for (i = 0; i < fh; i++, y3++) {
        x3 = (x - 1) * fw;
        for (int32_t j = 0; j < fw; j++, x3++) {
            int64_t at = (int64_t)y3 * rp->width + x3;
            uint32_t col = rp->px8 ? (uint32_t)(rp->px8[at] & rp->mask) : rp->px[at];
            if (col) {
                if (!any) {
                    any = 1;
                    firstcol = col;
                }
                col = 255;
            }
            chr[n++] = (uint8_t)col;
        }
    }
    if (!any)
        return returncol ? 1 : 32;
    for (i = 0; i <= 255; i++) {
        const uint8_t *glyph = rp->font == 8 ? qbrt_font8[i] : rp->font == 14 ? qbrt_font16[i] + 1 : qbrt_font16[i];
        int ok = 1;
        for (int32_t r = 0; ok && r < fh; r++)
            for (int32_t c = 0; c < 8; c++)
                if (chr[r * 8 + c] != (((glyph[r] >> (7 - c)) & 1) ? 255 : 0)) {
                    ok = 0;
                    break;
                }
        if (ok)
            return returncol ? firstcol : (uint32_t)i;
    }
    return returncol ? 0 : 32;
}

/* The screen part of sub_end (libqb.cpp), steps 1 to 4 and 6: the display
 * page becomes the destination, VIEW PRINT is its last row, a PRINT clears the
 * row (it scrolls the one-row view) and the prompt is printed without a
 * newline, then automatic display is on. Returns 0, doing nothing, when the
 * program has no shown window (a $CONSOLE:ONLY program, $SCREENHIDE). */
int qbrt_gfx_end_prompt(void) {
    static const char msg[] = "Press any key to continue";
    int32_t y;
    if (!qbrt_gfx_screen_shown())
        return 0;
    qbrt_dest(qbrt_display_get());
    y = rows(qbrt_gfx_wp());
    qbrt_view_print(y, y, 3);
    qbrt_print_raw(qbrt_str_lit("", 0), 1);
    qbrt_print_raw(qbrt_str_lit(msg, (int32_t)sizeof msg - 1), 0);
    qbrt_autodisplay();
    /* qb64pe's window exists from the start and takes the key; a window
     * backend opens its own at the first frame, which a program that ends
     * before its first timed call has not shown yet (ADR-1655) */
    {
        const uint32_t *px;
        int w, h, autodisp;
        if (qbrt_gfx_window_page(&px, &w, &h, &autodisp)) {
            qbrt_gfx_window_settle();
            qbrt_plat_present_window(px, w, h);
        }
    }
    return 1;
}

/* libqb's glyph tables as flat arrays of 0 and 1 (charset8x8[256][8][8] and
 * charset8x16[256][16][8]), read idx entries past the start of a glyph (a
 * font 14 glyph starts one row into the 8x16 one). sub__putimage reads a
 * 40-column font's glyph at 16 entries a row, so idx can pass the glyph's end,
 * into the next glyphs; past the table it reads 0 (libqb reads whatever
 * follows). */
int qbrt_gfx_glyph_bit(int32_t fontheight, int ch, int64_t idx) {
    const uint8_t *tab;
    int64_t p, total;
    if (fontheight == 8) {
        tab = &qbrt_font8[0][0];
        p = (int64_t)ch * 64 + idx;
        total = 256 * 64;
    } else {
        tab = &qbrt_font16[0][0];
        p = (int64_t)ch * 128 + (fontheight == 14 ? 8 : 0) + idx;
        total = 256 * 128;
    }
    if (p < 0 || p >= total)
        return 0;
    return (tab[p >> 3] >> (7 - (p & 7))) & 1;
}

/* One cell as pixels: glyph pixel column x >> shift of the ch row of font
 * gh (8, 14 or 16 rows), cw by ch pixels at out, rows stride pixels apart. */
static void draw_cell(uint32_t *out, size_t stride, int32_t cw, int32_t ch, int32_t gh, int shift, int chr, uint32_t fg,
                      uint32_t bg) {
    int32_t px, py;
    for (py = 0; py < ch; py++)
        for (px = 0; px < cw; px++)
            out[(size_t)py * stride + (size_t)px] = qbrt_gfx_glyph_bit(gh, chr, (int64_t)py * 8 + (px >> shift)) ? fg : bg;
}

/* The text surface of a text image as pixels (sub__saveimage in
 * parts/video/image/image.cpp): 8 pixels a cell across, the font's height
 * down (16 for any font but 8 and 14), the foreground and background of each
 * cell's attribute through the image's palette, blink ignored. The result is
 * 0xAARRGGBB, malloc'ed, NULL when out of memory. */
uint32_t *qbrt_gfx_text_pixels(const qbrt_img *im, int32_t *w, int32_t *h) {
    const int32_t fw = 8;
    int32_t fh = (im->font == 8 || im->font == 14) ? (int32_t)im->font : 16;
    int32_t cx, cy;
    uint32_t *out;
    *w = fw * im->width;
    *h = fh * im->height;
    out = malloc((size_t)*w * (size_t)*h * 4 + 4);
    if (!out)
        return NULL;
    for (cy = 0; cy < im->height; cy++)
        for (cx = 0; cx < im->width; cx++) {
            const uint8_t *cell = im->cells + ((size_t)cy * (size_t)im->width + (size_t)cx) * 2;
            uint8_t fc = cell[1] & 0x0F;
            uint8_t bc = (uint8_t)(((cell[1] >> 4) & 7) + ((cell[1] >> 7) << 3));
            draw_cell(out + (size_t)cy * (size_t)fh * (size_t)*w + (size_t)cx * (size_t)fw, (size_t)*w, fw, fh, fh, 0, cell[0],
                      im->pal[fc], im->pal[bc]);
        }
    return out;
}

/* The cursor of a text page in the window (display() in libqb.cpp, "draw
 * cursor?"): scan lines from LOCATE's start and stop values, drawn in the
 * cell's foreground. */
static void draw_cursor(uint32_t *out, size_t stride, int32_t cw, int32_t ch, int v1, int v2, uint32_t colour) {
    int32_t y3, x3, size = 0, begin = 0, from_bottom = 0, half_cursor = 0;
    if (v2 == 0) {
        if (v1 != 0)
            return;
        size = 1;
    } else if (v2 < v1) {
        begin = v2;
        size = 255;
    } else if (v1 == v2) {
        if (v1 <= 3)
            begin = v1;
        else
            from_bottom = 1;
        size = 1;
    } else if (v1 >= 3) {
        if (v2 - v1 == 1) {
            from_bottom = 1;
            size = 2;
        } else if (v2 - v1 == 2) {
            from_bottom = 1;
            size = 3;
        } else {
            half_cursor = 1;
        }
    } else if (v1 <= 1) {
        begin = v1;
        size = v2 <= 3 ? v2 - v1 + 1 : 255;
    } else if (v2 == 3) {
        begin = 2;
        size = 2;
    } else if (v2 == 4) {
        from_bottom = 1;
        size = 3;
    } else {
        begin = 2;
        size = 255;
    }
    if (half_cursor) {
        y3 = ch - 1;
        size = ch / 2;
    } else if (from_bottom) {
        y3 = ch - 1;
        if (y3 == 15)
            y3 = 14;
    } else {
        if (begin >= ch)
            return;
        y3 = begin;
        if (size == 255)
            size = ch - begin;
    }
    for (; size > 0; size--) {
        for (x3 = 0; x3 < cw; x3++)
            out[(size_t)y3 * stride + (size_t)x3] = colour;
        y3 += (half_cursor || from_bottom) ? -1 : 1;
    }
}

/* The font a text page is drawn with, and the cell its cursor is in. */
static uint32_t text_font(const qbrt_img *im) {
    return (im->font == 8 || im->font == 9 || im->font == 14 || im->font == 15 || im->font == 17) ? im->font : 16;
}

static void text_cursor_cell(const qbrt_img *im, int32_t *x, int32_t *y) {
    *x = im->cursor_x - 1;
    *y = im->cursor_y - 1;
    if (im->holding_cursor == 2 && *y < im->height - 1) {
        (*y)++;
        *x = 0;
    }
}

int qbrt_gfx_text_cursor_box(const qbrt_img *im, int32_t box[4]) {
    int32_t x, y, cw, ch;
    if (!im->cursor_show)
        return 0;
    cw = qbrt_gfx_fontwidth(text_font(im));
    ch = qbrt_gfx_fontheight(text_font(im));
    text_cursor_cell(im, &x, &y);
    box[0] = x * cw;
    box[1] = y * ch;
    box[2] = cw;
    box[3] = ch;
    return 1;
}

/* What the window shows of a text page (display() in libqb.cpp, the text
 * branch): cells of the font's size (8 wide, or 16 for the 40-column fonts 9,
 * 15 and 17, whose glyph pixels are doubled), the foreground and background 3
 * bits of each attribute through the page's palette, a set attribute bit 7
 * showing the background colour as foreground while the flash is on, and the
 * cursor while its half of the blink is on. libqb ticks a frame counter about
 * 32 times a second and tests its bit 3 for both: 250 ms on, 250 ms off, off
 * first. The picture is kept until the cells, the palette, the cursor or the
 * phases change; the pointer is valid until the next call. */
const uint32_t *qbrt_gfx_text_window(const qbrt_img *im, int32_t *w, int32_t *h) {
    static uint32_t *buf, *key_pal;
    static uint8_t *key_cells;
    static size_t buf_cap, cells_cap;
    static int32_t key[9] = {-1};
    int32_t cur[9], cw, ch, gh, shift, cx, cy, cursor_x, cursor_y;
    int phase = (int)((qbrt_gfx_ticks_ms() * 32u / 1000u) & 8u) ? 1 : 0;
    size_t ncell = (size_t)im->width * (size_t)im->height, need;
    uint32_t *out;
    uint32_t pal_now[256], f;
    f = text_font(im);
    cw = qbrt_gfx_fontwidth(f);
    ch = qbrt_gfx_fontheight(f);
    shift = cw == 16 ? 1 : 0;
    gh = ch;
    *w = cw * im->width;
    *h = ch * im->height;
    text_cursor_cell(im, &cursor_x, &cursor_y);
    cur[0] = im->width;
    cur[1] = im->height;
    cur[2] = (int32_t)im->font;
    cur[3] = phase;
    cur[4] = im->cursor_show && phase;
    cur[5] = cursor_x;
    cur[6] = cursor_y;
    cur[7] = im->cursor_first;
    cur[8] = im->cursor_last;
    memcpy(pal_now, im->pal, sizeof pal_now);
    if (buf && key_cells && key_pal && !memcmp(key, cur, sizeof cur) && !memcmp(key_cells, im->cells, ncell * 2) &&
        !memcmp(key_pal, pal_now, sizeof pal_now))
        return buf;
    need = (size_t)*w * (size_t)*h;
    if (need > buf_cap) {
        free(buf);
        buf = malloc(need * 4);
        buf_cap = buf ? need : 0;
    }
    if (ncell * 2 > cells_cap) {
        free(key_cells);
        key_cells = malloc(ncell * 2);
        cells_cap = key_cells ? ncell * 2 : 0;
    }
    if (!key_pal)
        key_pal = malloc(sizeof pal_now);
    if (!buf || !key_cells || !key_pal)
        return NULL;
    out = buf;
    for (cy = 0; cy < im->height; cy++)
        for (cx = 0; cx < im->width; cx++) {
            const uint8_t *cell = im->cells + ((size_t)cy * (size_t)im->width + (size_t)cx) * 2;
            int fc = cell[1] & 0x0F, bc = (cell[1] >> 4) & 7;
            uint32_t *at = out + (size_t)cy * (size_t)ch * (size_t)*w + (size_t)cx * (size_t)cw;
            if ((cell[1] >> 7) && phase)
                fc = bc;
            draw_cell(at, (size_t)*w, cw, ch, gh, shift, cell[0], im->pal[fc], im->pal[bc]);
            if (cur[4] && cx == cursor_x && cy == cursor_y)
                draw_cursor(at, (size_t)*w, cw, ch, im->cursor_first, im->cursor_last, im->pal[cell[1] & 0x0F]);
        }
    memcpy(key, cur, sizeof key);
    memcpy(key_cells, im->cells, ncell * 2);
    memcpy(key_pal, pal_now, sizeof pal_now);
    return buf;
}

void qbrt_view_print(int32_t top, int32_t bottom, int32_t passed) {
    qbrt_img *wp;
    int32_t maxrows;
    if (qbrt_new_error)
        return;
    qbrt_gfx_init();
    wp = qbrt_gfx_wp();
    maxrows = wp->text ? wp->height : wp->height / qbrt_gfx_fontheight(wp->font);
    if (!passed) {
        wp->top_row = 1;
        wp->bottom_row = maxrows;
        wp->cursor_y = 1;
        wp->cursor_x = 1;
        wp->holding_cursor = 0;
        return;
    }
    if (top <= 0 || top > maxrows || bottom < top || bottom > maxrows) {
        qbrt_error(5);
        return;
    }
    wp->top_row = top;
    wp->bottom_row = bottom;
    wp->cursor_y = top;
    wp->cursor_x = 1;
    wp->holding_cursor = 0;
}
