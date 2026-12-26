/*
 * qbrt_gfx_internal.h - image store shared by the runtime/gfx sources.
 *
 * The layout follows libqb's img_struct (QB64-PE 4.5.0,
 * libqb/include/graphics.h), reduced to what the implemented statements
 * read. VIEW and WINDOW are not implemented, so every image's clipping
 * rectangle is the whole image.
 */
#ifndef QBRT_GFX_INTERNAL_H
#define QBRT_GFX_INTERNAL_H

#include "qbrt_gfx.h"

#include <stdint.h>

typedef struct qbrt_img {
    uint8_t valid;
    uint8_t text;    /* SCREEN 0 style text surface (no pixels) */
    uint8_t console; /* the console image */
    uint8_t screen;  /* a SCREEN page: cannot be freed (IMG_SCREEN) */
    uint8_t alpha_disabled;
    uint8_t print_mode; /* 1 keep background, 2 only background, 3 fill */
    int32_t width, height;
    int32_t compatible_mode; /* 0 text, 13, 256 (palette), 32 */
    uint32_t color, background_color, draw_color;
    uint32_t font; /* 8, 14, 16 */
    int32_t transparent_color;
    float x, y; /* graphics cursor (STEP) */
    double draw_ta, draw_scale; /* DRAW's TA angle and S scale, kept per image */
    uint32_t *px;     /* 32-bit pixels, 0xAARRGGBB, rows top to bottom */
    uint8_t *px8;     /* palette images: one byte per pixel, rows top to bottom */
    uint32_t mask;    /* palette images: the highest pixel value */
    uint32_t pal[256]; /* palette images: 0xAARRGGBB per index; text images: the first 16 */
    uint32_t *conv;             /* palette images: the display conversion buffer */
    struct qbrt_mem_lock *lock; /* _MEMIMAGE: the lock of the block, made on first use */
    int64_t lock_id;            /* its id when made: non-zero once tagged */
} qbrt_img;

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

extern const uint8_t qbrt_font8[256][8];
extern const uint8_t qbrt_font16[256][16];

#endif
