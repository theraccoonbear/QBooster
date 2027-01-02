/*
 * qbrt_gfx_internal.h - image store shared by the runtime/gfx sources.
 *
 * The layout follows libqb's img_struct (QB64-PE 4.5.0,
 * libqb/include/graphics.h), reduced to what the implemented statements
 * read. A graphics image starts with its viewport the whole image and no
 * window (imgnew); VIEW and WINDOW change them (qbrt_view.c).
 */
#ifndef QBRT_GFX_INTERNAL_H
#define QBRT_GFX_INTERNAL_H

#include "qbrt_gfx.h"
#include "../core/qbrt.h"

#include <stdint.h>

typedef struct qbrt_img {
    uint8_t valid;
    uint8_t text;    /* SCREEN 0 style text surface (no pixels) */
    uint8_t console; /* the console image */
    uint8_t screen;  /* a SCREEN page: cannot be freed (IMG_SCREEN) */
    uint8_t alpha_disabled;
    uint8_t print_mode; /* 1 keep background, 2 only background, 3 fill */
    /* VIEW and WINDOW state that every drawing call reads (the rest is below):
     * next to the size, so a statement that clips to the viewport touches the
     * cache line it reads width and height from. clipping_or_scaling: 0 none,
     * 1 viewport, 2 viewport and scaling. Without VIEW and WINDOW the viewport
     * is the whole image. */
    uint8_t clipping_or_scaling;
    int32_t width, height;
    int32_t view_x1, view_y1, view_x2, view_y2;
    int32_t view_offset_x, view_offset_y;
    int32_t compatible_mode; /* 0 text, 13, 256 (palette), 32 */
    uint32_t color, background_color, draw_color;
    uint32_t font; /* 8, 14, 16 */
    int32_t transparent_color;
    float x, y; /* graphics cursor (STEP) */
    double draw_ta, draw_scale; /* DRAW's TA angle and S scale, kept per image */
    uint32_t *px;    /* 32-bit pixels, 0xAARRGGBB, rows top to bottom */
    uint8_t *px8;     /* palette images: one byte per pixel, rows top to bottom */
    uint32_t mask;    /* palette images: the highest pixel value */
    uint32_t pal[256]; /* palette images: 0xAARRGGBB per index; text images: the first 16 */
    uint32_t *conv;             /* palette images: the display conversion buffer */
    uint8_t *cells;  /* text images: a character byte and an attribute byte per cell, rows top to bottom */
    int32_t cursor_x, cursor_y; /* the text cursor, in character cells from 1 */
    int32_t top_row, bottom_row; /* VIEW PRINT rows */
    uint8_t holding_cursor;      /* 1 or 2: the cursor waits past the last column */
    uint8_t cursor_show, cursor_first, cursor_last; /* LOCATE's cursor arguments */
    struct qbrt_mem_lock *lock; /* _MEMIMAGE: the lock of the block, made on first use */
    int64_t lock_id;            /* its id when made: non-zero once tagged */
    /* VIEW and WINDOW (the apm block of libqb's img_struct, which an active
     * page change carries over with x, y, draw_ta and draw_scale; the
     * viewport and clipping_or_scaling are above): the scaling a WINDOW sets.
     * Text images keep all of it zero. */
    float scaling_x, scaling_y, scaling_offset_x, scaling_offset_y;
    float window_x1, window_y1, window_x2, window_y2;
} qbrt_img;

/* imgnew's graphics part: the viewport is the whole image, the window its
 * pixels. */
static inline void qbrt_gfx_view_init(qbrt_img *im) {
    im->view_x1 = im->view_y1 = im->view_offset_x = im->view_offset_y = 0;
    im->view_x2 = im->width - 1;
    im->view_y2 = im->height - 1;
    im->clipping_or_scaling = 0;
    im->scaling_x = im->scaling_y = 1;
    im->scaling_offset_x = im->scaling_offset_y = 0;
    im->window_x1 = im->window_y1 = 0;
    im->window_x2 = (float)im->view_x2;
    im->window_y2 = (float)im->view_y2;
}

/* The store. Indexes are -handle; pointers into it are invalidated when an
 * image is created, so take them after any qbrt_gfx_newimg() call. */
extern qbrt_img *qbrt_gfx_imgs;
extern int32_t qbrt_gfx_write_index, qbrt_gfx_read_index, qbrt_gfx_display_index;

void qbrt_gfx_init(void);
/* Resolve a handle (>= 0: SCREEN page, < 0: image) to an index; raises
 * error 258 (or 5) and returns -1 if it is invalid. */
int32_t qbrt_gfx_resolve(int32_t handle);
/* Allocate an index (libqb newimg) and release one (freeimg). */
int32_t qbrt_gfx_newimg(void);
void qbrt_gfx_freeimg(int32_t i);
/* 1 when the program has a window ($CONSOLE:ONLY has none) and $SCREENHIDE
 * is not in effect (or _SCREENSHOW ended it). */
