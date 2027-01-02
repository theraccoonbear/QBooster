/*
 * Image store and handles, blend tables, COLOR/_PRINTMODE/_FONT state and
 * the colour functions.
 *
 * Port of the corresponding parts of QB64-PE 4.5.0 internal/c/libqb.cpp:
 * newimg/freeimg, imgframe/imgnew, validatepage, init_blend,
 * func__newimage, sub__freeimage, func__copyimage, sub__dest/sub__source,
 * func__width/func__height, sub__blend/sub__dontblend/func__blend,
 * qbg_sub_color, sub__printmode, sub__font/func__font, matchcol,
 * func__rgb/func__rgba, the custom-screen path of qbg_screen, sub__display,
 * sub__autodisplay/func__autodisplay.
 *
 * Startup state of a $CONSOLE:ONLY program (conformance/pending/gfx_image):
 * indexes 0 and 1 are reserved, SCREEN 0 pages 0-7 are text images 2-9
 * (the display page is 2), and the console is image 10, which is also the
 * initial _DEST and _SOURCE. New images take a freed index, most recently
 * freed first, else the next unused one. A $CONSOLE (windowed) program
 * starts with _DEST and _SOURCE on page 0 instead (conformance/win_*.bas).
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

qbrt_img *qbrt_gfx_imgs;
int32_t qbrt_gfx_write_index, qbrt_gfx_read_index, qbrt_gfx_display_index;
uint8_t *qbrt_gfx_cblend;
uint8_t *qbrt_gfx_ablend;

static int32_t nimg, nextimg;
static int32_t *freed;
static int32_t nfreed, freed_cap;
static int32_t *page;
static int32_t pages;
static int32_t console_index;
static int initialised;
static int windowed, screen_hide, keep_page0, no_console;
static int autodisplay = 1;

/* The first 16 entries of file_qb64_pal (palette_256), with alpha set. */
static const uint32_t palette16[16] = {
    0xFF000000u, 0xFF0000AAu, 0xFF00AA00u, 0xFF00AAAAu, 0xFFAA0000u, 0xFFAA00AAu, 0xFFAA5500u, 0xFFAAAAAAu,
    0xFF555555u, 0xFF5555FFu, 0xFF55FF55u, 0xFF55FFFFu, 0xFFFF5555u, 0xFFFF55FFu, 0xFFFFFF55u, 0xFFFFFFFFu,
};

uint32_t qbrt_gfx_palette_256[256];
uint32_t qbrt_gfx_palette_64[64];

/* libqb's startup: palette_256 and palette_64 from the byte tables, which hold
 * each entry little-endian, with the alpha set. */
void qbrt_gfx_palettes_init(void) {
    static int done;
    int n;
    if (done)
        return;
    done = 1;
    for (n = 0; n < 256; n++) {
        const uint8_t *b = qbrt_file_qb64_pal + 4 * n;
        qbrt_gfx_palette_256[n] = ((uint32_t)b[0] | (uint32_t)b[1] << 8 | (uint32_t)b[2] << 16 | (uint32_t)b[3] << 24) | 0xFF000000u;
    }
    for (n = 0; n < 64; n++) {
        const uint8_t *b = qbrt_file_qb64ega_pal + 4 * n;
        qbrt_gfx_palette_64[n] = ((uint32_t)b[0] | (uint32_t)b[1] << 8 | (uint32_t)b[2] << 16 | (uint32_t)b[3] << 24) | 0xFF000000u;
    }
}

/* restorepalette: the palette a mode starts with (and PALETTE with no
 * arguments restores). */
void qbrt_gfx_restorepalette(qbrt_img *im) {
    uint32_t *pal = im->pal;
    static const int ega16[16] = {0, 1, 2, 3, 4, 5, 20, 7, 56, 57, 58, 59, 60, 61, 62, 63};
    int n;
    qbrt_gfx_palettes_init();
    switch (im->compatible_mode) {
    case 1:
        pal[0] = qbrt_gfx_palette_256[0];
        pal[1] = qbrt_gfx_palette_256[3];
        pal[2] = qbrt_gfx_palette_256[5];
        pal[3] = qbrt_gfx_palette_256[7];
        return;
    case 2:
    case 11:
        pal[0] = 0;
        pal[1] = 0xFFFFFF;
        return;
    case 9:
        for (n = 0; n < 16; n++)
            pal[n] = qbrt_gfx_palette_64[ega16[n]];
        return;
    case 10:
        pal[4] = 0;
        pal[5] = 4;
        pal[6] = 6;
        pal[7] = 8;
        return;
    case 13:
    case 256:
        memcpy(pal, qbrt_gfx_palette_256, 1024);
        return;
    default:
        memcpy(pal, qbrt_gfx_palette_256, 64);
    }
}

/* qbrt_plat_time_ns of the browser and libretro backends shows the display
 * page (auto_display), which asks for this clock again to pick a phase: the
 * nested ask gets the last time read. */
static uint64_t plat_ticks_ms(void) {
    static int busy;
    static uint64_t last;
    if (busy)
        return last;
    busy = 1;
    last = qbrt_plat_time_ns() / 1000000u;
    busy = 0;
    return last;
}

uint64_t (*qbrt_gfx_ticks_ms)(void) = plat_ticks_ms;

const uint32_t *qbrt_gfx_display_pixels(qbrt_img *im) {
    size_t n = (size_t)im->width * (size_t)im->height, i;
    if (im->compatible_mode == 10) {
        /* the display thread rewrites entries 0-3 of a SCREEN 10 page on each
         * frame from entries 4-7 (indexes 0-8 into pal_mode10), in the
         * phase of the clock's bit 9 (every half second the 9 grey levels
         * swap, libqb's blink) */
        static const uint32_t pal_mode10[2][9] = {
            {0, 0, 0, 0x808080, 0x808080, 0x808080, 0xFFFFFF, 0xFFFFFF, 0xFFFFFF},
            {0, 0x808080, 0xFFFFFF, 0, 0x808080, 0xFFFFFF, 0, 0x808080, 0xFFFFFF},
        };
        int phase = (qbrt_gfx_ticks_ms() & 512u) ? 1 : 0, k;
        for (k = 0; k < 4; k++)
            im->pal[k] = pal_mode10[phase][im->pal[k + 4] % 9];
    }
    if (!im->conv) {
        im->conv = malloc(n * 4);
        if (!im->conv)
            return NULL;
    }
    for (i = 0; i < n; i++)
        im->conv[i] = im->pal[im->px8[i]] | 0xFF000000u;
    return im->conv;
}

/* Out of memory raises error 7 and returns NULL, leaving p allocated: qbrt_error()
 * returns, so every caller checks for NULL and unwinds without using it. */
static void *xrealloc(void *p, size_t n) {
    void *q = realloc(p, n ? n : 1);
    if (!q)
        qbrt_error(7);
    return q;
}

/* Allocation during qbrt_gfx_init, where there is nothing to unwind to: a
 * critical error, as in qbrt_string.c. */
static void *init_alloc(size_t n) {
    void *q = malloc(n);
    if (!q)
        abort();
    return q;
}

/* A free slot in the image table, or -1 with error 7 pending. */
int32_t qbrt_gfx_newimg(void) {
    int32_t i;
    if (nfreed > 0) {
        i = freed[--nfreed];
    } else {
        if (nextimg >= nimg) {
            int32_t grow = nimg ? nimg : 64;
            qbrt_img *t = xrealloc(qbrt_gfx_imgs, (size_t)(nimg + grow) * sizeof *qbrt_gfx_imgs);
            if (!t)
                return -1;
            qbrt_gfx_imgs = t;
            memset(qbrt_gfx_imgs + nimg, 0, (size_t)grow * sizeof *qbrt_gfx_imgs);
            nimg += grow;
        }
        i = nextimg++;
    }
    memset(&qbrt_gfx_imgs[i], 0, sizeof qbrt_gfx_imgs[i]);
    qbrt_gfx_imgs[i].valid = 1;
    qbrt_gfx_imgs[i].draw_scale = 1.0;
    return i;
}

