# Headless graphics

Software rendering into 32-bit images (`0xAARRGGBB` per pixel) and palette images (one byte per pixel and a 256-entry palette, ADR-1580), ported from QB64-PE 4.5.0 `internal/c/libqb.cpp`. The API is `qbrt_gfx.h`, included by `core/qbrt.h`; each call takes the same arguments as the libqb function it ports, including the `passed` bit mask for optional arguments.

| File | Contents | libqb origin |
|---|---|---|
| `qbrt_image.c` | image store and handles, `_NEWIMAGE`, `_COPYIMAGE`, `_FREEIMAGE`, `_DEST`/`_SOURCE`/`_CONSOLE`/`_DISPLAY`, `SCREEN` (a mode number, an image handle, the colour-switch, active-page and visual-page arguments) and `PCOPY`, the `_DISPLAY` and `_AUTODISPLAY` statements and the `_AUTODISPLAY` function, `_WIDTH`/`_HEIGHT`, `_BLEND`/`_DONTBLEND`, `COLOR`, `CLS`, `LOCATE`, `CSRLIN` and `POS` on the console, `_PRINTMODE` (statement and function), `_FONT` (statement and function), `_RGB`/`_RGBA`, `PALETTE`, `_PALETTECOLOR`, `_COPYPALETTE`, `_MEMIMAGE` (the pixels as a `_MEM` block, locked until the image is freed; ADR-1015), blend tables | `newimg`, `freeimg`, `imgnew`, `validatepage`, `init_blend`, `qbg_screen` (custom-screen path), `sub__display`, `sub__autodisplay`, `func__autodisplay`, `func__newimage`, `func__copyimage`, `sub__freeimage`, `sub__dest`, `func__width`, `sub__blend`, `qbg_sub_color`, `sub_clsDest`, `sub_cls`, `qbg_sub_locate`, `func_csrlin`, `func_pos`, `sub__printmode`, `func__printmode`, `sub__font`, `func__font`, `matchcol`, `restorepalette`, `qbg_palette`, `sub__palettecolor`, `func__palettecolor`, `sub__copypalette`, `func__rgb`, `func__rgba`, `func__memimage` |
| `qbrt_gfx.h` | `_RGB32`/`_RGBA32`/`_RED32`/`_GREEN32`/`_BLUE32`/`_ALPHA32` (inline) | `func__rgb32` and friends in `libqb/include/graphics.h` |
| `qbrt_draw.c` | `PSET`, `POINT`, `LINE` (plain, `B`, `BF`, style), `CIRCLE` (every form: `STEP`, arcs, radius lines, aspect), `PAINT` (colour and tile pattern, `STEP`, border, background) | `sub_pset`, `func_point`, `sub_line`, `qb32_line`, `qb32_boxfill`, `lineclip`, `fast_line`, `sub_circle`, `sub_paint` (both overloads), `sub_paint32`, `sub_paint32x`, `getptsize_*`, `getptcol_*` |
| `qbrt_putimage.c` | `_PUTIMAGE`, every coordinate form, stretching, mirroring, clipping, between 32-bit and palette images | `sub__putimage` (software paths) |
| `qbrt_printstring.c` | `_PRINTSTRING` with the built-in fonts 8, 14 and 16 | `sub__printstring` |
| `qbrt_palette_data.c` | the default 256-colour and 64-colour (EGA) palettes | `file_qb64_pal`, `file_qb64ega_pal` |
| `qbrt_font_data.c` | the 8x8 and 8x16 glyphs, one byte per row | `file_charset8_raw`, `file_chrset16_raw` |
| `qbrt_window.c` | the `_FULLSCREEN` statement and function, `_SMOOTH`, `_EXIT`, `_MOUSESHOW`, `_MOUSEINPUT`, `_MOUSEX`, `_MOUSEY` | `sub__fullscreen`, `func__fullscreen`, `func__fullscreensmooth`; the mouse values come from cases (see "The window") |
| `qbrt_imagefile.c` | `_LOADIMAGE` (file and `"memory"` forms, mode 32) and `_SAVEIMAGE` of 32-bit images, PNG only; `qbrt_png_encode_argb`, the same PNG bytes for a backend's frame output | `func__loadimage`, `sub__saveimage` in `parts/video/image/image.cpp` |
| `qbrt_stb.c`, `stb/` | the PNG codec: stb_image v2.30 (PNG decoder) and stb_image_write v1.16 (PNG encoder), the files qb64pe 4.5.0 links, vendored unchanged (MIT or public domain, notice at the end of each file) | `parts/video/image/stb/` |

