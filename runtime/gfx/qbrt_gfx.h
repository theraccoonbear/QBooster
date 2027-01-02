/*
 * qbrt_gfx.h - graphics API used by generated code: image handles, colour
 * functions, PSET/POINT, LINE, CIRCLE, PAINT, _PUTIMAGE, _PRINTSTRING, CLS and
 * LOCATE on the console.
 *
 * Each call mirrors the libqb function named in its comment (QB64-PE 4.5.0,
 * internal/c/libqb.cpp), including the `passed` bit mask that tells which
 * optional arguments the program gave. Behaviour is pinned by the cases in
 * conformance/gfx_*.bas. 32-bit and palette images are drawn on; text images
 * (SCREEN 0 pages, the console, _NEWIMAGE mode 0) answer the handle, size and
 * colour queries.
 */
#ifndef QBRT_GFX_H
#define QBRT_GFX_H

#include <stdint.h>

struct qbrt_str;

/* ---- image handles (func__newimage, sub__freeimage, sub__dest, ...) ---- */

int32_t qbrt_newimage(int32_t w, int32_t h, int32_t bpp, int32_t passed); /* passed: 1 = bpp */
void qbrt_freeimage(int32_t i, int32_t passed);                          /* passed: 1 = handle */
/* _COPYIMAGE (func__copyimage): a new handle, -1 for a mode other than the
 * image's (error 5), 0 for an invalid handle. passed: 1 = mode */
int32_t qbrt_copyimage(int32_t i, int32_t mode, int32_t passed);
void qbrt_dest(int32_t i);
void qbrt_source(int32_t i);
int32_t qbrt_dest_get(void);   /* _DEST */
int32_t qbrt_source_get(void); /* _SOURCE */
int32_t qbrt_console(void);    /* _CONSOLE */
void qbrt_console_show(int32_t on); /* _CONSOLE ON / OFF: console output is unaffected (conformance/console_state.bas) */
int32_t qbrt_display_get(void);  /* _DISPLAY (the function) */

/* ---- the screen (docs/adr/1041-*.md) ------------------------------------ */

/* Called first by a $CONSOLE (windowed) or $SCREENHIDE program, and by a
 * program without $CONSOLE (windowed, no console): a windowed program starts
 * with _DEST and _SOURCE on SCREEN 0 page 0, not the console
 * (conformance/win_screen_handles.bas); without a console there is no
 * console image, _CONSOLE is -1 and the first _NEWIMAGE is -10
 * (conformance/win_noconsole.bas). */
void qbrt_gfx_startup(int32_t windowed, int32_t screen_hide, int32_t console);
/* 0 in a program without $CONSOLE */
int qbrt_gfx_has_console(void);
/* SCREEN handle (qbg_screen, custom screen path): the image becomes the
 * screen, _DEST and _SOURCE; the previous pages are freed, a previous custom
 * screen is kept as an ordinary image. A mode number fails fast. */
void qbrt_screen(int32_t mode, int32_t colorswitch, int32_t apage, int32_t vpage, int32_t erase, int32_t passed);
void qbrt_pcopy(int32_t src, int32_t dst);
/* _DISPLAY statement (sub__display): nothing with $SCREENHIDE; otherwise
 * automatic display ends and a 32-bit display page goes to
 * qbrt_plat_present_frame. */
void qbrt_display(void);
void qbrt_autodisplay(void);         /* _AUTODISPLAY statement */
int32_t qbrt_autodisplay_get(void);  /* _AUTODISPLAY function: -1 or 0 */
/* _SCREENSHOW (sub__screenshow): ends $SCREENHIDE, so _DISPLAY presents. */
void qbrt_screenshow(void);
/* For a window backend: 1 when the program has a shown window, with the
 * pixels and size of the display page (a text page drawn as libqb's display
 * does, with its cursor and flash by the clock, ADR-1655); *autodisplay is 1
 * while automatic display is on. 0 otherwise ($CONSOLE:ONLY, $SCREENHIDE). */