void qbrt_gfx_freeimg(int32_t i) {
    qbrt_img *im = &qbrt_gfx_imgs[i];
    if (im->lock_id)
        qbrt_mem_lock_free(im->lock);
    free(im->px);
    free(im->px8);
    free(im->conv);
    free(im->cells);
    memset(im, 0, sizeof *im);
    if (nfreed >= freed_cap) {
        int32_t cap = freed_cap ? freed_cap * 2 : 64;
        int32_t *t = xrealloc(freed, (size_t)cap * sizeof *freed);
        if (!t)
            return; /* the slot is not reused */
        freed = t;
        freed_cap = cap;
    }
    freed[nfreed++] = i;
}

/* init_blend: cblend[a][src][dst] and ablend[a1][a2], computed with the
 * same float/double mix as libqb. */
static int init_blend(void) {
    uint8_t *cp;
    int32_t i, x2, x3, i2;
    float f, f2, f3;
    qbrt_gfx_cblend = xrealloc(NULL, 16777216);
    if (!qbrt_gfx_cblend)
        return 0;
    cp = qbrt_gfx_cblend;
    for (i = 0; i < 256; i++) {
        for (x2 = 0; x2 < 256; x2++) {
            for (x3 = 0; x3 < 256; x3++) {
                f = (float)i;
                f2 = (float)x2;
                f3 = (float)x3;
                f /= 255.0;
                *cp++ = (uint8_t)qbrt_qbr_float_to_long((float)((f * f2) + ((1.0 - f) * f3)));
            }
        }
    }
    qbrt_gfx_ablend = xrealloc(NULL, 65536);
    if (!qbrt_gfx_ablend) {
        free(qbrt_gfx_cblend);
        qbrt_gfx_cblend = NULL;
        return 0;
    }
    cp = qbrt_gfx_ablend;
    for (i = 0; i < 256; i++) {
        for (i2 = 0; i2 < 256; i2++) {
            f = (float)i;
            f2 = (float)i2;
            f /= 255.0;
            f2 /= 255.0;
            f = 1.0f - f;
            f2 = 1.0f - f2;
            f3 = f * f2;
            *cp++ = (uint8_t)qbrt_qbr_float_to_long((float)((1.0 - f3) * 255.0));
        }
    }
    return 1;
}

/* imgnew(w, h, 0): a text surface of w by h character cells, each a blank in
 * attribute 7. -1 if the image table cannot grow, 0 if the cells cannot be
 * allocated. */
static int32_t new_text_image(int32_t w, int32_t h) {
    int32_t i = qbrt_gfx_newimg();
    qbrt_img *im;
    uint8_t *cells;
    if (i < 0)
        return -1;
    cells = malloc((size_t)w * (size_t)h * 2);
    if (!cells) {
        qbrt_gfx_freeimg(i);
        return 0;
    }
    im = &qbrt_gfx_imgs[i];
    im->cells = cells;
    im->width = w;
    im->height = h;
    im->text = 1;
    im->compatible_mode = 0;
    im->font = 16;
    im->color = 7;
    im->draw_color = 7;
    im->print_mode = 3;
    im->transparent_color = -1;
    im->cursor_first = 4;
    im->cursor_last = 4;
    memcpy(im->pal, palette16, sizeof palette16);
    qbrt_gfx_cells_blank(im);
    qbrt_gfx_text_home(im);
    return i;
}

/* imgnew(w, h, 32); 0 if the pixels cannot be allocated. */
static int32_t new_image32(int32_t w, int32_t h) {
    int32_t i;
    uint32_t *px;
    qbrt_img *im;
    if (!qbrt_gfx_cblend && !init_blend())
        return 0;
    i = qbrt_gfx_newimg();
    if (i < 0)
        return 0;
    px = calloc((size_t)w * (size_t)h, 4);
    if (!px) {
        qbrt_gfx_freeimg(i);
        return 0;
    }
    im = &qbrt_gfx_imgs[i];
    im->px = px;
    im->width = w;
    im->height = h;
    im->compatible_mode = 32;
    im->font = 16;
    im->color = 0xFFFFFFFFu;
    im->background_color = 0xFF000000u;
    im->draw_color = im->color;
    im->print_mode = 3;
    im->x = (float)((double)w / 2.0);
    im->y = (float)((double)h / 2.0);
    qbrt_gfx_view_init(im);
    qbrt_gfx_text_home(im);
    return i;
}

/* imgnew(w, h, mode) for a palette mode: one byte per pixel, the mode's
 * bit depth (the mask), font, default colour and palette (imgframe). 0 if the
 * pixels cannot be allocated. */
static int32_t new_image8(int32_t w, int32_t h, int32_t mode) {
    int32_t i = qbrt_gfx_newimg();
    qbrt_img *im;
    uint8_t *px;
    if (i < 0)
        return 0;
    px = calloc((size_t)w * (size_t)h, 1);
    if (!px) {
        qbrt_gfx_freeimg(i);
        return 0;
    }
    im = &qbrt_gfx_imgs[i];
    im->px8 = px;
    im->width = w;
    im->height = h;
    im->compatible_mode = mode;
    {
        /* bits per pixel, font and colour per mode (imgframe) */
        static const struct { int32_t mode, bits, font, color; } m[] = {
            {1, 2, 8, 3}, {2, 1, 8, 1}, {7, 4, 8, 15}, {8, 4, 8, 15}, {9, 4, 14, 15}, {10, 2, 14, 3},
            {11, 1, 16, 1}, {12, 4, 16, 15}, {13, 8, 8, 15}, {256, 8, 16, 15},
        };
        size_t k = 0;
        while (m[k].mode != mode)
            k++;
        im->mask = (1u << m[k].bits) - 1;
        im->font = (uint32_t)m[k].font;
        im->color = (uint32_t)m[k].color;
        im->draw_color = im->color;
    }
    im->print_mode = 3;
    im->transparent_color = -1;
    qbrt_gfx_restorepalette(im);
    im->x = (float)((double)w / 2.0);
    im->y = (float)((double)h / 2.0);
    qbrt_gfx_view_init(im);
    qbrt_gfx_text_home(im);
    return i;
}

void qbrt_gfx_init(void) {
    int32_t n;
    if (initialised)
        return;
    initialised = 1;
    nextimg = 2;
    pages = 8;
    page = init_alloc((size_t)pages * sizeof *page);
    for (n = 0; n < pages; n++) {
        page[n] = new_text_image(80, 25);
        if (page[n] <= 0)
            abort();
        qbrt_gfx_imgs[page[n]].screen = 1;
    }
    qbrt_gfx_display_index = page[0];
    if (no_console) {
        /* console_image stays -1 */
        console_index = 1;
    } else {
        console_index = new_text_image(80, 25);
        if (console_index <= 0)
            abort();
        qbrt_gfx_imgs[console_index].console = 1;
    }
    qbrt_gfx_write_index = windowed ? page[0] : console_index;
    qbrt_gfx_read_index = qbrt_gfx_write_index;
}

void qbrt_gfx_startup(int32_t win, int32_t hide, int32_t console) {
    windowed = win != 0;
    screen_hide = hide != 0;
    no_console = console == 0;
    if (initialised && windowed) {
        qbrt_gfx_write_index = page[0];
        qbrt_gfx_read_index = page[0];
    }
    if (windowed)
        qbrt_gfx_init();
}