PNG decoding and encoding are qb64pe's own code (ADR-1042), so loaded pixels match qb64pe for every PNG stb_image accepts (any colour type and bit depth, `tRNS`, Adam7; CRCs are not checked, ancillary chunks such as `gAMA` and `sRGB` are ignored, 16-bit samples keep their high byte), and `_SAVEIMAGE` writes the same file bytes as qb64pe (compression level 100).

Alpha blending uses libqb's lookup tables (`cblend`, `ablend`), built with the same float and double arithmetic when the first 32-bit image is created, and its fast paths: alpha 255 overwrites, 0 does nothing, 127 and 128 average the channels. `_DONTBLEND` on either image of a `_PUTIMAGE` copies pixels unblended.

## Palette images

`_NEWIMAGE(w, h, 256)` and `_NEWIMAGE(w, h, 13)` make images of one byte per pixel with the default 256-colour palette (`restorepalette`); mode 13 differs from 256 in its font (8, not 16) and its default `CIRCLE` aspect. `PSET`, `LINE`, `CIRCLE`, `PAINT` and `CLS` store the colour masked to a byte; `COLOR` and `CLS` take a colour up to 255 and give error 5 above it. `PALETTE attr, colour` takes 6 bits per channel and stores an entry without alpha; `_PALETTECOLOR n, colour [, image]` stores the value as given and the function returns it with alpha 255; `_COPYPALETTE` copies a palette; `_RGB` and `_RGBA` with a palette image return the nearest entry. `_PUTIMAGE` copies palette to palette by index and palette to 32-bit through the palette (no blending, the entry's own alpha kept); 32-bit onto palette is error 5. `_NEWIMAGE(w, h, m)` for m in 1, 2, 7 to 12 makes the same one-byte image with the mode's mask (2, 1, 4, 4, 4, 2, 1, 4 bits), font and default colour; `POINT` returns the stored byte masked, `_PUTIMAGE` between palette images copies the byte unmasked, a tile `PAINT` masks each tile value, and `COLOR` and `PALETTE` follow the per-mode ranges of `qbg_sub_color` and `qbg_palette` (an attribute or colour past the range is error 5; modes 11 and 12 take 6-bit channels; mode 1's background picks one of two palettes). A mode 10 page rewrites entries 0 to 3 from entries 4 to 7 on each frame, in the phase of the clock's bit 9. A palette display page is converted to 32-bit pixels, alpha 255, each time a frame is shown (`qbrt_gfx_display_pixels`); `_SAVEIMAGE` writes the entries as they are.

## SCREEN modes and pages

`SCREEN m` for m in 0, 1, 2, 7 to 13 or an image handle frees the old pages and makes page 0 (a palette image of the mode's size, ADR-1580; or eight text pages for 0, 80x25 or the size the previous screen's cell grid gives, `qbg_screen`); a mode that is already current changes nothing. Modes 3 to 6 and above 13 are error 5. `SCREEN , , a, v` makes pages on first use with page 0's size and mode (a text page, a palette page or a 32-bit page) and makes `a` the destination and source and `v` the display; a palette page shares page 0's palette (the palette calls copy a change to every page). `PCOPY` copies a page or image onto another of the same kind and size (error 5 otherwise, or when the destination has fewer colours). `COLOR`'s defaults are reset on a page that becomes active (`defaultcolors`).

## Handles

The runtime starts in the state of a `$CONSOLE:ONLY` program: indexes 0 and 1 are reserved, SCREEN 0 pages 0-7 are text images 2-9 (`_DISPLAY` = -2), and the console is image 10 (`_CONSOLE` = -10), which is also the first `_DEST` and `_SOURCE`. Handles are negated indexes; a handle >= 0 names a SCREEN page. `_NEWIMAGE` and `_COPYIMAGE` reuse the most recently freed index, else take the next one. A copy duplicates the pixels and the whole drawing state (size, blend state, font, print mode, colours, graphics cursor, and the console mark of a copy of `_CONSOLE`); only the SCREEN-page mark is dropped, so a copy of a page can be freed. Freeing the current `_DEST` or `_SOURCE` moves it to the display page.

A `$CONSOLE` program (one with a window, ADR-1041) starts with `_DEST` and `_SOURCE` on page 0 (-2) instead of the console; the generated code says so through `qbrt_gfx_startup()`, which also records `$SCREENHIDE` and whether the program has a console. A program without `$CONSOLE` is windowed and has no console image: `_CONSOLE` answers -1 (libqb's `console_image`), so `_DEST _CONSOLE` is error 258 and the first `_NEWIMAGE` takes index 10 (ADR-1169). `SCREEN handle` makes a 32-bit image the screen, `_DEST`, `_SOURCE` and `_DISPLAY`: the previous SCREEN 0 pages are freed (pages 1-7 in order, then page 0, so the next `_NEWIMAGE` takes -2, then -9), while a previous image screen stays valid and becomes freeable; the current screen cannot be freed (error 5) and an invalid handle is error 258 (`win_screen_handles`). The `_DISPLAY` statement does nothing under `$SCREENHIDE`; otherwise it turns automatic display off (the `_AUTODISPLAY` function goes from -1 to 0, also in a `$CONSOLE:ONLY` program) and hands a 32-bit display page to `qbrt_plat_present_frame`; `_AUTODISPLAY` turns it back on (`win_autodisplay`, `win_autodisplay_hidden`, `display_console`).

Text images have no character cells yet: they answer `_WIDTH`, `_HEIGHT`, `_FONT`, `_PRINTMODE`, `_BLEND`, `_DEFAULTCOLOR`, `_BACKGROUNDCOLOR` and the palette lookup of `_RGB`/`_RGBA`, `_FONT n` sets the font (of every page on a SCREEN page, of the image only on the console), they can be copied with `_COPYIMAGE`, and drawing on them raises error 5 as in qb64pe.

## Not implemented

These fail fast through `qbrt_unimplemented()` (message through `qbrt_plat_error_write()`, stderr on the headless backend, exit status 1) instead of behaving differently from qb64pe:

- `_NEWIMAGE` with mode 0 (a text image), and `_PUTIMAGE` from a text image
- `COLOR` on a text destination other than the console, `_PRINTSTRING` on a text image
- `CLS` and `LOCATE` anywhere but the console (a text page or a 32-bit image), and `CSRLIN`, `POS`, `TAB` and `SPC` there too (ADR-1272)
- `_PUTIMAGE` with the same image as source and destination
- `_COPYIMAGE` with mode 33 (a hardware image)
- PRINT while `_DEST` is a 32-bit image (PRINT with `_DEST` on a text page writes nothing, as in qb64pe)
- `_LOADIMAGE` with mode 33, 256 or 257, or without a mode while `_DEST` is not a 32-bit image; with a `HARDWARE` or pixel-scaler requirement; of data that stb_image's PNG path rejects but whose signature belongs to a format another qb64pe loader reads (JPEG, BMP, GIF, PSD, PIC, PNM, HDR, QOI, WebP, PCX, ICO/CUR, SVG). Headerless TGA data cannot be recognised and returns -1, as unreadable data does
- `_SAVEIMAGE` to a format other than PNG (by extension or requirement), and of a text image (the SCREEN 0 pages and the console, so also `_SAVEIMAGE` without a handle before `SCREEN` with an image)
- `PAINT` with a tile pattern on a SCREEN text page (libqb writes the pattern into the page's character cells, which qbooster does not keep), and with a pattern of more than 64 tile rows (over 256 characters on a 32-bit image), which overruns libqb's fixed tile buffer

`conformance/failfast/` has a case for each message (ADR-0016).

`PAINT` and `CIRCLE` follow libqb on 32-bit images, quirks included (`gfx_paint*`, `gfx_circle*`):

- `PAINT` with a colour fills from the start pixel to the border colour, the fill colour when no border is given, comparing whole 32-bit values, alpha included; it blends each filled pixel once, or writes the colour as is under `_DONTBLEND`. A background string with a colour is error 5, as is any colour `PAINT` on a text destination. A start point off the image fills nothing but still moves the graphics cursor.
- `PAINT` with a tile pattern string treats the 32-bit pixel buffer as one byte per pixel, as libqb's tile code does on any image: it fills the first width*height bytes (little-endian, so blue, green, red, alpha of pixel 0, then pixel 1, ...) with 4-plane tiles 8 pixels wide and ceil(len/4) rows high, stopping at the border value (a byte compared with the whole border number) or, without a border, where a byte differs from the start byte. The background string is ignored, an empty pattern is error 5, and on the console the statement only moves the graphics cursor. The palette-image tile forms (1, 2 and 8 bits per pixel by SCREEN mode) are in the code for the indexed-colour images to come.
- `CIRCLE` takes start and end in radians; a negative one draws a line from the centre to that end of the arc and either beyond 2*pi after that is error 5, raised before the graphics cursor moves; end < start draws the rest of the circle. The aspect squeezes the vertical radius below 1 and the horizontal one above 1; between -1 and 0 the vertical radius is scaled by 1 + aspect, and below -1 nothing changes. Without an aspect it is 1 on a 32-bit image (libqb's per-mode default ratios are in the code for palette images).

Also absent: `POINT(n)` (the graphics cursor form), `VIEW`, `WINDOW`, `_LOADFONT` fonts, hardware images, `_MOUSESHOW` with a cursor shape, `_MOUSEBUTTON`, `_MOUSEHIDE`, and the `_RESIZE` statement and functions.

## The window

The window statements reach the backend through `platform.h` (window visibility, full-screen request, close requests, mouse messages); the headless backend has no window, so they behave as qb64pe's do under Xvfb with no user input (`conformance/win_*.bas`, `window_console.bas`):

- `_SCREENSHOW` ends `$SCREENHIDE`, after which `_DISPLAY` presents frames and turns automatic display off (`win_screenshow`).
- `_FULLSCREEN` records a request when the mode asked for differs from the mode the backend has applied, and the function reads the pending request, else the applied mode, as libqb's `full_screen_set` and `full_screen`. The headless backend never applies one, so after `_FULLSCREEN _SQUAREPIXELS` the function reads 2 even after `_FULLSCREEN OFF`, as qb64pe's does under `$SCREENHIDE` (`win_fullscreen`, `win_fullscreen_forms`). In a shown window qb64pe's display thread may apply a request at any time, after which `OFF` does ask for 0, so `win_fullscreen_shown` reads the function only before `OFF`.
- `_EXIT` returns the backend's close requests since the last call (none headless). `_MOUSEINPUT` takes the next mouse message (none headless) and returns -1, else 0.
- `_MOUSEX`/`_MOUSEY` read 0 while the display page is a text page, -1 on a 32-bit display page under `$SCREENHIDE`, else the last message's position clamped to the display page, 0 before any message (`win_exit_mouse*`, `win_mouse_text_hidden`, `win_screenshow`, `window_console`). Under Xvfb qb64pe reads -1 in a shown window until the window is mapped, which happens asynchronously, so the shown-window cases poll with `_DELAY` until the value leaves -1; a shown window with a text display page is not pinned, as nothing observable says when it is mapped.
- `$RESIZE:ON`, `:OFF`, `:STRETCH` and `:SMOOTH` change no value the program reads (`win_resize_on`, `win_resize_off`, `win_resize_stretch`, `win_resize_smooth`, `win_resize_last`); the last one in the source is in effect, as in qb64pe's prepass. The generated code calls `qbrt_resize(mode)` at startup for every mode but OFF, which tells the backend through `qbrt_plat_window_resize` (ADR-1326): the sdl2 window becomes resizable, STRETCH and SMOOTH fill it with the screen and SMOOTH filters it; the browser page stretches for them; headless ignores it. With `:ON` alone the screen keeps its size in the window (not compared with libqb's window by eye). The `_RESIZE` statement and functions are not implemented (#337). `$SCREENSHOW` clears `$SCREENHIDE`, the later of the two in the source winning (`win_meta_screenshow`, `win_meta_screenhide_last`, `win_meta_screenshow_alone`).

The sdl2 backend (ADR-1054) shows `_DISPLAY` frames and, while `_AUTODISPLAY` is on, the display page (`qbrt_gfx_window_page`) in an SDL2 window, applies full-screen requests at the next frame shown, and reports a window close to `_EXIT` (or ends the program as SYSTEM does before the first `_EXIT`). Mouse and keyboard input are still those of the headless backend (#55).

## Frame and audio output (headless)

The headless backend drops presented frames and pushed audio unless the environment asks for them (ADR-1047):

| Variable | Effect |
|---|---|
| `QBRT_FRAME_DIR=DIR` | each frame handed to `qbrt_plat_present_frame` (each `_DISPLAY` of a shown 32-bit screen) is written as `DIR/frame-NNNNNN.png`, N counting presented frames from 0; DIR is created if missing. The bytes are those `_SAVEIMAGE` writes of the display page at that moment |
| `QBRT_FRAME_EVERY=N` | only frames 0, N, 2N, ... are written (default 1); anything but a positive integer stops the program with exit status 2 |
| `QBRT_AUDIO_WAV=FILE` | every sample frame pushed to the audio device is appended to FILE, a WAV of 32-bit float stereo samples at 48000 Hz (format 3, a 44-byte header kept up to date after each push); staged `_SNDRAW` samples are pushed at END and SYSTEM |

A relative DIR or FILE is taken from the directory the program was started in. A file that cannot be written stops the program with a message on stderr and exit status 1. With none of them set, nothing is written and program output and timing are unchanged. `scripts/headless-output-test.sh` (run by `make test`) checks all of this with `win_display_frames` and `snd_raw_file`.

## Tests

`conformance/gfx_*.bas`, blessed from qb64pe, pin every implemented form; `compiler/src/bi_gfx.c` compiles them. A case that needs a compiler feature not yet merged goes to `pending/`, driven by a `runtime/tests/gfx_*.c` driver (`make rt-test`, ADR-0004).