int qbrt_gfx_screen_shown(void);
/* 1 when the program has a window: 0 only under $CONSOLE:ONLY. */
int qbrt_gfx_has_window(void);
/* _DISPLAY has shown the display page (qbrt_window.c) */
void qbrt_gfx_window_frame(void);

/* A character cell's size in pixels: fonts 8, 14 and 16 are 8 wide, the
 * 40-column fonts 9, 15 and 17 twice that (fontwidth, fontheight). */
static inline int32_t qbrt_gfx_fontwidth(uint32_t font) { return (font == 9 || font == 15 || font == 17) ? 16 : 8; }
static inline int32_t qbrt_gfx_fontheight(uint32_t font) {
    return font == 9 ? 8 : font == 15 ? 14 : font == 17 ? 16 : (int32_t)font;
}

/* The text cursor at the top left and VIEW PRINT on every row but the last
 * (the "text" part of imgframe, and selectfont, which also sets the font). */
void qbrt_gfx_text_home(qbrt_img *im);
void qbrt_gfx_selectfont(qbrt_img *im, uint32_t font);
/* width8050switch cleared (SCREEN, WIDTH) */
void qbrt_gfx_width8050_off(void);
/* Every cell a blank in attribute 7 (imgnew of a text image). */
void qbrt_gfx_cells_blank(qbrt_img *im);
/* The CLS methods on a page or image that is not the console (sub_cls). */
void qbrt_gfx_page_cls(int32_t method, uint32_t bg, int32_t passed);

static inline qbrt_img *qbrt_gfx_wp(void) { return &qbrt_gfx_imgs[qbrt_gfx_write_index]; }
static inline qbrt_img *qbrt_gfx_rp(void) { return &qbrt_gfx_imgs[qbrt_gfx_read_index]; }

/* palette_256 and palette_64 (libqb's startup tables, alpha set) and
 * restorepalette(): the default palette of a palette image. */
extern const uint8_t qbrt_file_qb64_pal[1024], qbrt_file_qb64ega_pal[256];
extern uint32_t qbrt_gfx_palette_256[256];
extern uint32_t qbrt_gfx_palette_64[64];
void qbrt_gfx_palettes_init(void);
void qbrt_gfx_restorepalette(qbrt_img *im);
/* The pixels of a palette image through its palette, as 0xAARRGGBB with the
 * alpha forced to 255 (the display ignores the palette's alpha). The buffer is
 * owned by the image and valid until the next call for it. NULL when out of
 * memory. */
const uint32_t *qbrt_gfx_display_pixels(qbrt_img *im);
/* The clock that picks the phase of the SCREEN 10 blink in
 * qbrt_gfx_display_pixels, in milliseconds (libqb's GetTicks()): the
 * monotonic platform clock. A test driver may point it elsewhere
 * (runtime/tests/gfx/mode10_blink.c). */
extern uint64_t (*qbrt_gfx_ticks_ms)(void);

/* Blend tables (init_blend in libqb.cpp). */
extern uint8_t *qbrt_gfx_cblend;
extern uint8_t *qbrt_gfx_ablend;

/* Write col over *o with libqb's software alpha blending (the switch in
 * pset(), pset_and_clip(), fast_boxfill() and the put_32 loops). */
static inline void qbrt_gfx_blendpx(uint32_t *o, uint32_t col) {
    uint32_t d;
    const uint8_t *cp;
    switch (col & 0xFF000000u) {
    case 0xFF000000u:
        *o = col;
        return;
    case 0:
        return;
    case 0x80000000u:
        *o = (((*o & 0xFEFEFEu) + (col & 0xFEFEFEu)) >> 1) + ((uint32_t)qbrt_gfx_ablend[(128 << 8) + (*o >> 24)] << 24);
        return;
    case 0x7F000000u:
        *o = (((*o & 0xFEFEFEu) + (col & 0xFEFEFEu)) >> 1) + ((uint32_t)qbrt_gfx_ablend[(127 << 8) + (*o >> 24)] << 24);
        return;
    default:
        d = *o;
        cp = qbrt_gfx_cblend + (col >> 24 << 16);
        *o = (uint32_t)cp[(col << 8 & 0xFF00) + (d & 255)] + ((uint32_t)cp[(col & 0xFF00) + (d >> 8 & 255)] << 8) +
             ((uint32_t)cp[(col >> 8 & 0xFF00) + (d >> 16 & 255)] << 16) +
             ((uint32_t)qbrt_gfx_ablend[(col >> 24) + (d >> 16 & 0xFF00)] << 24);
    }
}

/* pset() on the destination: no clipping; honours _DONTBLEND. */
static inline void qbrt_gfx_pset(qbrt_img *im, int32_t x, int32_t y, uint32_t col) {
    uint32_t *o;
    if (im->px8) {
        im->px8[(intptr_t)y * im->width + x] = (uint8_t)(col & im->mask);
        return;
    }
    o = im->px + ((intptr_t)y * im->width + x);
    if (im->alpha_disabled)
        *o = col;
    else
        qbrt_gfx_blendpx(o, col);
}