int qbrt_gfx_has_console(void) {
    return !no_console;
}

/* qbg_sub_locate's "page-linked attribute" loops: they go over the pages there
 * are and write img[i], the image with the page's number, not img[page[i]]
 * (conformance/window-text/cursor_pages). */
void qbrt_gfx_link_cursor(const qbrt_img *wp, int32_t passed) {
    int32_t i;
    if (!wp->screen)
        return;
    for (i = 0; i < pages && i < nextimg; i++) {
        if (!page[i])
            continue;
        if (passed & 4)
            qbrt_gfx_imgs[i].cursor_show = wp->cursor_show;
        if (passed & (8 | 16)) {
            qbrt_gfx_imgs[i].cursor_first = wp->cursor_first;
            qbrt_gfx_imgs[i].cursor_last = wp->cursor_last;
        }
    }
}

/* validatepage: SCREEN page n, created on first use. */
static int32_t validatepage(int32_t n) {
    if (n >= pages) {
        int32_t *t = xrealloc(page, (size_t)(n + 1) * sizeof *page);
        if (!t)
            return -1;
        page = t;
        memset(page + pages, 0, (size_t)(n + 1 - pages) * sizeof *page);
        pages = n + 1;
    }
    if (!page[n]) {
        qbrt_img *p0 = &qbrt_gfx_imgs[page[0]];
        int32_t w = p0->width, h = p0->height, font = (int32_t)p0->font;
        int32_t mode = p0->compatible_mode, i;
        /* libqb: imgnew of page 0's size and mode, sharing page 0's palette */
        if (p0->text)
            i = new_text_image(w, h);
        else if (p0->px8)
            i = new_image8(w, h, mode);
        else
            i = new_image32(w, h);
        if (i <= 0)
            return -1;
        qbrt_gfx_imgs[i].screen = 1;
        qbrt_gfx_selectfont(&qbrt_gfx_imgs[i], (uint32_t)font);
        p0 = &qbrt_gfx_imgs[page[0]];
        if (p0->px8)
            memcpy(qbrt_gfx_imgs[i].pal, p0->pal, sizeof p0->pal);
        page[n] = i;
    }
    return page[n];
}

int32_t qbrt_gfx_resolve(int32_t handle) {
    int32_t i;
    qbrt_gfx_init();
    if (handle >= 0)
        return validatepage(handle);
    if (handle == INT32_MIN) {
        qbrt_error(258);
        return -1;
    }
    i = -handle;
    if (i >= nextimg || !qbrt_gfx_imgs[i].valid) {
        qbrt_error(258);
        return -1;
    }
    return i;
}

static int32_t resolve_opt(int32_t handle, int32_t passed) {
    qbrt_gfx_init();
    return passed ? qbrt_gfx_resolve(handle) : qbrt_gfx_write_index;
}

qbrt_mem qbrt_memimage(int32_t i, int32_t passed) {
    /* static in func__memimage: without a handle, the IMAGE field is the
     * handle of the last call that gave one (0 before any) */
    static int32_t handle;
    qbrt_mem b;
    int32_t k;
    qbrt_img *im;
    qbrt_gfx_init();
    memset(&b, 0, sizeof b);
    b.image = -1;
    b.lock_id = 1073741821; /* the invalid lock of a failed call */
    b.lock = qbrt_mem_main_lock();
    if (qbrt_new_error)
        return b;
    if (passed) {
        if (i < 0)
            handle = i;
        k = qbrt_gfx_resolve(i);
        if (k < 0)
            return b;
        handle = i >= 0 ? -k : i;
    } else {
        k = qbrt_gfx_write_index;
    }
    im = &qbrt_gfx_imgs[k];
    if (!im->lock_id) {
        im->lock = qbrt_mem_lock_new(QBRT_MEM_LOCK_IMAGE);
        if (!im->lock)
            return b;
        im->lock_id = im->lock->id; /* tag the image */
    }
    b.lock = im->lock;
    b.lock_id = im->lock_id;
    {
        /* a text image: its cells, two bytes each */
        int bpp = im->text ? 2 : im->px8 ? 1 : 4;
        b.offset = im->text ? (int64_t)(uintptr_t)im->cells
                   : im->px8 ? (int64_t)(uintptr_t)im->px8
                             : (int64_t)(uintptr_t)im->px;
        b.size = bpp * (int64_t)im->width * im->height;
        b.type = bpp + QBRT_MEMT_INT + QBRT_MEMT_UNSIGNED + QBRT_MEMT_PIXELS;
        b.elementsize = bpp;
    }
    b.image = handle;
    return b;
}

int32_t qbrt_newimage(int32_t w, int32_t h, int32_t bpp, int32_t passed) {
    int32_t i;
    qbrt_gfx_init();
    if (w <= 0 || h <= 0) {
        qbrt_error(5);
        return 0;
    }
    if (!passed)
        bpp = qbrt_gfx_wp()->compatible_mode;
    else if (!((bpp >= 0 && bpp <= 2) || (bpp >= 7 && bpp <= 13) || bpp == 256 || bpp == 32)) {
        qbrt_error(5);
        return 0;
    }
    if (bpp == 0) {
        i = new_text_image(w, h);
        if (i < 0)
            i = 0;
    } else {
        i = bpp == 32 ? new_image32(w, h) : new_image8(w, h, bpp);
    }
    if (!i)
        return -1;
    if (!passed) {
        qbrt_img *wp = qbrt_gfx_wp(), *im = &qbrt_gfx_imgs[i];
        if (wp->px8 || wp->text)
            memcpy(im->pal, wp->pal, sizeof im->pal);
        /* sub__font(write_page->font, -i, 1): the font, with the cursor and
         * VIEW PRINT reset for it */
        qbrt_gfx_selectfont(im, wp->font);
        im->color = wp->color;
        im->background_color = wp->background_color;
        im->transparent_color = wp->transparent_color;
        im->alpha_disabled = wp->alpha_disabled;
        im->print_mode = wp->print_mode;
    }
    return -i;
}

/* func__copyimage: the handle is always used (there is no _DEST default).
 * The copy duplicates the whole image state, the console mark included, so a
 * copy of _CONSOLE is a console surface as in libqb; only IMG_SCREEN is
 * dropped, so a copy of a SCREEN page can be freed. */
int32_t qbrt_copyimage(int32_t i, int32_t mode, int32_t passed) {
    int32_t k = qbrt_gfx_resolve(i), k2;
    qbrt_img *s, *d;
    if (k < 0)
        return 0;
    if (passed & 1) {
        int32_t cm = qbrt_gfx_imgs[k].compatible_mode;
        if (mode != cm) {
            if (mode != 33 || cm != 32) {
                qbrt_error(5);
                return -1;
            }
            qbrt_unimplemented("_COPYIMAGE to a hardware image (mode 33)");
            return -1;
        }
    }
    k2 = qbrt_gfx_newimg();
    if (k2 < 0)
        return -1;
    s = &qbrt_gfx_imgs[k];
    d = &qbrt_gfx_imgs[k2];
    *d = *s;
    d->screen = 0;
    /* the copy gets its own _MEMIMAGE lock on first use (func__copyimage) */
    d->lock = NULL;
    d->lock_id = 0;
    d->conv = NULL;
    d->px = NULL;
    d->px8 = NULL;
    d->cells = NULL;
    if (s->cells) {
        size_t n = (size_t)s->width * (size_t)s->height * 2;
        d->cells = malloc(n);
        if (!d->cells) {
            qbrt_gfx_freeimg(k2);
            return -1;
        }
        memcpy(d->cells, s->cells, n);
    }
    if (s->px) {
        size_t n = (size_t)s->width * (size_t)s->height;
        d->px = malloc(n * 4);
        if (!d->px) {
            qbrt_gfx_freeimg(k2);
            return -1;
        }
        memcpy(d->px, s->px, n * 4);
    }
    if (s->px8) {
        size_t n = (size_t)s->width * (size_t)s->height;
        d->px8 = malloc(n);
        if (!d->px8) {
            qbrt_gfx_freeimg(k2);
            return -1;
        }
        memcpy(d->px8, s->px8, n);
    }
    return -k2;
}

