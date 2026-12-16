# Headless graphics

Software rendering into 32-bit images (`0xAARRGGBB` per pixel), ported from QB64-PE 4.5.0 `internal/c/libqb.cpp`. The API is `qbrt_gfx.h`, included by `core/qbrt.h`; each call takes the same arguments as the libqb function it ports, including the `passed` bit mask for optional arguments.

| File | Contents | libqb origin |
|---|---|---|
| `qbrt_image.c` | image store and handles, `_NEWIMAGE`, `_COPYIMAGE`, `_FREEIMAGE`, `_DEST`/`_SOURCE`/`_CONSOLE`/`_DISPLAY`, `_WIDTH`/`_HEIGHT`, `_BLEND`/`_DONTBLEND`, `COLOR`, `_PRINTMODE` (statement and function), `_FONT` (statement and function), `_RGB`/`_RGBA`, blend tables | `newimg`, `freeimg`, `imgnew`, `validatepage`, `init_blend`, `func__newimage`, `func__copyimage`, `sub__freeimage`, `sub__dest`, `func__width`, `sub__blend`, `qbg_sub_color`, `sub__printmode`, `func__printmode`, `sub__font`, `func__font`, `matchcol`, `func__rgb`, `func__rgba` |
| `qbrt_gfx.h` | `_RGB32`/`_RGBA32`/`_RED32`/`_GREEN32`/`_BLUE32`/`_ALPHA32` (inline) | `func__rgb32` and friends in `libqb/include/graphics.h` |
| `qbrt_draw.c` | `PSET`, `POINT`, `LINE` (plain, `B`, `BF`, style) | `sub_pset`, `func_point`, `sub_line`, `qb32_line`, `qb32_boxfill`, `lineclip` |
| `qbrt_putimage.c` | `_PUTIMAGE`, every coordinate form, stretching, mirroring, clipping | `sub__putimage` (software 32-bit path) |
| `qbrt_printstring.c` | `_PRINTSTRING` with the built-in fonts 8, 14 and 16 | `sub__printstring` |
| `qbrt_font_data.c` | the 8x8 and 8x16 glyphs, one byte per row | `file_charset8_raw`, `file_chrset16_raw` |

Alpha blending uses libqb's lookup tables (`cblend`, `ablend`), built with the same float and double arithmetic when the first 32-bit image is created, and its fast paths: alpha 255 overwrites, 0 does nothing, 127 and 128 average the channels. `_DONTBLEND` on either image of a `_PUTIMAGE` copies pixels unblended.

## Handles

The runtime starts in the state of a `$CONSOLE:ONLY` program: indexes 0 and 1 are reserved, SCREEN 0 pages 0-7 are text images 2-9 (`_DISPLAY` = -2), and the console is image 10 (`_CONSOLE` = -10), which is also the first `_DEST` and `_SOURCE`. Handles are negated indexes; a handle >= 0 names a SCREEN page. `_NEWIMAGE` and `_COPYIMAGE` reuse the most recently freed index, else take the next one. A copy duplicates the pixels and the whole drawing state (size, blend state, font, print mode, colours, graphics cursor, and the console mark of a copy of `_CONSOLE`); only the SCREEN-page mark is dropped, so a copy of a page can be freed. Freeing the current `_DEST` or `_SOURCE` moves it to the display page.

Text images have no character cells yet: they answer `_WIDTH`, `_HEIGHT`, `_FONT`, `_PRINTMODE`, `_BLEND` and the palette lookup of `_RGB`/`_RGBA`, they can be copied with `_COPYIMAGE`, and drawing on them raises error 5 as in qb64pe.

## Not implemented

These fail fast through `qbrt_unimplemented()` (message through `qbrt_plat_error_write()`, stderr on the headless backend, exit status 1) instead of behaving differently from qb64pe:

- `_NEWIMAGE` with a mode other than 32 (palette images), and `_PUTIMAGE` from a text image
- `COLOR` on a text or console destination, `_PRINTSTRING` on a text image, `_FONT` on a text image
- `_PUTIMAGE` with the same image as source and destination
- `_COPYIMAGE` with mode 33 (a hardware image)
- PRINT while `_DEST` is a 32-bit image (PRINT with `_DEST` on a text page writes nothing, as in qb64pe)

`conformance/failfast/` has a case for each message (ADR-0016).

Also absent: `POINT(n)` (the graphics cursor form), `VIEW`, `WINDOW`, `_LOADFONT` fonts, hardware images, `_DISPLAY` presentation (frames to `qbrt_plat_present_frame`).

## Tests

`conformance/gfx_*.bas`, blessed from qb64pe, pin every implemented form; `compiler/src/bi_gfx.c` compiles them. A case that needs a compiler feature not yet merged goes to `pending/`, driven by a `runtime/tests/gfx_*.c` driver (`make rt-test`, ADR-0004).
