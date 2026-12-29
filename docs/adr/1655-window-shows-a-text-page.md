# ADR-1655: a window shows a text page as qb64pe does, drawn by the ADR-1609 cell renderer with libqb's cursor and flash

- **Status:** Accepted
- **Date:** 2026-12-26
- **Related:** issue #655; ADR-1609, ADR-1628, ADR-1054, ADR-1066, ADR-1629

## Context

A program that switched to `SCREEN 0` (or set a `_NEWIMAGE(w, h, 0)` image as the screen) showed nothing of its text page in the sdl2 window and in the browser: `qbrt_gfx_window_page` answered 0 for a page that is not a 32-bit or palette image, so the window kept the last graphics frame (ADR-1054, ADR-1628). DOS-era games end on a text screen (Mars-Rescue's `exitGame`), and END's "Press any key to continue" prompt is drawn on one.

## What libqb does (internal/c/libqb.cpp, qb64pe 4.5.0, `display()`, the `!display_page->compatible_mode` branch)

- The window is `width * fontwidth` by `height * fontheight` pixels of the page: 8 wide for fonts 8, 14 and 16 and 16 wide for the 40-column fonts 9, 15 and 17 (every glyph pixel doubled), and 8, 14 or 16 high. 80 by 25 cells of font 16 are 640 by 400. A window is not stretched (only the full-screen mode choice doubles a page of 512 by 384 or less).
- Each cell takes its glyph from `charset8x8` (fonts 8 and 9) or `charset8x16` (16 rows, or 14 rows from the second one, fonts 14 and 15), the foreground `attr AND 15` and the background `(attr \ 16) AND 7` through the page's palette. Blink is on by default (`H3C0_blink_enable`): attribute bit 7 then flashes, and while the flash is on the cell's foreground is its background colour.
- `frame` is a counter that the main loop ticks about 32 times a second; `frame AND 8` is the cursor's phase and the flash's phase: 8 ticks off, then 8 ticks on, 250 ms each, off first.
- The cursor is drawn when the page's `cursor_show` (set by `LOCATE`'s cursor argument, off at the start; `qbg_sub_locate` gives it and the start and stop lines to the images of the other SCREEN pages too, by the numbers of the pages, `img[i]` and not `img[page[i]]`: `cursor_pages`, #782) and the cursor phase are on, at the cursor's cell (the next row's first column when the cursor is held, `holding_cursor` 2), in the cell's foreground colour (not the flashed one). `LOCATE`'s start and stop scan lines pick the shape by libqb's rules: no cursor (stop 0 and start not 0), one line, from the bottom (the 15th line in a 16-line cell), 2 or 3 lines from the bottom, half a cell, from a line to the bottom, from `stop` when `stop < start`.
- Frames are built while `_AUTODISPLAY` is on (the default) and at each `_DISPLAY`.

## Decision

- `qbrt_gfx_text_window` (`runtime/gfx/qbrt_text.c`) draws the text display page as those pixels: the cell drawing is the ADR-1609 `draw_cell` (the same glyph tables, `qbrt_gfx_glyph_bit`), which `qbrt_gfx_text_pixels` for `_SAVEIMAGE` now calls too; only the colour rules differ (`_SAVEIMAGE` ignores blink and the cursor, the window follows `display()`), so there is one cell renderer and two colour rules, as in libqb. The picture is kept until the cells, the palette, the cursor, the font or a phase change, and the phases come from `qbrt_gfx_ticks_ms` (the clock of the SCREEN 10 blink), `(ms * 32 / 1000) AND 8`.
- `qbrt_gfx_window_page` returns that picture for a text display page, with its size in pixels, so the sdl2 backend, the browser and a libretro core show it with the code that shows a graphics page: the window is sized and resized to the frame (`window_for`), and mouse positions over it use the shown size (`win_mouse_text`).
- `_DISPLAY` on a text page goes to the window with the new `qbrt_plat_present_window` (a frame for the window only: the headless backend writes none, since the cursor and flash phases come from the clock and a frame file must not depend on it).
- The clock is read through a guard (`plat_ticks_ms`, `runtime/gfx/qbrt_image.c`): the browser and libretro backends show the display page from inside `qbrt_plat_time_ns`, which asks for the clock again to pick a phase, and a nested ask gets the last time read (without it the page stopped with "Maximum call stack size exceeded").
- The mouse's character cell and the shown size of a text page use `qbrt_gfx_fontwidth` and `qbrt_gfx_fontheight` (libqb's `fontwidth` and `fontheight`), where they took 8 by the font number: a window is the first place a 40-column page's pointer position is read from a real pointer.
- A program that never uses a text page pays nothing: a 32-bit or palette display page takes the branches it took before, the new branch is a test of `im->text` after them, and the headless backend does not call `qbrt_gfx_window_page` at all. SSS's bench (`bench` script, headless build, 5 runs each, taking turns, on one machine) gave a median of 0.933 ms a frame before and 0.924 ms after, and 1.908 s and 1.893 s of wall-clock time for the 1800 frames.

## Consequences

- `SCREEN 0` programs, END's prompt and the exit screens of DOS-era games are visible in the sdl2 window, the browser and cores.
- ADR-1628 noted that the sdl2 backend did not show a text page, so a program that had never opened a window on SCREEN 0 stopped at END with status 1 where no key could arrive. A window backend now opens its window for a text page, as qb64pe does, so END waits there for a key; `failfast/end_no_console` carries `' not-backend: sdl2` and is skipped on that backend (`scripts/conformance.sh`, `make print-backend`); `scripts/end-wait-test.sh` under `BACKEND=sdl2` expects the wait (status 124 at the limit) where the headless backend gives the message and status 1. `conformance/win_mouse_text` shows a frame with `_DISPLAY` before it reads the pointer, since a window that shows the page places the pointer only once a frame has been shown (qb64pe's output for the changed case is the blessed one: `scripts/bless.sh --check`).
- `_BLINK OFF` (blink disabled, 16 background colours) is not implemented by the runtime or the compiler; the window always flashes, as qb64pe does by default. Custom fonts on a text page (`_LOADFONT`, font 32 and up) are drawn as font 16, as `_SAVEIMAGE` draws them.
- While `INPUT` waits, the page's cursor is shown also where `LOCATE` has hidden it, and a graphics image gets one of its own (ADR-1599, `conformance/window-text/input.bas`).

## Evidence

- `scripts/window-text-test.sh` (`scripts/dev.sh scripts/window-text-test.sh`): each program of `conformance/window-text/` is built by qb64pe and by qbooster's sdl2 backend and run under Xvfb through `scripts/xshot.c`, which reads the program's window 30 times over 1.2 s (both phases of the clock fall in it); the two builds must show the same pictures (size and every pixel) including both phases of the cursor and the flash. Cases: `default`, `colours`, `cursor` (29 runs: scan-line shapes in fonts 16, 14 and 8, a hidden cursor, a held one), `width` (80 and 40 columns, 25, 30, 43 and 50 rows), `chars` (every printable character in fonts 16, 14, 8 and the 40-column font), `switch` (SCREEN changes in both directions, each window size), `image` (`_NEWIMAGE(w, h, 0)` pages), `display` (`_DISPLAY` and `_AUTODISPLAY`), `palette`, `scroll` (scrolling, `CLS`, `VIEW PRINT`), `end_prompt` (END's prompt on screen).
- `scripts/web-test.mjs --check mars-rescue`: Esc on the intro shows the thanks screen (a 640 by 400 canvas with the text's colours) while END waits.
- `internal/c/libqb.cpp` `display()`, `sub__font`, `sub_locate`.
