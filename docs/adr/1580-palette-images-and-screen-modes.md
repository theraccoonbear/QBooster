# ADR-1580: Palette images and SCREEN modes

- **Status:** Accepted
- **Date:** 2026-12-25
- **Related:** issue #580; #334, #335, #549; ADR-0016, ADR-1047, ADR-1049

## Context

The runtime drew on 32-bit images only; `_NEWIMAGE` with another mode and `SCREEN` with a mode number failed fast. Classic QuickBASIC programs (qtrek: SCREEN 13; Mars-Rescue: SCREEN 7) draw on palette images.

QB64-PE 4.5.0 (`internal/c/libqb.cpp`, read; behaviour established by the blessed cases below) stores every palette mode (1, 2, 7 to 13 and 256) as one byte per pixel in an image with `bytes_per_pixel` 1 and a `mask` of `(1 << bits_per_pixel) - 1`, and a 256-entry `uint32` palette per image (`imgframe`, `restorepalette`). `pset`, `point`, the line and box fills, `CIRCLE`, `PAINT` and `CLS` store `colour & mask` with no blending. `PALETTE attr, colour` on modes 13 and 256 takes 6 bits per channel and stores an entry without alpha (`qbg_palette`); `_PALETTECOLOR` stores the value given and reads it back with alpha 255. `_PUTIMAGE` copies a palette source to a palette destination by index and to a 32-bit destination through the source palette, with no blending; a 32-bit source onto a palette destination is error 5.

## Decision

