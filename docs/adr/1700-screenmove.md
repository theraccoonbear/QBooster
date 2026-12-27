# ADR-1700: _SCREENMOVE and _SCREENICON act on the window; error 5 before it is started

- **Status:** Accepted
- **Date:** 2026-12-27
- **Related:** issues #700, #337, #316 (M6), #551, #703; ADR-1343 (amended), ADR-1054, ADR-1337, ADR-1691

## Context

qb64pe 4.5.0 (`internal/c/libqb.cpp` `sub__screenmove`, `sub_screenicon`, `func_screenicon`, `func_windowexists`; `source/subs_functions/subs_functions.bas`):

- `_SCREENMOVE` compiles with `x, y`, with `_MIDDLE`, with neither and with both (`[{_Middle}][?,?]`); neither and both are error 5 when they run, in a `$CONSOLE:ONLY` program too (`screenmove_forms`). Other forms are `Syntax error - Reference: _SCREENMOVE x, y or _SCREENMOVE _Middle` (`errors/screenmove_*`). A float argument is rounded to a LONG.
- With an error pending, one raised by evaluating an argument, `_SCREENMOVE` returns at once. In full screen it does nothing.
- `_SCREENMOVE` and the `_SCREENICON` statement need the window started (`NEEDS_GLUT`): under `$SCREENHIDE` they are error 5 until `_SCREENSHOW`. In a `$CONSOLE:ONLY` program that check is compiled out and they do nothing (`screenmove_hidden`, `screenmove_console`).
- A coordinate outside the LONG range compiles and raises no error; its low 32 bits are used (`window-text/screenmove` [large]).
- x and y are the place of the window's frame: freeglut passes them to `XMoveWindow`, and a window manager puts the corner of the frame there.
- `_MIDDLE` puts the window at half the display's size less half the window's, for the window's size at that moment.
- `_SCREENICON` as a function is 0 on Linux. `_SCREENEXISTS` is -1 in a `$CONSOLE:ONLY` program, 0 while the window has not been started and 1, not -1, once it has, so `NOT _SCREENEXISTS` is -2 then.


## Decision

1. `qbrt_screenmove`, `qbrt_screenicon`, `qbrt_screenicon_get` and `qbrt_screenexists` (`runtime/gfx/qbrt_window.c`) port the four functions. "The window is started" is `qbrt_gfx_screen_shown()`: qbooster has no `_SCREENHIDE` yet, which in libqb hides the window and leaves it started, so #703 has to keep the two apart.
2. `qbrt_plat_window_move(x, y, middle)` and `qbrt_plat_window_minimise()` (`runtime/platform.h`) tell the backend. sdl2 calls `SDL_SetWindowPosition` and `SDL_MinimizeWindow`, and keeps both for a window not yet open. SDL places the corner of the screen inside the frame, so the frame's left and top (`SDL_GetWindowBordersSize`) are added to x and y, for an open window and again once a window placed earlier has opened; on Android, iOS, the Switch and the Vita, where the window is the screen, they do nothing. Headless and the browser do nothing.
3. This amends ADR-1343: on every target `_SCREENMOVE` and `_SCREENICON` have no effect in a program without a window, but raise error 5 in a program whose window has not been started, as point 6 there asks of argument checks.
4. The diagnostics are qb64pe's texts (`parse_screenmove`, `sema_screenmove`, `parse_no_args`, `type_no_args` in `compiler/src/bi_gfx.c`).

## Consequences

- The window's place is compared with qb64pe's under Xvfb with no window manager: `scripts/xshot.c -p` reads it and `scripts/window-text-test.sh` requires it to be the same for a program marked `' place: yes`.
- Without a window manager minimising changes neither window, so the request is compared instead: freeglut and SDL both call `XIconifyWindow`, which sends WM_CHANGE_STATE to the root window, and `scripts/xshot.c -m` counts those requests (`window-text/screenicon`).
- `runtime/tests/window/sdl_place.c` checks the sdl2 backend alone, under SDL's dummy driver and with a stand-in for `SDL_GetWindowBordersSize`: the frame's left and top are added for an open window and for one placed before it opens, and in full screen `_SCREENMOVE` does nothing. Its expected values come from the sources of libqb and freeglut, not from a run of qb64pe.
- `_MIDDLE` centres the window on SDL's display 0. qb64pe centres it on the whole X screen, which spans all displays, so with more than one display the two differ. SDL's place is kept: qb64pe's can be split across two displays.
- **Not verified:** the place of the frame and real minimising under a window manager (the dev image has none), and qb64pe's window in full screen, where it applies the request some time after the statement. These are hand checks (#715). SDL may not know the frame's size yet when a window has just opened; the window is then placed as if it had no frame.
- The sdl2 window opens with the first frame, qb64pe's at the start of the program. A move before then is applied when the window opens; after `_MIDDLE` the window opens in the middle at the size of that first frame.
- A window manager may place the window elsewhere, for the sdl2 window as for qb64pe's; under Wayland a program cannot place its window at all.

## Evidence

`conformance/screenmove_console`, `screenmove_window`, `screenmove_hidden`, `screenmove_forms`, `conformance/window-text/screenmove`, `conformance/window-text/screenicon`, `runtime/tests/window/sdl_place.c`, `conformance/errors/screenmove_*`, `screenicon_*`, `screenexists_*`.
