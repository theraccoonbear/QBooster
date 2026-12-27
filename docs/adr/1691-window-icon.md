# ADR-1691: _ICON checks its handles as libqb does and tells the backend the main image

- **Status:** Accepted
- **Date:** 2026-12-27
- **Related:** issues #691, #337, #316 (M6), #551, #366; ADR-1337, ADR-1343, ADR-1054

## Context

qb64pe 4.5.0 (`internal/c/libqb.cpp` `sub__icon`; `source/subs_functions/subs_functions.bas`):

- The statement is `_ICON [mainImageHandle&[, smallImageHandle&]]`. Forms: no argument, one handle (the main and the small icon are that image), two handles. A comma before the first argument, after the last, doubled, or a third argument is `Syntax error - Reference: _ICON [mainImageHandle&[, smallImageHandle&]]`; a string is `1st sub argument requires a number` or `2nd sub argument requires a number`; `_ICON` as a function is `Invalid variable name` (`Invalid array name` with an argument list). A float argument is rounded to a LONG.
- Without an argument libqb uses two built-in icons (16 by 16 and 32 by 32). It makes them on the first call as ordinary 32-bit images, the 16 by 16 one first, and keeps their handles in static variables: a later `_NEWIMAGE` does not get those handles, and after `_FREEIMAGE` of one the next no-argument call is error 258 (a new image in the freed slot is used instead).
- With an error pending, one raised by evaluating an argument, the call returns at once: no page or image is made (`icon_arg_error`).
- Both handles are then checked, the main one first: a handle of 0 or more is a SCREEN page (made on first use), a negative one must be a valid image (error 258 otherwise), and a text image is error 5.
- Only on Windows does the call go on to set the icon. On Linux it ends after the checks, so qb64pe's window has no `_NET_WM_ICON` (`window-text/icon*`).
- In a `$CONSOLE:ONLY` program (`DEPENDENCY_CONSOLE_ONLY`) the whole body is compiled out: no check, no image, no error (`icon_console`).
- `$EXEICON:'file'` makes qb64pe call `sub__icon(NULL, NULL, 0)` before the program runs, so a program with a window has the two images made at start: its first `_NEWIMAGE` is two handles later. That is not implemented (#693).

Before this change qbooster rejected `_ICON` with `SUB '_ICON' is not defined`, the first error of the unmodified `qb64pe.bas` (#551).

## Decision

1. `qbrt_icon(icon, small, passed)` (`runtime/gfx/qbrt_icon.c`) is a port of `sub__icon`: the same defaults, the same order of checks and errors, the same static handles; it does nothing with an error pending or without a window (`$CONSOLE:ONLY`). The two built-in icons are copied from libqb (`runtime/gfx/qbrt_icon_data.c`).
2. `qbrt_plat_window_icon(const uint32_t *argb, int w, int h)` (`runtime/platform.h`) tells the backend the main image, as 0xAARRGGBB; a palette image goes through its palette, opaque. The pixels are read only during the call. sdl2 keeps a copy for a window not yet open and calls `SDL_SetWindowIcon` for an open one (SDL2 takes one image, so the small icon has no use); the browser sets the page's favicon to a PNG of the image; headless does nothing.
3. The diagnostics are qb64pe's texts (`parse_icon`, `sema_icon` in `compiler/src/bi_gfx.c`; `errors/icon_*`).

## Consequences

- libqb sets no icon on Linux, so the comparison with qb64pe is: its window has none, and the sdl2 window carries exactly the pixels of the main image as the program reads them (`scripts/window-text-test.sh` with `' icon: yes`, which has the program write them to `icon-expected.txt`; `scripts/xshot.c -I` reads `_NET_WM_ICON`). A program that never calls `_ICON` has no icon in either window.
- The icon is a copy taken at the call: changing the image later leaves it as it was (`window-text/icon_changed`).
- The browser path is built only with Emscripten and is not run by `make test`. `scripts/web-test.mjs --check icon` (`scripts/web-test.sh`, CI job `web`, both builds) covers it in headless Chrome: `runtime/tests/browser/icon.bas` gives a 32-bit and then a palette image, and each time the page must have one PNG favicon with exactly the image's pixels as qb64pe prints them. This is the `_ICON` item of #366; the rest of that issue is open.

## Evidence

`conformance/icon_console`, `icon_window`, `icon_default`, `icon_arg_error`, `conformance/window-text/icon`, `icon_early`, `icon_two`, `icon_changed`, `icon_palette`, `icon_default`, `conformance/errors/icon_*`, `runtime/tests/browser/icon`.
