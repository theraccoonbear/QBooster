# ADR-1169: A program without $CONSOLE has a window and no console; its END fails fast headless

- **Status:** Accepted
- **Date:** 2026-12-15
- **Related:** issues #169, #48, #46; ADR-1041, ADR-0016

## Context

On Linux SSS's `sss.bas` has no `$CONSOLE` (only under `$IF WIN`): it is a window-only program. qbooster accepted only `$CONSOLE:ONLY` and `$CONSOLE` programs. SSS prints `--version` and `--help` through `OPEN "/dev/stdout"` and leaves through SYSTEM.

qb64pe 4.5.0, measured with window cases under `xvfb-run` in the dev image (ADR-1041), a program without `$CONSOLE`:

- starts with `_DEST`, `_SOURCE` and `_DISPLAY` on SCREEN 0 page 0 (-2), as a `$CONSOLE` program does;
- has no console image: libqb's `main` creates it only `if (console)`, and `func__console` returns `console_image`, which stays -1. `_DEST _CONSOLE` and `_SOURCE _CONSOLE` are therefore `_DEST -1`, error 258; `_CONSOLE ON` and `OFF` do nothing (`sub__console` returns when there is no console);
- writes PRINT to the screen page, never to stdout; `OPEN "/dev/stdout"` reaches stdout;
- gives its first `_NEWIMAGE` handle -10, the index the console image would have taken;
- otherwise follows the window rules of ADR-1041 (`$SCREENHIDE`, `SCREEN handle`, `_DISPLAY`, `_AUTODISPLAY`).

END (and falling off the end) shows "Press any key to continue" in the window and waits for a key; it writes nothing to stdout. The headless backend has no keyboard, so that wait would never end.

## Decision

- A program without `$CONSOLE` compiles as a windowed program without a console: the generated code calls `qbrt_gfx_startup(1, screen_hide, 0)`, which sets up the screen pages and no console image, and `_CONSOLE` answers -1.
- `qbrt_gfx_startup` sets up the image store at once for a windowed program, so PRINT as its first statement already goes to the screen page (before, PRINT before any graphics call reached stdout).
- END in such a program fails fast through `qbrt_unimplemented()` (ADR-0016). SYSTEM exits silently as before. (Superseded for END: ADR-1628 waits for a key.)
- Window cases without `$CONSOLE` report through `OPEN "/dev/stdout"` (`win_noconsole`, `win_noconsole_shown`). The former `conformance/errors/no_console.bas` is removed.

## Consequences

`sss.bas` compiles as it is on Linux. An unhandled runtime error still ends the program with the message on stderr and status 1 (ADR-0006), where qb64pe shows a dialog in the window. A program without `$CONSOLE` that relies on END waiting for a key stops with the fail-fast message instead; an interactive backend (#54, #55) can implement the wait.

## Evidence

`conformance/win_noconsole.bas`, `conformance/win_noconsole_shown.bas` (blessed with `scripts/dev.sh scripts/bless.sh`), `conformance/failfast/end_no_console.bas`; libqb.cpp `main` (`if (console) { console_image = func__newimage(80, 25, 0, 0); ...}`), `func__console`, `sub__console`, `sub__dest`.