int qbrt_gfx_window_page(const uint32_t **px, int *w, int *h, int *autodisplay);
/* The text cursor of that page in its pixels, x, y, width, height of the cell,
 * at either half of its blink; 0 when it shows none: on an image there is one
 * only while INPUT reads there. */
int qbrt_gfx_window_cursor(int32_t box[4]);

/* END's "Press any key to continue" on the display page of a shown window (sub_end);
 * 0 with nothing printed when there is no shown window. */
int qbrt_gfx_end_prompt(void);

/* ---- the window (qbrt_window.c) ------------------------------------------ */

/* _FULLSCREEN statement (sub__fullscreen): method 0 none, 1 _OFF, 2 _STRETCH,
 * 3 _SQUAREPIXELS, 4 OFF; passed 1 = _SMOOTH. A request the backend has not
 * applied is what the function reads (conformance/win_fullscreen*.bas). */
void qbrt_fullscreen(int32_t method, int32_t passed);
int32_t qbrt_fullscreen_get(void); /* _FULLSCREEN function: 0, 1 or 2 */
int32_t qbrt_desktopwidth(void);   /* _DESKTOPWIDTH */
int32_t qbrt_desktopheight(void);  /* _DESKTOPHEIGHT */
int32_t qbrt_smooth_get(void);   /* _SMOOTH function: -1 after _FULLSCREEN ..., _SMOOTH */
int32_t qbrt_exit_get(void);       /* _EXIT (func__exit) */
void qbrt_resize(int mode);        /* $RESIZE:ON, STRETCH or SMOOTH (QBRT_RESIZE_*), at startup */
/* _RESIZE statement (sub__resize): on_off 0 no word, 1 ON, 2 OFF; stretch_smooth
 * 0 no word, 1 _STRETCH, 2 _SMOOTH (docs/adr/1701-*.md) */
void qbrt_resize_set(int32_t on_off, int32_t stretch_smooth);
int32_t qbrt_resize_get(void);     /* _RESIZE function: -1 once for the resizes since the last */
int32_t qbrt_resizewidth(void);    /* _RESIZEWIDTH: the window's width at the last resize, 0 before one */
int32_t qbrt_resizeheight(void);   /* _RESIZEHEIGHT */
int32_t qbrt_scaledwidth(void);    /* _SCALEDWIDTH: the screen's width as shown in the window */
int32_t qbrt_scaledheight(void);   /* _SCALEDHEIGHT */
/* For a backend without a window of its own: how many window pixels a screen
 * pixel takes in the window that _SCALEDWIDTH and _SCALEDHEIGHT describe. */
void qbrt_gfx_window_scale(float *x_scale, float *y_scale);
/* Gives the window the size that the frame and the _RESIZE state ask for
 * (docs/adr/1701-*.md), for a backend about to show a frame of automatic display. */
void qbrt_gfx_window_settle(void);
void qbrt_mouseshow(void);         /* _MOUSESHOW: no cursor to show headless */
float qbrt_mousex(void);           /* _MOUSEX */
float qbrt_mousey(void);           /* _MOUSEY */

/* The PNG file _SAVEIMAGE writes for w*h pixels 0xAARRGGBB (rows top to
 * bottom), *len bytes; NULL on failure, else free it with qbrt_png_free().
 * Backends use it to write presented frames (docs/adr/1047-*.md). */
unsigned char *qbrt_png_encode_argb(const uint32_t *px, int w, int h, int *len);
void qbrt_png_free(void *p);

int32_t qbrt_width(int32_t i, int32_t passed);
int32_t qbrt_height(int32_t i, int32_t passed);
int32_t qbrt_pixelsize(int32_t i, int32_t passed); /* _PIXELSIZE (func__pixelsize): 0 text, 1 palette, 4 32-bit */
/* PRINT: 1 when the destination is the console (the text goes to the stream),
 * 0 for any other page or image (the text goes through its cursor with the
 * qbrt_gfx_page_* calls). */
