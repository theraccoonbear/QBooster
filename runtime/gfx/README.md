# Headless graphics

Software rendering into 32-bit images (`0xAARRGGBB` per pixel), ported from QB64-PE 4.5.0 `internal/c/libqb.cpp`. The API is `qbrt_gfx.h`, included by `core/qbrt.h`; each call takes the same arguments as the libqb function it ports, including the `passed` bit mask for optional arguments.

| File | Contents | libqb origin |
|---|---|---|
| `qbrt_image.c` | image store and handles, `_NEWIMAGE`, `_COPYIMAGE`, `_FREEIMAGE`, `_DEST`/`_SOURCE`/`_CONSOLE`/`_DISPLAY`, `_WIDTH`/`_HEIGHT`, `_BLEND`/`_DONTBLEND`, `COLOR`, `_PRINTMODE` (statement and function), `_FONT` (statement and function), `_RGB`/`_RGBA`, `_MEMIMAGE` (the pixels as a `_MEM` block, locked until the image is freed; ADR-1015), blend tables | `newimg`, `freeimg`, `imgnew`, `validatepage`, `init_blend`, `func__newimage`, `func__copyimage`, `sub__freeimage`, `sub__dest`, `func__width`, `sub__blend`, `qbg_sub_color`, `sub__printmode`, `func__printmode`, `sub__font`, `func__font`, `matchcol`, `func__rgb`, `func__rgba`, `func__memimage` |
| `qbrt_gfx.h` | `_RGB32`/`_RGBA32`/`_RED32`/`_GREEN32`/`_BLUE32`/`_ALPHA32` (inline) | `func__rgb32` and friends in `libqb/include/graphics.h` |
| `qbrt_draw.c` | `PSET`, `POINT`, `LINE` (plain, `B`, `BF`, style), `CIRCLE` (full circles) | `sub_pset`, `func_point`, `sub_line`, `qb32_line`, `qb32_boxfill`, `lineclip`, `sub_circle` |
| `qbrt_putimage.c` | `_PUTIMAGE`, every coordinate form, stretching, mirroring, clipping | `sub__putimage` (software 32-bit path) |
| `qbrt_printstring.c` | `_PRINTSTRING` with the built-in fonts 8, 14 and 16 | `sub__printstring` |
| `qbrt_font_data.c` | the 8x8 and 8x16 glyphs, one byte per row | `file_charset8_raw`, `file_chrset16_raw` |
| `qbrt_imagefile.c` | `_LOADIMAGE` (file and `"memory"` forms, mode 32) and `_SAVEIMAGE` of 32-bit images, PNG only | `func__loadimage`, `sub__saveimage` in `parts/video/image/image.cpp` |
| `qbrt_stb.c`, `stb/` | the PNG codec: stb_image v2.30 (PNG decoder) and stb_image_write v1.16 (PNG encoder), the files qb64pe 4.5.0 links, vendored unchanged (MIT or public domain, notice at the end of each file) | `parts/video/image/stb/` |

PNG decoding and encoding are qb64pe's own code (ADR-1042), so loaded pixels match qb64pe for every PNG stb_image accepts (any colour type and bit depth, `tRNS`, Adam7; CRCs are not checked, ancillary chunks such as `gAMA` and `sRGB` are ignored, 16-bit samples keep their high byte), and `_SAVEIMAGE` writes the same file bytes as qb64pe (compression level 100).

Alpha blending uses libqb's lookup tables (`cblend`, `ablend`), built with the same float and double arithmetic when the first 32-bit image is created, and its fast paths: alpha 255 overwrites, 0 does nothing, 127 and 128 average the channels. `_DONTBLEND` on either image of a `_PUTIMAGE` copies pixels unblended.

## Handles

The runtime starts in the state of a `$CONSOLE:ONLY` program: indexes 0 and 1 are reserved, SCREEN 0 pages 0-7 are text images 2-9 (`_DISPLAY` = -2), and the console is image 10 (`_CONSOLE` = -10), which is also the first `_DEST` and `_SOURCE`. Handles are negated indexes; a handle >= 0 names a SCREEN page. `_NEWIMAGE` and `_COPYIMAGE` reuse the most recently freed index, else take the next one. A copy duplicates the pixels and the whole drawing state (size, blend state, font, print mode, colours, graphics cursor, and the console mark of a copy of `_CONSOLE`); only the SCREEN-page mark is dropped, so a copy of a page can be freed. Freeing the current `_DEST` or `_SOURCE` moves it to the display page.

Text images have no character cells yet: they answer `_WIDTH`, `_HEIGHT`, `_FONT`, `_PRINTMODE`, `_BLEND`, `_DEFAULTCOLOR`, `_BACKGROUNDCOLOR` and the palette lookup of `_RGB`/`_RGBA`, `_FONT n` sets the font (of every page on a SCREEN page, of the image only on the console), they can be copied with `_COPYIMAGE`, and drawing on them raises error 5 as in qb64pe.

## Not implemented

These fail fast through `qbrt_unimplemented()` (message through `qbrt_plat_error_write()`, stderr on the headless backend, exit status 1) instead of behaving differently from qb64pe:

- `_NEWIMAGE` with a mode other than 32 (palette images), and `_PUTIMAGE` from a text image
- `COLOR` on a text or console destination, `_PRINTSTRING` on a text image
- `_PUTIMAGE` with the same image as source and destination
- `_COPYIMAGE` with mode 33 (a hardware image)
- PRINT while `_DEST` is a 32-bit image (PRINT with `_DEST` on a text page writes nothing, as in qb64pe)
- `_LOADIMAGE` with mode 33, 256 or 257, or without a mode while `_DEST` is not a 32-bit image; with a `HARDWARE` or pixel-scaler requirement; of data that stb_image's PNG path rejects but whose signature belongs to a format another qb64pe loader reads (JPEG, BMP, GIF, PSD, PIC, PNM, HDR, QOI, WebP, PCX, ICO/CUR, SVG). Headerless TGA data cannot be recognised and returns -1, as unreadable data does
- `_SAVEIMAGE` to a format other than PNG (by extension or requirement), and of a text image (the SCREEN 0 pages and the console, so also `_SAVEIMAGE` without a handle until `SCREEN` exists)

`conformance/failfast/` has a case for each message (ADR-0016).

qbooster rejects `CIRCLE` with `STEP`, start, end or aspect at compile time (`conformance/errors/gfx_circle_*`): only the full-circle path of `sub_circle` is ported.

Also absent: `POINT(n)` (the graphics cursor form), `VIEW`, `WINDOW`, `_LOADFONT` fonts, hardware images, `_DISPLAY` presentation (frames to `qbrt_plat_present_frame`).

## Tests

`conformance/gfx_*.bas`, blessed from qb64pe, pin every implemented form; `compiler/src/bi_gfx.c` compiles them. A case that needs a compiler feature not yet merged goes to `pending/`, driven by a `runtime/tests/gfx_*.c` driver (`make rt-test`, ADR-0004).