void qbrt_dest(int32_t i) {
    int32_t k;
    if (qbrt_new_error)
        return;
    k = qbrt_gfx_resolve(i);
    if (k >= 0)
        qbrt_gfx_write_index = k;
}

void qbrt_source(int32_t i) {
    int32_t k;
    if (qbrt_new_error)
        return;
    k = qbrt_gfx_resolve(i);
    if (k >= 0)
        qbrt_gfx_read_index = k;
}

int32_t qbrt_dest_get(void) {
    qbrt_gfx_init();
    return -qbrt_gfx_write_index;
}

int32_t qbrt_source_get(void) {
    qbrt_gfx_init();
    return -qbrt_gfx_read_index;
}

int qbrt_gfx_print_to_console(void) {
    if (!initialised)
        return 1;
    return qbrt_gfx_wp()->console;
}

void qbrt_console_show(int32_t on) {
    (void)on;
}

int32_t qbrt_console(void) {
    qbrt_gfx_init();
    return -console_index;
}

int32_t qbrt_display_get(void) {
    qbrt_gfx_init();
    return -qbrt_gfx_display_index;
}

/* defaultcolors(): the write page's colours as a mode starts them. */
static void default_colors(qbrt_img *wp) {
    wp->color = 15;
    wp->background_color = 0;
    switch (wp->compatible_mode) {
    case 0: wp->color = 7; break;
    case 1: wp->color = 3; break;
    case 2: wp->color = 1; break;
    case 10: wp->color = 3; break;
    case 11: wp->color = 1; break;
    case 32:
        wp->color = 0xFFFFFFFFu;
        wp->background_color = 0xFF000000u;
        break;
    default: break;
    }
    wp->draw_color = wp->color;
}

/* The VIEW PRINT reset of a page change in qbg_screen: the rows from the font
 * number (the pixel height of the built-in graphics fonts), the cursor row back
 * to 1 when it is below them */
static void page_view_print(qbrt_img *wp) {
    wp->top_row = 1;
    wp->bottom_row = wp->text ? wp->height : wp->height / (int32_t)wp->font;
    if (wp->cursor_y > wp->bottom_row)
        wp->cursor_y = 1;
    wp->bottom_row--;
    if (wp->bottom_row <= 0)
        wp->bottom_row = 1;
}

/* The size WIDTH asks SCREEN 0 for (libqb's sub_screen_width_in_characters,
 * sub_screen_height_in_characters and sub_screen_font); -1 when none. */
static int32_t wanted_w = -1, wanted_h = -1, wanted_f = -1;

/* The SCREEN 0 pages: eight text images of x by y characters (qbg_screen,
 * mode 0). */
static int screen_text_pages(int32_t prev_w, int32_t prev_h) {
    int32_t x = 80, y = 25, f = 16, n;
    if (wanted_w != -1 && wanted_h != -1 && wanted_f != -1) {
        x = wanted_w, y = wanted_h, f = wanted_f;
        wanted_w = wanted_h = wanted_f = -1;
    } else if (prev_w == 80 && prev_h == 50)
        y = 50, f = 8;
    else if (prev_w == 40 && prev_h == 50)
        x = 40, y = 50, f = 9;
    else if (prev_w == 80 && prev_h == 43)
        y = 43, f = 8;
    else if (prev_w == 40 && prev_h == 43)
        x = 40, y = 43, f = 9;
    else if (prev_w == 40 && prev_h == 25)
        x = 40, f = 17;
    for (n = 0; n < 8; n++) {
        int32_t i = new_text_image(x, y);
        if (i <= 0)
            return 0;
        qbrt_gfx_selectfont(&qbrt_gfx_imgs[i], (uint32_t)f);
        qbrt_gfx_imgs[i].screen = 1;
        if (n >= pages) {
            int32_t *t = xrealloc(page, (size_t)(n + 1) * sizeof *page);
            if (!t)
                return 0;
            page = t;
            pages = n + 1;
        }
        page[n] = i;
    }
    return 1;
}

/* qbg_screen: SCREEN [mode] [, colorswitch] [, apage] [, vpage] [, erase].
 * passed: 1 mode, 4 apage, 8 vpage (the colour switch and erase are not read). */
