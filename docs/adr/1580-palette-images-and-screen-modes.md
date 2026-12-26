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
- Text (phase 4). Every image carries libqb's text state: `cursor_x`, `cursor_y`, `top_row`, `bottom_row`, `holding_cursor` and LOCATE's cursor values, set as `imgframe` and `selectfont` set them (`bottom_row` one row above the last). A text image keeps `cells`, libqb's `offset` layout for a mode 0 image: a character byte and an attribute byte per cell, rows top to bottom, initialised to 32 and 7. This one store serves PRINT and CLS on SCREEN 0 pages and `_NEWIMAGE(w, h, 0)` images, `_MEMIMAGE` of a text image, `PCOPY` and `_COPYIMAGE` of text pages, the tile `PAINT` on a text page, and `SCREEN(row, col[, colorflag])` (#590). `runtime/gfx/qbrt_text.c` ports `printchr` (built-in fonts), `newline`, `makefit`, `tab`, `qbs_print`, `qbg_sub_locate`, `func_csrlin`, `func_pos`, `qbg_sub_view_print` and `sub_cls` for every destination but the console, whose PRINT, LOCATE and CLS keep writing the stream. The console uses the same cursor fields, which only VIEW PRINT and `_FONT` change there, so `console_row` is gone.
- PRINT follows the code qb64pe generates (`xprint`): `makefit` then `qbs_print(item, 0)` per item, `tab()` for `,`, `qbs_print(nothing, 1)` at the end. `WRITE`, `PRINT USING`, `FILES`' path and free-space lines and INPUT's prompt call `qbs_print` without `makefit` (`xwrite`, the USING path, `sub_files`, `qbs_input`'s callers), so the runtime has `qbrt_print_raw` for them and the INPUT prompt is emitted through it.
- Phase plan (issue #580): 1 modes 13 and 256 (done, #582); 2 the other `_NEWIMAGE` depths (the legacy modes 1, 2, 7 to 12: masks, `COLOR` and `PALETTE` ranges, tile masking, mode 10 display palette; cases `gfx_pal_modes_*`); 3 `SCREEN mode` and pages (done: `SCREEN` with mode, active and visual page, `PCOPY`, SCREEN 0 round trips; cases `gfx_screen_modes`, `gfx_screen_pages`, `gfx_screen_text`); 4 text on graphics and text images (done: PRINT, `_PRINTSTRING` on text images, LOCATE, CSRLIN, POS, TAB, SPC, VIEW PRINT, CLS methods, character cells); 5 `PALETTE USING` and `GET`/`PUT`.

## Consequences

- `_NEWIMAGE` with 1, 2 or 7 to 12 failed fast until phase 2, and with 0 until phase 4, which makes it a text image. `PALETTE` on a text page follows qb64pe (EGA colour 0 to 63); on other modes it is error 5 until the modes exist.
- A `PALETTE` entry has alpha 0, so a `_PUTIMAGE` of such an index onto a 32-bit image writes a pixel of alpha 0 (qb64pe does the same); `_PALETTECOLOR` writes the alpha it is given.
- `PAINT` on a palette image keeps the unbounded breadth-first fill of the 32-bit code; libqb's fixed 65536-node rings are not reproduced (read from libqb.cpp, not exercised).
- The 32-bit `_PUTIMAGE` loops now index instead of using pointers; the SSS render and playthrough checks and a frame-cost measurement guard the change (see the pull request).
- Text: INPUT and LINE INPUT on a page still fail fast (qb64pe reads keys and edits the line on the page, a separate port: #599). A LOCATE past the last row before any SCREEN or WIDTH fails fast instead of switching to 80 by 50 (`width8050switch`), and TAB and SPC on an image narrower than one character fail fast where qb64pe divides by zero. Character 7 prints nothing and makes no sound, as BEEP is not implemented. LOCATE's cursor shape is stored on the destination only; libqb's copy to the other pages indexes the image table by page number, and nothing reads the values.
- Glyphs are written through `pset` at `y * width + x` without clipping, as in libqb; writes that would fall outside the image's pixels (an image smaller than one cell) are dropped instead of overrunning the buffer.

## Evidence

- `conformance/gfx_pal_image.bas`, `gfx_pal_pset.bas`, `gfx_pal_line.bas`, `gfx_pal_circle.bas`, `gfx_pal_paint.bas`, `gfx_pal_cls_color.bas`, `gfx_pal_palette.bas`, `gfx_pal_putimage.bas`, `gfx_pal_copyimage.bas`, `gfx_pal_mem.bas`, `gfx_pal_save.bas`, blessed from qb64pe 4.5.0 in the container.
- Text: `conformance/gfx_text_print.bas`, `gfx_text_control.bas`, `gfx_text_locate.bas`, `gfx_text_view_cls.bas`, `gfx_text_tab_spc.bas`, `gfx_text_printstring.bas`, `gfx_text_images.bas`, `gfx_text_paint_tile.bas`, `gfx_print_image.bas`, `gfx_print_pal.bas`; `conformance/failfast/input_image.bas`, `locate_width8050.bas`, `tab_narrow_image.bas`, `spc_narrow_image.bas`.
