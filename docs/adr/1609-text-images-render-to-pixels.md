# ADR-1609: a text image is drawn to pixels by _SAVEIMAGE and _PUTIMAGE

- **Status:** Accepted
- **Date:** 2026-12-26
- **Related:** issues #609 and #605; ADR-1042, ADR-1580

## Context

`_SAVEIMAGE` of a text image (a SCREEN 0 page, a `_NEWIMAGE(w, h, 0)` image, the console) and `_PUTIMAGE` from a text image failed fast. Both share one step in libqb: the cells are drawn with the built-in font into pixels.

## What libqb does (internal/c/libqb.cpp, qb64pe 4.5.0)

- `sub__saveimage`, text branch: the image becomes a 32-bit image `width * 8` by `height * 8` (font 8), `* 14` (font 14) or `* 16` (any other font, the 40-column fonts 9, 15 and 17 too). Each cell's attribute gives the foreground `attr AND 15` and the background `((attr \ 16) AND 7) + 8 * (attr \ 128)`, both through the image's palette; a glyph bit set is the foreground, clear is the background. The pixels are written as PNG by stb. With no handle the display page is saved, and the console image is blank cells.
- `sub__putimage`, text-source branch: copy only (a destination rectangle of another size is error 5). Onto a text image the cells inside the destination's `VIEW PRINT` rows are copied, a cell equal to the source's clear colour is skipped. Onto a 32-bit image or a palette image of 4 or more bits each cell is drawn with the source font's cell size, no blending, clipped to the destination's view; a palette image of fewer bits is error 5. The 40-column fonts read their glyph bits at 16 entries a row, so a cell shows part of the next glyphs.

## Decision

`qbrt_gfx_text_pixels` (`runtime/gfx/qbrt_text.c`) renders the cells with the runtime's glyph tables (`qbrt_gfx_glyph_bit`) and `_SAVEIMAGE` encodes the result through `qbrt_png_encode_argb`; `_PUTIMAGE`'s text branch (`text_put`, `runtime/gfx/qbrt_putimage.c`) ports libqb's. The two failfast cases `saveimage_text` and `putimage_text` are removed.

qbooster has no `_CLEARCOLOR`, so the clear-colour branch of the text source is carried but not reachable from a program.

The `WIDTH` statement beyond 80 by 25 is a separate failfast; sizes are covered through `_NEWIMAGE(w, h, 0)` and `_FONT`.

## Cases

`gfx_saveimage_text` (SCREEN 0 with every colour and blink attribute, page 0, console), `gfx_saveimage_text_images` (sizes, fonts, palettes), `gfx_putimage_text_32`, `gfx_putimage_text_pal`, `gfx_putimage_text_text`, blessed from qb64pe in the container; the PNG files are compared by size and CRC.