void qbrt_screen(int32_t mode, int32_t colorswitch, int32_t apage, int32_t vpage, int32_t erase, int32_t passed) {
    static int32_t last_active_page;
    int32_t i, i2, change = 0, n;
    (void)colorswitch;
    (void)erase;
    if (qbrt_new_error)
        return;
    qbrt_gfx_init();
    if (passed != 1 || mode)
        qbrt_gfx_width8050_off();
    i2 = page[0];
    if (passed & 1) {
        if (mode < 0) {
            i = qbrt_gfx_resolve(mode);
            if (i < 0)
                return;
            if (i != i2)
                change = 1;
        } else {
            if (mode == 3 || mode == 4 || mode == 5 || mode == 6 || mode > 13) {
                qbrt_error(5);
                return;
            }
            if (qbrt_gfx_imgs[i2].compatible_mode != mode)
                change = 1;
            /* a size asked for by WIDTH forces the update */
            if (wanted_w != -1)
                change = 1;
        }
    }
    if (passed & 4) {
        if (apage < 0) {
            qbrt_error(5);
            return;
        }
        if (!(passed & 8)) {
            passed |= 8;
            vpage = apage;
        }
        if (!(change & 1)) {
            i = validatepage(apage);
            if (i < 0)
                return;
            if (i != qbrt_gfx_read_index || i != qbrt_gfx_write_index)
                change |= 2;
        }
    }
    if (passed & 8) {
        if (vpage < 0) {
            qbrt_error(5);
            return;
        }
        if (!(change & 1)) {
            i = validatepage(vpage);
            if (i < 0)
                return;
            if (i != qbrt_gfx_display_index)
                change |= 2;
        }
    }
    if (!change)
        return;

    if ((passed & 1) && (change & 1)) {
        int32_t prev_w, prev_h, ni = -1;
        const qbrt_img *cur = &qbrt_gfx_imgs[page[0]];
        if (cur->compatible_mode == 0) {
            prev_w = cur->width;
            prev_h = cur->height;
        } else {
            prev_w = cur->width / qbrt_gfx_fontwidth(cur->font);
            prev_h = cur->height / qbrt_gfx_fontheight(cur->font);
        }
        if (mode < 0)
            ni = qbrt_gfx_resolve(mode);
        /* libqb frees the old pages before it makes the new one, which decides
         * the new image's handle */
        for (n = 1; n < pages; n++)
            if (page[n])
                qbrt_gfx_freeimg(page[n]);
        if (keep_page0)
            qbrt_gfx_imgs[page[0]].screen = 0;
        else
            qbrt_gfx_freeimg(page[0]);
        keep_page0 = 0;
        pages = 1;
        page[0] = 0;
        if (mode == 0) {
            if (!screen_text_pages(prev_w, prev_h))
                abort();
            ni = page[0];
        } else {
            if (mode > 0) {
                static const int16_t dims[14][2] = {{0, 0},     {320, 200}, {640, 200}, {0, 0},     {0, 0},
                                                    {0, 0},     {0, 0},     {320, 200}, {640, 200}, {640, 350},
                                                    {640, 350}, {640, 480}, {640, 480}, {320, 200}};
                ni = new_image8(dims[mode][0], dims[mode][1], mode);
                if (!ni)
                    abort();
                if ((mode == 12 || mode == 11) && prev_w == 80 && prev_h == 60)
                    qbrt_gfx_selectfont(&qbrt_gfx_imgs[ni], 8);
                if ((mode == 10 || mode == 9) && prev_w == 80 && prev_h == 43)
                    qbrt_gfx_selectfont(&qbrt_gfx_imgs[ni], 8);
            }
            page[0] = ni;
            qbrt_gfx_imgs[ni].screen = 1;
            if (mode < 0)
                keep_page0 = 1;
        }
        qbrt_gfx_display_index = ni;
        qbrt_gfx_write_index = ni;
        qbrt_gfx_read_index = ni;
        qbrt_gfx_imgs[ni].draw_ta = 0.0;
        qbrt_gfx_imgs[ni].draw_scale = 1.0;
        last_active_page = 0;
    }

    if (passed & 4) {
        i = validatepage(apage);
        if (i < 0)
            return;
        if (qbrt_gfx_write_index != i || qbrt_gfx_read_index != i) {
            qbrt_img *old = &qbrt_gfx_imgs[page[last_active_page < pages && page[last_active_page] ? last_active_page : 0]];
            qbrt_img apm = *old;
            qbrt_gfx_write_index = i;
            qbrt_gfx_read_index = i;
            default_colors(&qbrt_gfx_imgs[i]);
            page_view_print(&qbrt_gfx_imgs[i]);
            if (last_active_page != apage) {
                if (!qbrt_gfx_imgs[i].text) {
                    /* libqb's apm block: the graphics cursor, DRAW's angle and
                     * scale, the viewport and the window */
                    qbrt_img *d = &qbrt_gfx_imgs[i];
                    d->x = apm.x;
                    d->y = apm.y;
                    d->draw_ta = apm.draw_ta;
                    d->draw_scale = apm.draw_scale;
                    d->view_x1 = apm.view_x1;
                    d->view_y1 = apm.view_y1;
                    d->view_x2 = apm.view_x2;
                    d->view_y2 = apm.view_y2;
                    d->view_offset_x = apm.view_offset_x;
                    d->view_offset_y = apm.view_offset_y;
                    d->clipping_or_scaling = apm.clipping_or_scaling;
                    d->scaling_x = apm.scaling_x;
                    d->scaling_y = apm.scaling_y;
                    d->scaling_offset_x = apm.scaling_offset_x;
                    d->scaling_offset_y = apm.scaling_offset_y;
                    d->window_x1 = apm.window_x1;
                    d->window_y1 = apm.window_y1;
                    d->window_x2 = apm.window_x2;
                    d->window_y2 = apm.window_y2;
                }
                last_active_page = apage;
            }
        }
    }
    if (passed & 8) {
        i = validatepage(vpage);
        if (i < 0)
            return;
        if (qbrt_gfx_display_index != i) {
            qbrt_gfx_display_index = i;
            default_colors(qbrt_gfx_wp());
            page_view_print(qbrt_gfx_wp());
        }
    }
}

/* sub_pcopy: PCOPY source, destination (SCREEN pages, or image handles) */
void qbrt_pcopy(int32_t src, int32_t dst) {
    qbrt_img *s, *d;
    int32_t si, di;
    if (qbrt_new_error)
        return;
    qbrt_gfx_init();
    /* an image that is not valid is error 5, not 258 (sub_pcopy) */
    if ((src < 0 && (src == INT32_MIN || -src >= nextimg || !qbrt_gfx_imgs[-src].valid)) ||
        (dst < 0 && (dst == INT32_MIN || -dst >= nextimg || !qbrt_gfx_imgs[-dst].valid))) {
        if (src >= 0)
            validatepage(src);
        qbrt_error(5);
        return;
    }
    si = qbrt_gfx_resolve(src);
    if (si < 0)
        return;
    di = qbrt_gfx_resolve(dst);
    if (di < 0)
        return;
    if (si == di)
        return;
    s = &qbrt_gfx_imgs[si];
    d = &qbrt_gfx_imgs[di];
    if ((s->text ? 2 : s->px8 ? 1 : 4) != (d->text ? 2 : d->px8 ? 1 : 4) || s->width != d->width || s->height != d->height) {
        qbrt_error(5);
        return;
    }
    if (s->px8 && d->mask < s->mask) {
        qbrt_error(5);
        return;
    }
    if (s->text)
        memcpy(d->cells, s->cells, (size_t)d->width * (size_t)d->height * 2);
    else if (s->px8)
        memcpy(d->px8, s->px8, (size_t)d->width * (size_t)d->height);
    else if (s->px)
        memcpy(d->px, s->px, (size_t)d->width * (size_t)d->height * 4);
}

void qbrt_display(void) {
    qbrt_img *im;
    qbrt_gfx_init();
    if (!screen_hide) {
        autodisplay = 0;
        im = &qbrt_gfx_imgs[qbrt_gfx_display_index];
        qbrt_gfx_window_frame(); /* first, so that a window opens at its size */
        if (im->compatible_mode == 32)
            qbrt_plat_present_frame(im->px, im->width, im->height);
        else if (im->px8) {
            const uint32_t *conv = qbrt_gfx_display_pixels(im);
            if (conv)
                qbrt_plat_present_frame(conv, im->width, im->height);
        } else if (im->text && qbrt_gfx_screen_shown()) {
            int32_t tw, th;
            const uint32_t *conv = qbrt_gfx_text_window(im, &tw, &th);
            if (conv)
                qbrt_plat_present_window(conv, tw, th);
        }
    }
    qbrt_yield(QBRT_YIELD_FRAME);
}

void qbrt_autodisplay(void) {
    autodisplay = 1;
}

int32_t qbrt_autodisplay_get(void) {
    return autodisplay ? -1 : 0;
}

int qbrt_gfx_autodisplay_on(void) {
    int was = autodisplay;
    autodisplay = 1;
    return was;
}

/* qbs_input's end (autodisplay = -1): one more frame is shown first. The wait is
 * longer than the 16 ms between two frames that every window backend keeps. */
void qbrt_gfx_autodisplay_off(void) {
    qbrt_wait_ns(24000000u);
    autodisplay = 0;
}

void qbrt_screenshow(void) {
    screen_hide = 0;
    qbrt_plat_window_show();
}

int qbrt_gfx_has_window(void) {
    return windowed;
}

int qbrt_gfx_screen_shown(void) {
    return windowed && !screen_hide;
}

int qbrt_gfx_window_page(const uint32_t **px, int *w, int *h, int *autodisp) {
    qbrt_img *im;
    if (!initialised || !windowed || screen_hide)
        return 0;
    im = &qbrt_gfx_imgs[qbrt_gfx_display_index];
    *w = im->width;
    *h = im->height;
    if (im->compatible_mode == 32) {
        *px = im->px;
    } else if (im->px8) {
        *px = qbrt_gfx_display_pixels(im);
        if (!*px)
            return 0;
    } else if (im->text) {
        int32_t tw, th;
        *px = qbrt_gfx_text_window(im, &tw, &th);
        if (!*px)
            return 0;
        *w = tw;
        *h = th;
    } else {
        return 0;
    }
    *autodisp = autodisplay;
    return 1;
}

