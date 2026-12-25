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
- `PALETTE` (without `USING`), `_PALETTECOLOR` (statement and function) and `_COPYPALETTE` are new; `_PALETTECOLOR` as a function is a LONG, as in qb64pe's table of built-in functions.
- Phase plan (issue #580): 1 modes 13 and 256 (done, #582); 2 the other `_NEWIMAGE` depths (the legacy modes 1, 2, 7 to 12: masks, `COLOR` and `PALETTE` ranges, tile masking, mode 10 display palette; cases `gfx_pal_modes_*`); 3 `SCREEN mode` and pages (done: `SCREEN` with mode, active and visual page, `PCOPY`, SCREEN 0 round trips; cases `gfx_screen_modes`, `gfx_screen_pages`, `gfx_screen_text`); 4 text on graphics images (PRINT, LOCATE, CLS cells); 5 `PALETTE USING` and `GET`/`PUT`.

## Consequences

- `_NEWIMAGE` with 0, 1, 2 or 7 to 12 still fails fast until phase 2. `PALETTE` on a text page follows qb64pe (EGA colour 0 to 63); on other modes it is error 5 until the modes exist.
- A `PALETTE` entry has alpha 0, so a `_PUTIMAGE` of such an index onto a 32-bit image writes a pixel of alpha 0 (qb64pe does the same); `_PALETTECOLOR` writes the alpha it is given.
- `PAINT` on a palette image keeps the unbounded breadth-first fill of the 32-bit code; libqb's fixed 65536-node rings are not reproduced (read from libqb.cpp, not exercised).
- The 32-bit `_PUTIMAGE` loops now index instead of using pointers; the SSS render and playthrough checks and a frame-cost measurement guard the change (see the pull request).

## Evidence

- `conformance/gfx_pal_image.bas`, `gfx_pal_pset.bas`, `gfx_pal_line.bas`, `gfx_pal_circle.bas`, `gfx_pal_paint.bas`, `gfx_pal_cls_color.bas`, `gfx_pal_palette.bas`, `gfx_pal_putimage.bas`, `gfx_pal_copyimage.bas`, `gfx_pal_mem.bas`, `gfx_pal_save.bas`, blessed from qb64pe 4.5.0 in the container; `conformance/failfast/newimage_mode.bas`.