int qbrt_gfx_print_to_console(void);
/* INPUT and LINE INPUT on such a page or image (qbrt_lineedit.c). A statement begins,
 * draws or removes the box cursor of a graphics image (on: drawn, by its blink),
 * draws the page again as it was at the start with len characters typed, and ends,
 * with a new line or not. */
void qbrt_gfx_input_begin(void);
void qbrt_gfx_input_cursor(int on);
void qbrt_gfx_input_redraw(const char *s, int32_t len);
void qbrt_gfx_input_end(int newline);
/* qbs_print on the destination when it is not the console: the text through
 * the cursor, then a new line when finish is set. */
void qbrt_gfx_page_print(const char *s, int32_t len, int finish);
/* makefit: a new row first when an item of len characters does not fit. */
void qbrt_gfx_page_makefit(int32_t len);
/* tab(): PRINT's ',' on the destination. */
void qbrt_gfx_page_tab(void);
void qbrt_blend(int32_t i, int32_t passed);       /* _BLEND statement */
void qbrt_dontblend(int32_t i, int32_t passed);   /* _DONTBLEND statement */
int32_t qbrt_blend_get(int32_t i, int32_t passed); /* _BLEND function */

/* _MEMIMAGE (func__memimage): the pixels of an image as a _MEM block; passed:
 * 1 = handle (else the _DEST image). The block lives until the image is freed.
 * Error 258 for an invalid handle (an invalid block). */
struct qbrt_mem qbrt_memimage(int32_t i, int32_t passed);

/* ---- drawing state (qbg_sub_color, sub__printmode, sub__font, func__font) */

/* passed: 1 = foreground, 2 = background, 4 = border, 8 = image */
void qbrt_color(uint32_t fg, uint32_t bg, uint32_t border, int32_t i, int32_t passed);
/* CLS (sub_clsDest, sub_cls); passed: 1 = method, 2 = background, 4 = dest. */
void qbrt_cls(int32_t method, uint32_t bg, int32_t dest, int32_t passed);
/* LOCATE (qbg_sub_locate); passed: 1 = row, 2 = column, 4 = cursor, 8 = start,
 * 16 = stop. */
void qbrt_locate(int32_t row, int32_t column, int32_t cursor, int32_t start, int32_t stop, int32_t passed);
/* CSRLIN and POS(n) (func_csrlin, func_pos). */
int32_t qbrt_csrlin(void);
int32_t qbrt_pos(int32_t ignore);
/* SCREEN(row, column[, colorflag]) (func_screen). */
uint32_t qbrt_screen_fn(int32_t y, int32_t x, int32_t returncol, int32_t passed);
/* WIDTH [columns] [, rows] (qbsub_width; conformance/console_width): the
 * console page is 80 by 25; any other size switches the program to a text
 * page (not implemented), a size below 1 and a call with neither value is
 * error 5. passed: 1 = columns, 2 = rows; the other two arguments are
 * accepted and ignored. */
void qbrt_width_set(int32_t columns, int32_t rows, int32_t a, int32_t b, int32_t passed);
/* WIDTH #file [, columns]: error 5 whatever the file (conformance/console_width_file) */
void qbrt_width_file(int32_t fileno, int32_t columns, int32_t passed);
/* VIEW PRINT [top TO bottom] (conformance/console_view_print); passed: 3 with a range */
void qbrt_view_print(int32_t top, int32_t bottom, int32_t passed);
/* The write page's text cursor for TAB and SPC: sets *column (cursor_x, a held
 * cursor included) and *width (characters per row) and returns 0; on an image
 * narrower than one character, reports "<what> on an image narrower than one
 * character" as not implemented and returns -1. */