int qbrt_gfx_window_cursor(int32_t box[4]) {
    const qbrt_img *im;
    if (!initialised || !windowed || screen_hide)
        return 0;
    im = &qbrt_gfx_imgs[qbrt_gfx_display_index];
    return im->text ? qbrt_gfx_text_cursor_box(im, box) : qbrt_gfx_input_box(im, box);
}

void qbrt_freeimage(int32_t i, int32_t passed) {
    int32_t k;
    if (qbrt_new_error)
        return;
    qbrt_gfx_init();
    if (passed) {
        if (i >= 0) {
            qbrt_error(5);
            return;
        }
        k = qbrt_gfx_resolve(i);
        if (k < 0)
            return;
    } else {
        k = qbrt_gfx_write_index;
    }
    if (qbrt_gfx_imgs[k].screen) {
        qbrt_error(5);
        return;
    }
    if (qbrt_gfx_write_index == k)
        qbrt_dest(-qbrt_gfx_display_index);
    if (qbrt_gfx_read_index == k)
        qbrt_source(-qbrt_gfx_display_index);
    qbrt_gfx_freeimg(k);
}

int32_t qbrt_width(int32_t i, int32_t passed) {
    int32_t k = resolve_opt(i, passed);
    return k < 0 ? 0 : qbrt_gfx_imgs[k].width;
}

/* func__pixelsize: 4 for a 32-bit image, 0 for a text image, else 1 */
int32_t qbrt_pixelsize(int32_t i, int32_t passed) {
    int32_t k;
    if (qbrt_new_error)
        return 0;
    k = resolve_opt(i, passed);
    if (k < 0)
        return 0;
    return qbrt_gfx_imgs[k].compatible_mode == 32 ? 4 : qbrt_gfx_imgs[k].compatible_mode ? 1 : 0;
}

int32_t qbrt_height(int32_t i, int32_t passed) {
    int32_t k = resolve_opt(i, passed);
    return k < 0 ? 0 : qbrt_gfx_imgs[k].height;
}

void qbrt_blend(int32_t i, int32_t passed) {
    int32_t k;
    if (qbrt_new_error)
        return;
    k = resolve_opt(i, passed);
    if (k < 0)
        return;
    if (qbrt_gfx_imgs[k].compatible_mode != 32) {
        qbrt_error(5);
        return;
    }
    qbrt_gfx_imgs[k].alpha_disabled = 0;
}

void qbrt_dontblend(int32_t i, int32_t passed) {
    int32_t k;
    if (qbrt_new_error)
        return;
    k = resolve_opt(i, passed);
    if (k < 0)
        return;
    if (qbrt_gfx_imgs[k].compatible_mode != 32)
        return;
    qbrt_gfx_imgs[k].alpha_disabled = 1;
}

int32_t qbrt_blend_get(int32_t i, int32_t passed) {
    int32_t k = resolve_opt(i, passed);
    if (k < 0)
        return 0;
    if (qbrt_gfx_imgs[k].compatible_mode == 32 && !qbrt_gfx_imgs[k].alpha_disabled)
        return -1;
    return 0;
}

static void color_impl(uint32_t fg, uint32_t bg, uint32_t border, int32_t i, int32_t passed) {
    int32_t sod = 0;
    qbrt_img *wp;
    (void)border;
    if (qbrt_new_error)
        return;
    qbrt_gfx_init();
    if (!passed)
        return;
    if (passed & 8) {
        if (qbrt_gfx_resolve(i) < 0)
            return;
        sod = qbrt_dest_get();
        qbrt_dest(i);
    }
    wp = qbrt_gfx_wp();
    if (wp->console) {
        /* qbg_sub_color: both values are checked before either escape
         * sequence is written, and the border is ignored; the image's own
         * colours are left alone */
        if (((passed & 1) && fg > 255) || ((passed & 2) && bg > 255)) {
            qbrt_error(5);
        } else {
            char seq[32];
            int n = 0;
            if (passed & 1)
                n += snprintf(seq + n, sizeof seq - (size_t)n, "\033[38;5;%um", (unsigned)fg);
            if (passed & 2)
                n += snprintf(seq + n, sizeof seq - (size_t)n, "\033[48;5;%um", (unsigned)bg);
            if (n > 0)
                qbrt_plat_console_write(seq, (size_t)n);
        }
        if (passed & 8)
            qbrt_dest(sod);
        return;
    }
    if (wp->px8) {
        /* qbg_sub_color per mode (a border is error 5 in all of them) */
        int32_t mode = wp->compatible_mode;
        uint32_t fgmax = 15, bgmax = 15;
        switch (mode) {
        case 13:
        case 256: fgmax = bgmax = 255; break;
        case 11: fgmax = bgmax = 1; break;
        case 10: fgmax = 3, bgmax = 8; break;
        case 9: bgmax = 63; break;
        case 2: fgmax = 1; break;
        default: break;
        }
        if ((passed & 4) || ((passed & 1) && fg > fgmax) || ((passed & 2) && bg > bgmax && mode != 1)) {
            qbrt_error(5);
            return;
        }
        qbrt_gfx_palettes_init();
        if (mode == 1) {
            if (passed & 1)
                wp->pal[0] = qbrt_gfx_palette_256[fg];
            if (passed & 2) {
                wp->pal[1] = qbrt_gfx_palette_256[(bg & 1) ? 3 : 2];
                wp->pal[2] = qbrt_gfx_palette_256[(bg & 1) ? 5 : 4];
                wp->pal[3] = qbrt_gfx_palette_256[(bg & 1) ? 7 : 6];
            }
        } else {
            if (passed & 1)
                wp->color = fg;
            if (passed & 2) {
                if (mode == 13 || mode == 256 || mode == 11 || mode == 12)
                    wp->background_color = bg;
                else if (mode == 10)
                    wp->pal[4] = bg;
                else if (mode == 9)
                    wp->pal[0] = qbrt_gfx_palette_64[bg];
                else
                    wp->pal[0] = qbrt_gfx_palette_256[bg];
            }
        }
        if (passed & 8)
            qbrt_dest(sod);
        return;
    }
    if (wp->text) {
        /* qbg_sub_color, mode 0: a foreground up to 31 (16 to 31 blink), a
         * background up to 15 kept as 0 to 7; the border is ignored */
        if (((passed & 1) && fg > 31) || ((passed & 2) && bg > 15)) {
            qbrt_error(5);
            return;
        }
        if (passed & 1)
            wp->color = fg;
        if (passed & 2)
            wp->background_color = bg & 7;
        if (passed & 8)
            qbrt_dest(sod);
        return;
    }
    if (passed & 4) {
        qbrt_error(5);
        return;
    }
    if (passed & 1)
        wp->color = fg;
    if (passed & 2)
        wp->background_color = bg;
    if (passed & 8)
        qbrt_dest(sod);
}

void qbrt_width_set(int32_t columns, int32_t rows, int32_t a, int32_t b, int32_t passed) {
    qbrt_img *wp;
    (void)a;
    (void)b;
    if (qbrt_new_error)
        return;
    qbrt_gfx_init();
    qbrt_gfx_width8050_off();
    if (!(passed & 3) || ((passed & 1) && columns < 1) || ((passed & 2) && rows < 1)) {
        qbrt_error(5);
        return;
    }
    wp = qbrt_gfx_wp();
    if (wp->text && wp->compatible_mode == 0 && !wp->console) {
        /* qbsub_width, mode 0: the font follows the height (16 to 42 rows, 14
         * to 49, else 8) and 40 columns or fewer take the double-width one */
        int32_t w = (passed & 1) ? columns : wp->width, h = (passed & 2) ? rows : wp->height;
        int32_t f = h <= 42 ? 16 : h <= 49 ? 14 : 8;
        if (w <= 40)
            f++;
        if (wp->font == (uint32_t)f && wp->width == w && wp->height == h)
            return;
        wanted_w = w, wanted_h = h, wanted_f = f;
        qbrt_screen(0, 0, 0, 0, 0, 1);
        return;
    }
    if (((passed & 1) && columns != 80) || ((passed & 2) && rows != 25))
        qbrt_unimplemented("WIDTH to a size other than 80 by 25");
}