/* pset_and_clip() on the destination. */
static inline void qbrt_gfx_pset_clip(qbrt_img *im, int32_t x, int32_t y, uint32_t col) {
    if (x >= 0 && x < im->width && y >= 0 && y < im->height)
        qbrt_gfx_pset(im, x, y, col);
}

/* pset_and_clip() on the destination: clipped to the viewport. The _box form
 * takes the viewport's bounds, which a loop reads once instead of per pixel. */
static inline void qbrt_gfx_pset_box(qbrt_img *im, int32_t x, int32_t y, uint32_t col, int32_t x1, int32_t y1, int32_t x2,
                                     int32_t y2) {
    if (x >= x1 && x <= x2 && y >= y1 && y <= y2)
        qbrt_gfx_pset(im, x, y, col);
}

static inline void qbrt_gfx_pset_view(qbrt_img *im, int32_t x, int32_t y, uint32_t col) {
    if (x >= im->view_x1 && x <= im->view_x2 && y >= im->view_y1 && y <= im->view_y2)
        qbrt_gfx_pset(im, x, y, col);
}

/* The pixel a point maps to under VIEW and WINDOW, as the "resolve
 * coordinates" blocks of qb32_line, qb32_boxfill, sub_paint, GET and PUT
 * write it (qbr_float_to_long, then the viewport origin). */
static inline void qbrt_gfx_map(const qbrt_img *im, float x, float y, int32_t *ox, int32_t *oy) {
    if (im->clipping_or_scaling == 2) {
        *ox = qbrt_qbr_float_to_long(x * im->scaling_x + im->scaling_offset_x) + im->view_offset_x;
        *oy = qbrt_qbr_float_to_long(y * im->scaling_y + im->scaling_offset_y) + im->view_offset_y;
    } else if (im->clipping_or_scaling) {
        *ox = qbrt_qbr_float_to_long(x) + im->view_offset_x;
        *oy = qbrt_qbr_float_to_long(y) + im->view_offset_y;
    } else {
        *ox = qbrt_qbr_float_to_long(x);
        *oy = qbrt_qbr_float_to_long(y);
    }
}

/* qb32_boxfill on the destination, in the coordinates of VIEW and WINDOW
 * (qbrt_draw.c). */
void qbrt_gfx_boxfill(qbrt_img *wp, float x1f, float y1f, float x2f, float y2f, uint32_t col);

/* C++ float-to-int conversion as the x86-64 cvtt* instructions do it:
 * truncation, INT32_MIN when out of range. */
static inline int32_t qbrt_gfx_trunc(double v) {
    if (!(v > -2147483649.0 && v < 2147483648.0))
        return INT32_MIN;
    return (int32_t)v;
}

/* PNG codec (qbrt_stb.c): decode to w*h RGBA bytes, encode RGBA bytes to a
 * PNG file image of *len bytes; NULL on failure. Free results with
 * qbrt_png_free(). */
unsigned char *qbrt_png_decode(const unsigned char *data, int len, int *w, int *h);
unsigned char *qbrt_png_encode(const unsigned char *rgba, int w, int h, int *len);
void qbrt_png_free(void *p);

/* qbrt_imagefile.c: a NUL-terminated copy of s with the host's path separators
 * (filepath_fix_directory); a whole file read through platform.h, NULL when it
 * cannot be opened or read. Free both with free(). */
char *qbrt_gfx_fixed_path(const qbrt_str *s);
unsigned char *qbrt_gfx_read_file(const char *path, size_t *len);

/* qbrt_text.c: one entry of libqb's flat glyph tables, and a text image drawn
 * as 32-bit pixels, free()d by the caller (_SAVEIMAGE; _PUTIMAGE draws cells
 * by the same glyph tables). */
int qbrt_gfx_glyph_bit(int32_t fontheight, int ch, int64_t idx);
uint32_t *qbrt_gfx_text_pixels(const qbrt_img *im, int32_t *w, int32_t *h);
/* What a window shows of a text display page (cursor and flash by the clock
 * qbrt_gfx_ticks_ms), owned by qbrt_text.c and valid until the next call;
 * NULL when out of memory. */
const uint32_t *qbrt_gfx_text_window(const qbrt_img *im, int32_t *w, int32_t *h);
/* LOCATE's cursor arguments on a SCREEN page, for the images of the other pages:
 * passed as qbrt_locate's (4 the cursor, 8 and 16 the shape). */
void qbrt_gfx_link_cursor(const qbrt_img *wp, int32_t passed);
/* qbrt_gfx_window_cursor of a text page, and of an image INPUT is reading on. */
int qbrt_gfx_text_cursor_box(const qbrt_img *im, int32_t box[4]);
int qbrt_gfx_input_box(const qbrt_img *im, int32_t box[4]);
/* Automatic display while INPUT waits: on, giving what it was, and off again
 * after a last frame. */
int qbrt_gfx_autodisplay_on(void);
void qbrt_gfx_autodisplay_off(void);

extern const uint8_t qbrt_font8[256][8];
extern const uint8_t qbrt_font16[256][16];

#endif