int32_t qbrt_gfx_text_cursor(const char *what, int32_t *column, int32_t *width);
/* mode: 1 = _FILLBACKGROUND, 2 = _KEEPBACKGROUND, 3 = _ONLYBACKGROUND; passed: 1 = image */
void qbrt_printmode(int32_t mode, int32_t i, int32_t passed);
void qbrt_font_set(int32_t f, int32_t i, int32_t passed); /* passed: 1 = image */
int32_t qbrt_font_get(int32_t i, int32_t passed);
/* qbrt_font.c: _MAPUNICODE unicode TO ascii and _MAPUNICODE(ascii); _FONTWIDTH, _FONTHEIGHT
 * (passed: 1 = a font handle); _LOADFONT (passed: 1 = requirements, 2 = font index) and
 * _FREEFONT. A readable font file is reported as not implemented (#336). */
void qbrt_mapunicode(int32_t unicode, int32_t ascii);
int32_t qbrt_mapunicode_get(int32_t ascii);
int32_t qbrt_fontwidth(int32_t f, int32_t passed);
int32_t qbrt_fontheight(int32_t f, int32_t passed);
int32_t qbrt_loadfont(struct qbrt_str *name, int32_t size, struct qbrt_str *req, int32_t index, int32_t passed);
void qbrt_freefont(int32_t f);
/* _DEFAULTCOLOR, _BACKGROUNDCOLOR (func__defaultcolor, func__backgroundcolor). passed: 1 = image */
uint32_t qbrt_defaultcolor(int32_t i, int32_t passed);
uint32_t qbrt_backgroundcolor(int32_t i, int32_t passed);
/* _PRINTMODE function (func__printmode): 1 keep, 2 only, 3 fill. passed: 1 = image */
int32_t qbrt_printmode_get(int32_t i, int32_t passed);

/* ---- colour functions --------------------------------------------------- */

/* PALETTE [attribute, colour] (qbg_palette); passed 0 restores the default
 * palette. _PALETTECOLOR (sub__palettecolor, func__palettecolor) and
 * _COPYPALETTE (sub__copypalette); passed: 1 = image (_PALETTECOLOR), 1 =
 * source and 2 = destination (_COPYPALETTE) */
void qbrt_palette(uint32_t attribute, uint32_t col, int32_t passed);
void qbrt_palettecolor_set(int32_t n, uint32_t c, int32_t i, int32_t passed);
uint32_t qbrt_palettecolor(int32_t n, int32_t i, int32_t passed);
void qbrt_copypalette(int32_t i, int32_t i2, int32_t passed);

/* _RGB / _RGBA (func__rgb, func__rgba): nearest palette entry on a palette
 * image, packed colour on a 32-bit one. passed: 1 = image */
uint32_t qbrt_rgb(int32_t r, int32_t g, int32_t b, int32_t i, int32_t passed);
uint32_t qbrt_rgba(int32_t r, int32_t g, int32_t b, int32_t a, int32_t i, int32_t passed);

/* _RGB32 / _RGBA32 / _RED32 ... (func__rgb32 overloads in libqb/include/graphics.h) */
static inline uint32_t qbrt_clamp_component(int32_t v) {
    return v < 0 ? 0u : v > 255 ? 255u : (uint32_t)v;
}
static inline uint32_t qbrt_rgb32_4(int32_t r, int32_t g, int32_t b, int32_t a) {
    return (qbrt_clamp_component(a) << 24) | (qbrt_clamp_component(r) << 16) | (qbrt_clamp_component(g) << 8) |
           qbrt_clamp_component(b);
}
static inline uint32_t qbrt_rgb32_3(int32_t r, int32_t g, int32_t b) {
    return 0xFF000000u | (qbrt_clamp_component(r) << 16) | (qbrt_clamp_component(g) << 8) | qbrt_clamp_component(b);
}
static inline uint32_t qbrt_rgb32_2(int32_t i, int32_t a) {
    uint32_t c = qbrt_clamp_component(i);
    return (qbrt_clamp_component(a) << 24) | (c << 16) | (c << 8) | c;
}
static inline uint32_t qbrt_rgb32_1(int32_t i) {
    uint32_t c = qbrt_clamp_component(i);
    return 0xFF000000u | (c << 16) | (c << 8) | c;
}
static inline uint32_t qbrt_rgba32(int32_t r, int32_t g, int32_t b, int32_t a) {
    return qbrt_rgb32_4(r, g, b, a);
}
static inline int32_t qbrt_alpha32(uint32_t c) { return (int32_t)(c >> 24); }
static inline int32_t qbrt_red32(uint32_t c) { return (int32_t)((c >> 16) & 0xFF); }
static inline int32_t qbrt_green32(uint32_t c) { return (int32_t)((c >> 8) & 0xFF); }
static inline int32_t qbrt_blue32(uint32_t c) { return (int32_t)(c & 0xFF); }