void qbrt_width_file(int32_t fileno, int32_t columns, int32_t passed) {
    (void)fileno;
    (void)columns;
    (void)passed;
    if (!qbrt_new_error)
        qbrt_error(5);
}

static void cls(int32_t method, uint32_t bg, int32_t passed) {
    qbrt_img *wp;
    if (qbrt_new_error)
        return;
    wp = qbrt_gfx_wp();
    if (!wp->console) {
        qbrt_gfx_page_cls(method, bg, passed);
        return;
    }
    /* sub_cls (not Windows): the method is ignored; a background error still
     * clears but leaves the cursor (conformance/gfx_cls_console_error) */
    if (passed & 2)
        qbrt_color(0, bg, 0, 0, 2);
    qbrt_plat_console_write("\033[2J", 4);
    qbrt_locate(1, 1, 0, 0, 0, 3);
}

void qbrt_cls(int32_t method, uint32_t bg, int32_t dest, int32_t passed) {
    int32_t sod = 0;
    if (qbrt_new_error)
        return;
    qbrt_gfx_init();
    if (passed & 4) {
        sod = qbrt_dest_get();
        qbrt_dest(dest);
    }
    cls(method, bg, passed & 3);
    /* sub_clsDest restores through sub__dest, which does nothing while an
     * error is pending */
    if (passed & 4)
        qbrt_dest(sod);
}

void qbrt_printmode(int32_t mode, int32_t i, int32_t passed) {
    int32_t k;
    if (qbrt_new_error)
        return;
    k = resolve_opt(i, passed);
    if (k < 0)
        return;
    if (qbrt_gfx_imgs[k].text && mode != 1) {
        qbrt_error(5);
        return;
    }
    if (mode == 1)
        qbrt_gfx_imgs[k].print_mode = 3;
    if (mode == 2)
        qbrt_gfx_imgs[k].print_mode = 1;
    if (mode == 3)
        qbrt_gfx_imgs[k].print_mode = 2;
}

void qbrt_font_set(int32_t f, int32_t i, int32_t passed) {
    int32_t k;
    qbrt_img *im;
    if (qbrt_new_error)
        return;
    k = resolve_opt(i, passed & 1);
    if (k < 0)
        return;
    im = &qbrt_gfx_imgs[k];
    if ((f == 9 || f == 15 || f == 17) && !im->text) {
        qbrt_error(5);
        return;
    }
    if (!(f == 8 || f == 9 || (f > 13 && f < 18))) {
        qbrt_error(258);
        return;
    }
    /* sub__font: a SCREEN page changes the font of every page; the console and
     * other text images change only themselves (conformance/gfx_font_text) */
    if (im->text && im->screen) {
        int32_t n;
        for (n = 0; n < pages; n++)
            if (page[n])
                qbrt_gfx_imgs[page[n]].font = (uint32_t)f;
        return;
    }
    qbrt_gfx_selectfont(im, (uint32_t)f);
}

int32_t qbrt_font_get(int32_t i, int32_t passed) {
    int32_t k = resolve_opt(i, passed);
    return k < 0 ? 0 : (int32_t)qbrt_gfx_imgs[k].font;
}

/* func__defaultcolor, func__backgroundcolor */
uint32_t qbrt_defaultcolor(int32_t i, int32_t passed) {
    int32_t k = resolve_opt(i, passed);
    return k < 0 ? 0 : qbrt_gfx_imgs[k].color;
}

uint32_t qbrt_backgroundcolor(int32_t i, int32_t passed) {
    int32_t k = resolve_opt(i, passed);
    return k < 0 ? 0 : qbrt_gfx_imgs[k].background_color;
}

int32_t qbrt_printmode_get(int32_t i, int32_t passed) {
    int32_t k = resolve_opt(i, passed);
    return k < 0 ? 0 : qbrt_gfx_imgs[k].print_mode;
}

/* matchcol: the nearest of the image's palette entries by the sum of
 * channel differences, the first on a tie. */
static uint32_t matchcol(int32_t r, int32_t g, int32_t b, const qbrt_img *im) {
    int32_t v = 1000, v2, n, best = 0, n2 = im->text ? 16 : (int32_t)im->mask + 1;
    for (n = 0; n < n2; n++) {
        int32_t c = (int32_t)im->pal[n];
        v2 = abs(b - (c & 0xFF)) + abs(g - (c >> 8 & 0xFF)) + abs(r - (c >> 16 & 0xFF));
        if (v2 < v) {
            if (!v2)
                return (uint32_t)n;
            v = v2;
            best = n;
        }
    }
    return (uint32_t)best;
}

uint32_t qbrt_rgb(int32_t r, int32_t g, int32_t b, int32_t i, int32_t passed) {
    int32_t k;
    const qbrt_img *im;
    r = (int32_t)qbrt_clamp_component(r);
    g = (int32_t)qbrt_clamp_component(g);
    b = (int32_t)qbrt_clamp_component(b);
    k = resolve_opt(i, passed);
    if (k < 0)
        return 0;
    im = &qbrt_gfx_imgs[k];
    if (im->compatible_mode == 32)
        return (((uint32_t)r << 16) + ((uint32_t)g << 8) + (uint32_t)b) | 0xFF000000u;
    return matchcol(r, g, b, im);
}

uint32_t qbrt_rgba(int32_t r, int32_t g, int32_t b, int32_t a, int32_t i, int32_t passed) {
    int32_t k;
    const qbrt_img *im;
    r = (int32_t)qbrt_clamp_component(r);
    g = (int32_t)qbrt_clamp_component(g);
    b = (int32_t)qbrt_clamp_component(b);
    a = (int32_t)qbrt_clamp_component(a);
    k = resolve_opt(i, passed);
    if (k < 0)
        return 0;
    im = &qbrt_gfx_imgs[k];
    if (im->compatible_mode == 32)
        return ((uint32_t)a << 24) + ((uint32_t)r << 16) + ((uint32_t)g << 8) + (uint32_t)b;
    if (!a && im->transparent_color != -1)
        return (uint32_t)im->transparent_color;
    return matchcol(r, g, b, im);
}

/* qbg_palette: PALETTE attribute, colour. The colour of a 256-colour image
 * is 6 bits per channel (blue in bits 16-21, green 8-13, red 0-5), scaled to
 * 8 bits; the stored entry has no alpha, as in libqb. A text page takes an
 * EGA colour number 0-63 for attributes 0-15. */
