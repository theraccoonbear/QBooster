# ADR-1337: _TITLE and _TITLE$ keep the title in the runtime and tell the backend

- **Status:** Accepted
- **Date:** 2026-12-27
- **Related:** issues #337, #694, #316 (M6), #551; ADR-1041, ADR-1054, ADR-1343, ADR-1655

## Context

qb64pe 4.5.0 (`internal/c/libqb.cpp` `sub__title`, `func__title`; `internal/c/libqb/src/glut-main-thread.cpp`; `source/subs_functions/subs_functions.bas`):

- `_TITLE text$` takes exactly one string. It stores the text with one NUL byte added, and `_TITLE$` returns that buffer as a C string, so a title is cut at its first NUL byte (`title_basic`).
- With an error pending, one raised by evaluating the argument, `_TITLE` returns at once and the title stays as it was (`title_arg_error`).
- `_TITLE$` before any `_TITLE` is the empty string, although the window opens as "Untitled" (`glutCreateWindow("Untitled")`, `window-text/default`).
- The messages for rejected forms are qb64pe's: `Syntax error - Reference: _TITLE text$` (no argument, a comma before or after the argument, two arguments), `String required for sub` (a number), `Incorrect number of arguments - Reference: _TITLE$` (any argument to the function).

Before this change qbooster rejected both keywords, and the window of the sdl2 backend carried the executable's file name as its title (ADR-1054 item 3).

## Decision

1. `qbrt_title` (`runtime/gfx/qbrt_window.c`) does nothing with an error pending; otherwise it keeps a copy of the text cut at its first NUL; `qbrt_title_get` returns it, or "" before any `_TITLE`. This holds for every backend, including headless ones, so `_TITLE$` reads back what `_TITLE` set with or without a window.
2. `qbrt_plat_window_title(const char *)` (`runtime/platform.h`) tells the backend: sdl2 keeps the title for a window not yet open and calls `SDL_SetWindowTitle` for an open one; the browser sets `document.title` (UTF-8, `qbrt_browser_js_title` in `runtime/backends/browser/browser.js`), in place of the title `page.js` took from `config.js`; headless does nothing.
3. The sdl2 window opens as "Untitled" until `_TITLE` is called, as qb64pe's does, in place of the executable's file name (this replaces the title sentence of ADR-1054 item 3).
4. The diagnostics are qb64pe's texts (`parse_title`, `sema_title`, `type_title_get` in `compiler/src/bi_gfx.c`); `errors/title_*`.

## Consequences

- The window title that qb64pe shows is compared with the sdl2 backend's under Xvfb: `scripts/xshot.c` reads `_NET_WM_NAME` (`-t FILE`) and `scripts/window-text-test.sh` requires the two titles to be equal for every program of `conformance/window-text/`.
- The browser path is built only with Emscripten and is not run by `make test`. `scripts/web-test.mjs --check title` (`scripts/web-test.sh`, CI job `web`, both builds) covers it in headless Chrome: `runtime/tests/browser/title.bas` sets a title with a character outside ASCII then one cut at its NUL byte and then the empty one, and each time `document.title` must be what `_TITLE$` is in qb64pe. Until #694 `browser.js` had no `qbrt_browser_js_title`, so a program that calls `_TITLE` did not link for the browser.
- A program under `$CONSOLE:ONLY` has no window; the title is only remembered.

## Evidence

`conformance/title_basic`, `title_window`, `title_arg_error`, `runtime/tests/browser/title`, `conformance/window-text/title`, `title_early`, `default`, `conformance/errors/title_*`.