/* ---- drawing ------------------------------------------------------------ */

/* PSET (sub_pset). passed: 1 = STEP, 2 = colour */
void qbrt_pset(float x, float y, uint32_t col, int32_t passed);
/* PRESET (sub_preset): PSET in the background colour unless one is given. passed as for qbrt_pset. */
void qbrt_preset(float x, float y, uint32_t col, int32_t passed);
/* VIEW [[SCREEN] (x1, y1)-(x2, y2) [, [fill] [, border]]] (qbg_sub_view).
 * passed: 1 = the rectangle, 2 = SCREEN, 4 = fill colour, 8 = border colour;
 * without the rectangle the viewport is the whole image and error 5 follows
 * from SCREEN, fill or border. */
void qbrt_view(int32_t x1, int32_t y1, int32_t x2, int32_t y2, uint32_t fillcolor, uint32_t bordercolor, int32_t passed);
/* WINDOW [[SCREEN] (x1, y1)-(x2, y2)] (qbg_sub_window). passed: 1 = the
 * rectangle, 2 = SCREEN. */
void qbrt_window(float x1, float y1, float x2, float y2, int32_t passed);
/* PMAP(coordinate, option) (func_pmap), option 0 to 3. */
float qbrt_pmap(float val, int32_t option);
/* POINT (func_point). passed 1: POINT(x, y), the pixel of the source, or -1
 * off the image; passed 0: POINT(x) for x 0 to 3, the graphics cursor of the
 * destination (error 5 for another x or a text destination) */
double qbrt_point(float x, float y, int32_t passed);
/* LINE (sub_line). bf: 0 line, 1 B, 2 BF. passed: 1 = first point,
 * 4 = STEP on the first point, 2 = STEP on the second, 8 = colour, 16 = style */
void qbrt_line(float x1, float y1, float x2, float y2, uint32_t col, int32_t bf, uint32_t style, int32_t passed);
/* CIRCLE (sub_circle). passed: 1 = STEP, 2 = colour, 4 = start, 8 = end,
 * 16 = aspect. A negative start or end draws a line from the centre to that
 * end of the arc; either beyond 2*pi after that is error 5. */
void qbrt_circle(double x, double y, double r, uint32_t col, double start, double end, double aspect, int32_t passed);
/* PAINT with a colour (sub_paint, numeric overload). passed: 1 = STEP,
 * 2 = colour, 4 = border, 8 = background (error 5 with a colour). */
void qbrt_paint(float x, float y, uint32_t fillcol, uint32_t bordercol, struct qbrt_str *background, int32_t passed);
/* PAINT with a tile pattern string (sub_paint, qbs* overload); the
 * background string is ignored, as in libqb. passed as for qbrt_paint. */
void qbrt_paint_tile(float x, float y, struct qbrt_str *fill, uint32_t bordercol, struct qbrt_str *background,
                     int32_t passed);