static void palette_impl(uint32_t attribute, uint32_t col, int32_t passed) {
    qbrt_img *wp;
    int32_t r, g, b;
    if (qbrt_new_error)
        return;
    qbrt_gfx_init();
    wp = qbrt_gfx_wp();
    if (!passed) {
        if (wp->px8)
            qbrt_gfx_restorepalette(wp);
        else if (wp->text)
            memcpy(wp->pal, palette16, sizeof palette16);
        else
            qbrt_error(5);
        return;
    }
    if (wp->compatible_mode == 32) {
        qbrt_error(5);
        return;
    }
    attribute &= 255;
    {
        int32_t mode = wp->compatible_mode;
        uint32_t amax = 15, cmax = 15;
        switch (mode) {
        case 13:
        case 256:
        case 12:
        case 11:
            if ((mode == 12 && attribute > 15) || (mode == 11 && attribute > 1) || (col & 0xFFC0C0C0u)) {
                qbrt_error(5);
                return;
            }
            r = (int32_t)(col & 63);
            g = (int32_t)((col >> 8) & 63);
            b = (int32_t)((col >> 16) & 63);
            r = (int32_t)qbrt_qbr((double)r * 4.063492f - 0.4999999f);
            g = (int32_t)qbrt_qbr((double)g * 4.063492f - 0.4999999f);
            b = (int32_t)qbrt_qbr((double)b * 4.063492f - 0.4999999f);
            wp->pal[attribute] = (uint32_t)(b + g * 256 + r * 65536);
            return;
        case 10: amax = 3, cmax = 8; break;
        case 9: cmax = 63; break;
        case 2: amax = 1; break;
        default: break;
        }
        if (mode == 10 || mode == 9 || mode == 8 || mode == 7 || mode == 2 || mode == 1) {
            if (attribute > amax || col > cmax) {
                qbrt_error(5);
                return;
            }
            qbrt_gfx_palettes_init();
            wp->pal[attribute + (mode == 10 ? 4 : 0)] = mode == 10 ? col : mode == 9 ? qbrt_gfx_palette_64[col] : qbrt_gfx_palette_256[col];
            return;
        }
    }
    if (wp->compatible_mode == 0) {
        if (attribute > 15 || col > 63) {
            qbrt_error(5);
            return;
        }
        qbrt_gfx_palettes_init();
        wp->pal[attribute] = qbrt_gfx_palette_64[col];
        return;
    }
    qbrt_error(5);
}

/* sub__palettecolor, func__palettecolor, sub__copypalette: images without a
 * palette (32-bit) are error 5, as is an index outside 0-255. */
static void palettecolor_set_impl(int32_t n, uint32_t c, int32_t i, int32_t passed) {
    int32_t k;
    if (qbrt_new_error)
        return;
    k = resolve_opt(i, passed);
    if (k < 0)
        return;
    if (qbrt_gfx_imgs[k].compatible_mode == 32 || n < 0 || n > 255) {
        qbrt_error(5);
        return;
    }
    qbrt_gfx_imgs[k].pal[n] = c;
}

uint32_t qbrt_palettecolor(int32_t n, int32_t i, int32_t passed) {
    int32_t k;
    if (qbrt_new_error)
        return 0;
    k = resolve_opt(i, passed);
    if (k < 0)
        return 0;
    if (qbrt_gfx_imgs[k].compatible_mode == 32 || n < 0 || n > 255) {
        qbrt_error(5);
        return 0;
    }
    return qbrt_gfx_imgs[k].pal[n] | 0xFF000000u;
}

static void copypalette_impl(int32_t i, int32_t i2, int32_t passed) {
    int32_t src, dst;
    if (qbrt_new_error)
        return;
    qbrt_gfx_init();
    src = (passed & 1) ? qbrt_gfx_resolve(i) : qbrt_gfx_read_index;
    if (src < 0)
        return;
    if (qbrt_gfx_imgs[src].compatible_mode == 32) {
        qbrt_error(5);
        return;
    }
    dst = (passed & 2) ? qbrt_gfx_resolve(i2) : qbrt_gfx_write_index;
    if (dst < 0)
        return;
    if (qbrt_gfx_imgs[dst].compatible_mode == 32) {
        qbrt_error(5);
        return;
    }
    memcpy(qbrt_gfx_imgs[dst].pal, qbrt_gfx_imgs[src].pal, sizeof qbrt_gfx_imgs[dst].pal);
}

/* A screen's pages share one palette in libqb (validatepage links it): after a
 * call that changed one page's palette, give it to the others. */
static int share_begin(uint32_t snap[256]) {
    int32_t n, k = 0;
    if (!initialised || pages < 2 || !qbrt_gfx_imgs[page[0]].px8)
        return 0;
    for (n = 0; n < pages; n++)
        k += page[n] && qbrt_gfx_imgs[page[n]].px8;
    if (k < 2)
        return 0;
    memcpy(snap, qbrt_gfx_imgs[page[0]].pal, 256 * sizeof *snap);
    return 1;
}

static void share_end(const uint32_t snap[256]) {
    int32_t n, src = -1;
    for (n = 0; n < pages && src < 0; n++)
        if (page[n] && qbrt_gfx_imgs[page[n]].px8 && memcmp(qbrt_gfx_imgs[page[n]].pal, snap, 256 * sizeof *snap))
            src = page[n];
    if (src < 0)
        return;
    for (n = 0; n < pages; n++)
        if (page[n] && page[n] != src && qbrt_gfx_imgs[page[n]].px8)
            memcpy(qbrt_gfx_imgs[page[n]].pal, qbrt_gfx_imgs[src].pal, 256 * sizeof(uint32_t));
}

void qbrt_color(uint32_t fg, uint32_t bg, uint32_t border, int32_t i, int32_t passed) {
    uint32_t snap[256];
    int sh = share_begin(snap);
    color_impl(fg, bg, border, i, passed);
    if (sh)
        share_end(snap);
}

void qbrt_palette(uint32_t attribute, uint32_t col, int32_t passed) {
    uint32_t snap[256];
    int sh = share_begin(snap);
    palette_impl(attribute, col, passed);
    if (sh)
        share_end(snap);
}

/* sub_paletteusing: PALETTE attr, element for attr 0 to the write page's
 * highest pixel value (65535 on a text page), from an INTEGER (bits 16) or
 * LONG (bits 32) array; -1 skips an entry, below -1 is error 5, as is an
 * array too short, an INTEGER array in modes 11, 12, 13 and 256 and a 32-bit
 * page. An entry in error stops the statement, the earlier ones kept. */
static void palette_using_impl(const void *base, int64_t len, int32_t bits) {
    qbrt_img *wp;
    int64_t last, i;
    int32_t mode;
    if (qbrt_new_error)
        return;
    qbrt_gfx_init();
    wp = qbrt_gfx_wp();
    if (wp->compatible_mode == 32) {
        qbrt_error(5);
        return;
    }
    last = wp->text ? 65535 : (int64_t)wp->mask;
    mode = wp->compatible_mode;
    if (len < bits / 8 * (last + 1) || (bits == 16 && (mode == 11 || mode == 12 || mode == 13 || mode == 256))) {
        qbrt_error(5);
        return;
    }
    for (i = 0; i <= last; i++) {
        int32_t c = bits == 16 ? ((const int16_t *)base)[i] : ((const int32_t *)base)[i];
        if (c < -1) {
            qbrt_error(5);
            return;
        }
        if (c != -1) {
            palette_impl((uint32_t)i, (uint32_t)c, 1);
            if (qbrt_new_error)
                return;
        }
    }
}

void qbrt_palette_using(const void *base, int64_t len, int32_t bits) {
    uint32_t snap[256];
    int sh = share_begin(snap);
    palette_using_impl(base, len, bits);
    if (sh)
        share_end(snap);
}

void qbrt_palettecolor_set(int32_t n, uint32_t c, int32_t i, int32_t passed) {
    uint32_t snap[256];
    int sh = share_begin(snap);
    palettecolor_set_impl(n, c, i, passed);
    if (sh)
        share_end(snap);
}

void qbrt_copypalette(int32_t i, int32_t i2, int32_t passed) {
    uint32_t snap[256];
    int sh = share_begin(snap);
    copypalette_impl(i, i2, passed);
    if (sh)
        share_end(snap);
}
