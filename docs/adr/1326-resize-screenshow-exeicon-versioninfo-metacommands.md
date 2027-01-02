# ADR-1326: $RESIZE, $SCREENSHOW, $EXEICON and $VERSIONINFO follow qb64pe's prepass

- **Status:** Accepted
- **Date:** 2026-12-25
- **Related:** #326, ADR-1343, ADR-1054, ADR-1041, ADR-1701

## Context

qb64pe 4.5.0's prepass (`source/qb64pe.bas`) handles these metacommands by keeping state, not by emitting code at the line:

- `$SCREENHIDE` and `$SCREENSHOW` set `ScreenHideOn` to 1 and 0; the last one in the source decides `screen_hide_startup`.
- `$RESIZE:OFF`, `:ON`, `:STRETCH` and `:SMOOTH` set `ResizeOn` and `ResizeScale` to 0/0, 1/0, 1/1 and 1/2; the last one decides the `ScreenResize` and `ScreenResizeScale` that libqb reads at startup (`resize_snapback` off, `resize_auto` 1 or 2). Any other `$RESIZE` text is `Syntax error`, trailing text included.
- `$EXEICON:'file'` checks its syntax and that the file exists, on every platform (`File '...' not found`, `Expected $EXEICON:'filename'`, `$EXEICON already defined in line N`), and `$VERSIONINFO:key=value` checks its key and, for `FILEVERSION#` and `PRODUCTVERSION#`, four comma-separated numbers; only a Windows build embeds the resources.

Probed with qb64pe 4.5.0 in the container (`conformance/meta_*`, `conformance/win_resize_*`, `conformance/win_meta_screen*`, `conformance/errors/meta_*`).

## Decision

- The parser keeps the last `$RESIZE` mode (0 off, 1 on, 2 stretch, 3 smooth) and `$SCREENSHOW` clears `screen_hide`, as the prepass does. A program with a non-zero mode calls `qbrt_resize(mode)` at startup, which reaches the backend through `qbrt_plat_window_resize(mode)` (replacing `qbrt_plat_window_resize_stretch`).
- The screen keeps its size, and `_DISPLAY`, `_AUTODISPLAY`, `_FULLSCREEN` and `_SMOOTH` read as without the mode (`win_resize_on`, `_off`, `_stretch`, `_smooth`, `_last`). What `_RESIZE`, `_SCALEDWIDTH`, `_SCALEDHEIGHT` and, in a resized window, `_MOUSEX` and `_MOUSEY` read depends on it (ADR-1701). On the window the effect is this: the sdl2 backend makes it resizable for every mode but OFF, where it goes back to the screen's size, gives it the screen's shape and fills it with the screen for STRETCH and SMOOTH (ADR-1701) and filters the scaling for SMOOTH; the browser backend stretches for STRETCH and SMOOTH, filtered for SMOOTH; headless and the other backends ignore it. With `$RESIZE:ON` alone the screen keeps its size at the top left of a larger window (`window-text/resize_on`).
- `$EXEICON` and `$VERSIONINFO` are checked in the lexer with qb64pe's checks and messages; nothing is embedded (ADR-1343). `./` names are taken from the main source's directory and other names from the current directory, as qb64pe does. Where qb64pe words the missing-file message with an absolute path (a name with a directory part, or one starting `./`), qbooster writes the path as joined. qb64pe's warning for a `$VERSIONINFO` string value without quotes is not given.

## Consequences

- `$RESIZE`, `$SCREENSHOW`, `$EXEICON` and `$VERSIONINFO` are no longer rejected. The `_RESIZE` statement and functions are ADR-1701's.
- `$RESIZE` sets the same state at startup that the `_RESIZE` statement changes later (libqb's `resize_snapback` and `resize_auto`; ADR-1701).