/* DRAW (sub_draw): the command string of QuickBASIC's graphics macro language.
 * A text destination is error 5, as is a bad command; the graphics cursor and
 * the colour set by C and P stay as the command left them up to the error. */
void qbrt_draw(struct qbrt_str *commands);
/* VARPTR$(variable) (func_varptr_helper): a 3 byte string naming a variable for
 * the "=" and X commands of DRAW and PLAY. type is the type byte (3 for a string),
 * p the address of the variable (of the qbrt_str * for a string; of the bytes of a
 * STRING * n, fixlen long). The 16-bit offset in the string is a handle for p. */
struct qbrt_str *qbrt_varptr_str(int32_t type, void *p, int32_t fixlen);
/* What the 3 bytes at ref name, for DRAW and PLAY: the number of a numeric
 * variable (play: as PLAY reads it, which takes a _BIT * n too), and the bytes a
 * string holds now. 0 when they name no variable of the type they give. */
int qbrt_varptr_num(const uint8_t *ref, int play, long double *v);
int qbrt_varptr_bytes(const uint8_t *ref, const uint8_t **bytes, int32_t *len);
/* The variable at p is gone: what VARPTR$ made of it names nothing from now on.
 * qbrt_varptr_used: VARPTR$ has made a string. */
void qbrt_varptr_drop(const void *p);
extern int qbrt_varptr_used;
/* _PUTIMAGE (sub__putimage). passed: 1 = (dx1,dy1), 2 = STEP on it,
 * 4 = (dx2,dy2), 16 = STEP on it, 8 = source, 32 = destination,
 * 64 = (sx1,sy1), 256 = STEP on it, 512 = (sx2,sy2), 1024 = STEP on it,
 * 128 = _SMOOTH (ignored by software images, as in libqb) */
void qbrt_putimage(double dx1, double dy1, double dx2, double dy2, int32_t src, int32_t dst, double sx1, double sy1,
                   double sx2, double sy2, int32_t passed);
/* GET (x1, y1)-(x2, y2), array and PUT (x, y), array (sub_graphics_get,
 * sub_graphics_put): base and len are the bytes from the array element given
 * to the end of the array, w the width of its numbers in bytes (the buffer
 * holds little-endian numbers on any host). GET passed: 1 = STEP on the first
 * point, 2 = STEP on the second, 4 = colour of pixels off the image. PUT
 * option: 0 none, 1 PSET, 2 PRESET, 3 AND, 4 OR, 5 XOR; passed: 1 = STEP,
 * 2 = _CLIP, 4 = colour left out. */
void qbrt_graphics_get(float x1, float y1, float x2, float y2, void *base, int64_t len, int32_t w, uint32_t mask,
                       int32_t passed);
void qbrt_graphics_put(float x, float y, void *base, int64_t len, int32_t w, int32_t option, uint32_t mask,
                       int32_t passed);
/* PALETTE USING array (sub_paletteusing): base and len as for GET, bits 16
 * for an INTEGER array, 32 for a LONG one. */
void qbrt_palette_using(const void *base, int64_t len, int32_t bits);
/* _PRINTSTRING (sub__printstring) with the built-in fonts 8, 14 and 16.
 * passed: 1 = STEP, 2 = image */
void qbrt_printstring(float x, float y, struct qbrt_str *text, int32_t i, int32_t passed);

/* ---- image files (qbrt_imagefile.c, ADR-1042) --------------------------- */

/* _LOADIMAGE (func__loadimage): PNG into a 32-bit image, -1 on failure.
 * passed: 1 = mode, 2 = requirements */
int32_t qbrt_loadimage(struct qbrt_str *name, int32_t bpp, struct qbrt_str *req, int32_t passed);
/* _SAVEIMAGE (sub__saveimage): a 32-bit image as PNG. passed: 1 = handle, 2 = requirements */
void qbrt_saveimage(struct qbrt_str *name, int32_t handle, struct qbrt_str *req, int32_t passed);

#endif