- `qbrt_img` gains `px8` (one byte per pixel; `px` is NULL for these images), `mask`, a 256-entry `pal` (text images use the first 16) and `conv`, a buffer for the display conversion. `px8 != NULL` is the test for a palette image; the 32-bit paths are untouched apart from that test in `qbrt_gfx_pset` and the copy loops.
- `palette_256` and `palette_64` are built at first use from the byte tables copied from libqb (`runtime/gfx/qbrt_palette_data.c`); `qbrt_gfx_restorepalette` ports `restorepalette` for every mode.
- A palette display page is presented through `qbrt_gfx_display_pixels`: each pixel through the palette, alpha forced to 255, into the image's `conv` buffer, on every present (`_DISPLAY`, the window page of a backend). The conversion is one pass over the image at the moment a frame is shown, so its cost is proportional to the size of the displayed image and to the frame rate, never to the number of drawing calls. `_SAVEIMAGE` writes the palette entries as they are, alpha included, as libqb does.
- `_PUTIMAGE` copies through one per-pixel transfer for every depth combination (`xfer` in `qbrt_putimage.c`): 32-bit onto 32-bit blends as before, palette onto palette copies the index, palette onto 32-bit reads the palette; an index equal to the source's clear colour is skipped (the clear colour of a palette image is -1 until `_CLEARCOLOR`, #335).
- `COLOR`, `CLS`, `PAINT` and `PSET` follow `qbg_sub_color`, `sub_cls`, `sub_paint` and `pset` for modes 13 and 256: a colour past 255 is error 5 for `COLOR` and `CLS`, masked for drawing.
- `PALETTE`, `PALETTE USING`, `_PALETTECOLOR` (statement and function) and `_COPYPALETTE` are new; `_PALETTECOLOR` as a function is a LONG, as in qb64pe's table of built-in functions. `PALETTE USING` (`sub_paletteusing`) calls the `PALETTE` code for each entry up to the destination's mask (65535 on a text page), so its ranges and errors are `PALETTE`'s; the array must be INTEGER or LONG (qb64pe's compile-time check and message), LONG in modes 11 to 13 and 256.
- `GET` and `PUT` with coordinates (`sub_graphics_get`, `sub_graphics_put`) are ported in `qbrt_getput.c` for every depth, 32-bit included, since one function serves them all. The compiler hands GET and PUT to the graphics form when `(` or `STEP` follows the keyword (qb64pe's `secondargmustbe`), and passes the array's bytes from the element given to its end, with the width of its numbers. The runtime reads and writes them through a little-endian copy (`qbrt_le_copy`), so the array holds qb64pe's byte layout on a big-endian host too (ADR-1431). libqb's quirks are kept: the static `col2` written as the last byte of a 2-bit row whose width is not a multiple of 4, the size check that undercounts such rows, PRESET masked to the mode.
- `POINT(n)` (`func_point` without its second argument) reads the write page's graphics cursor; without `WINDOW` (#334) 2 and 3 are the unrounded 0 and 1.
- `_NEWIMAGE` with mode 0, or without a mode on a text destination, makes a text image like the SCREEN 0 pages (`imgnew` mode 0); `_PIXELSIZE` (`func__pixelsize`) is new.
- `_MEMIMAGE` without a handle reports, as its IMAGE field, the handle of the last call that had one (`func__memimage` keeps it in a static), 0 before any.
- `_PUTIMAGE` with the same source and destination follows `sub__putimage`: it puts a `func__copyimage` copy and frees it, passing the destination's index where a handle is expected, so a page given by number is put onto itself while an image handle -k names SCREEN page k (made if missing) and leaves the image unchanged, and without a destination argument the copy is of page 0.
- Phase plan (issue #580): 1 modes 13 and 256 (done, #582); 2 the other `_NEWIMAGE` depths (done, #586: the legacy modes 1, 2, 7 to 12: masks, `COLOR` and `PALETTE` ranges, tile masking, mode 10 display palette; cases `gfx_pal_modes_*`); 3 `SCREEN mode` and pages (done, #588: `SCREEN` with mode, active and visual page, `PCOPY`, SCREEN 0 round trips; cases `gfx_screen_modes`, `gfx_screen_pages`, `gfx_screen_text`); 4 text on graphics images (PRINT, LOCATE, CLS cells); 5 `PALETTE USING`, `GET`/`PUT` with coordinates, `POINT(n)`, `_PIXELSIZE`, `_NEWIMAGE` text images, `_MEMIMAGE` of a page, `_PUTIMAGE` onto the same image, `_SAVEIMAGE` of a palette display page.

## Consequences

- `PALETTE` on a text page follows qb64pe (EGA colour 0 to 63).
- A 2-bit `GET` row longer than libqb's size check allows makes libqb write past the end of the array; qbooster stops at the array's end.
- The SCREEN 10 blink cannot be blessed: qb64pe's frames depend on the wall clock. Its evidence is libqb's formula (`pal_mode10[(GetTicks() & 512) ? 1 : 0][pal[i + 4]]` for entries 0 to 3, in the display code) and `runtime/tests/gfx/mode10_blink.c`, which points `qbrt_gfx_ticks_ms` at a clock of its own and checks the presented pixels of every attribute and value at times in both phases (run by `scripts/headless-output-test.sh`). libqb's `GetTicks()` counts from program start while the runtime's clock has an arbitrary origin, so the phase of the first half second differs (#603).
- A `PALETTE` entry has alpha 0, so a `_PUTIMAGE` of such an index onto a 32-bit image writes a pixel of alpha 0 (qb64pe does the same); `_PALETTECOLOR` writes the alpha it is given.
- `PAINT` on a palette image keeps the unbounded breadth-first fill of the 32-bit code; libqb's fixed 65536-node rings are not reproduced (read from libqb.cpp, not exercised).
- The 32-bit `_PUTIMAGE` loops now index instead of using pointers; the SSS render and playthrough checks and a frame-cost measurement guard the change (see the pull request).

## Evidence

- `conformance/gfx_pal_image.bas`, `gfx_pal_pset.bas`, `gfx_pal_line.bas`, `gfx_pal_circle.bas`, `gfx_pal_paint.bas`, `gfx_pal_cls_color.bas`, `gfx_pal_palette.bas`, `gfx_pal_putimage.bas`, `gfx_pal_copyimage.bas`, `gfx_pal_mem.bas`, `gfx_pal_save.bas`, blessed from qb64pe 4.5.0 in the container.
- Phase 5: `conformance/gfx_palette_using.bas`, `gfx_getput_pal13.bas`, `gfx_getput_pal_modes.bas`, `gfx_getput_32.bas`, `gfx_point_cursor.bas`, `gfx_pixelsize.bas`, `gfx_newimage_text.bas`, `gfx_pal_memimage_page.bas`, `gfx_pal_putimage_self.bas`, `gfx_pal_save_default.bas`, blessed from qb64pe 4.5.0 in the container; `conformance/errors/palette_using_*.bas`, `getput_gfx_*.bas`; `conformance/failfast/memimage_text.bas`; `runtime/tests/gfx/mode10_blink.c` for the blink.
