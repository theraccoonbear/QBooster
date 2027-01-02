# ADR-1701: The `_RESIZE` family: what qb64pe does (draft; the browser rule is still to be decided)

- **Status:** Draft: oracle findings only, nothing is implemented
- **Date:** 2027-01-01
- **Related:** issues #701, #337, #316 (M6), #551; ADR-0004, ADR-1054, ADR-1055, ADR-1326, ADR-1331

## Context

`_RESIZE` (a statement and a function), `_RESIZEWIDTH`, `_RESIZEHEIGHT`, `_SCALEDWIDTH` and `_SCALEDHEIGHT` are not in qbooster yet. The cases below pin what qb64pe 4.5.0 does, blessed in the container under Xvfb without a window manager. They are in `conformance/pending/` (ADR-0004). The user's resize is made by `scripts/xinject.c`'s step `resize W H` (ADR-1055).

## What qb64pe does

### Events and sizes

- With `$RESIZE:ON`, `_RESIZE` is -1 once after a resize and 0 until the next one. `_RESIZEWIDTH` and `_RESIZEHEIGHT` are the window's size in pixels; they stay after the read, and the screen keeps its size (`win_resize_event`).
- Several resizes before a read give one event and the latest size, also when the window comes back to the size it had. A resize to the size the window already has gives no event. Reading the size does not clear the event (`win_resize_latest`).
- The default window opens at 640 by 400 without an event, and both sizes read 0 until the window's size changes. `_SCALEDWIDTH` and `_SCALEDHEIGHT` read 640 and 400 from the start. Each `SCREEN` that changes the window's size raises an event, for 32-bit, palette and text screens alike; one of the same size does not (`win_resize_initial`).
- Without `$RESIZE`, `_RESIZE` is 0, but `_RESIZEWIDTH` and `_RESIZEHEIGHT` report each new size all the same (`win_resize_initial_off`).
- Without automatic display, `SCREEN` changes the window's size at the next `_DISPLAY`, and the event comes then. A resize by the user raises its event without a `_DISPLAY` (`win_resize_display`).
- On a text screen the sizes are pixels too, not columns and rows, and need not be a multiple of the cell (`win_resize_text`).
- A program that answers with a `SCREEN` of exactly the window's size raises no event. One of another size, smaller or larger, sets the window to that size and raises one: the program's own change is not told apart from the user's (`win_resize_answer`).
- Entering full screen raises an event with the display's size, leaving it one with the screen's size. In `_SQUAREPIXELS` the scaled size is that of the picture, without the bars: 1280 by 800 for a 320 by 200 screen on a 1280 by 1024 display (`win_resize_fullscreen`).

### The statement

- Accepted forms: `_RESIZE` alone, `ON`, `OFF`, each of the two with `, _STRETCH` or `, _SMOOTH`, and `, _STRETCH` and `, _SMOOTH` without a first word. None raises an error (`win_resize_forms`, `win_resize_forms_off`).
- Without a first word, on or off stays as it was. Without a word after the comma, scaling ends; `_RESIZE` alone therefore only ends the scaling (`win_resize_forms`).
- While off, `_RESIZE` is 0 and the window goes back to the screen's size after a resize, also with a scaling word (`win_resize_forms_off`). `OFF` in an enlarged window puts it back as well (`win_resize_statement_off`).
- Events are recorded while off and not lost: the next `_RESIZE ON` makes `_RESIZE` read -1 for a resize that came before it, the program's own `SCREEN` included, without `$RESIZE` too (`win_resize_statement`, `win_resize_statement_off`).

### Scaling

- With `$RESIZE:STRETCH` or `:SMOOTH`, or the statement's words, the screen fills the window, and `_SCALEDWIDTH` and `_SCALEDHEIGHT` are the window's size. With `ON` alone they are the screen's (`win_resize_scaled`, `win_resize_scaled_smooth`, `win_resize_event`).
- The window keeps the screen's shape: qb64pe follows a resize that changes the shape with one of its own. When one edge moved, the other follows; when both moved, the one that moved further decides. The size computed is cut to a whole number: 501 wide gives 313 high for a 320 by 200 screen (`win_resize_scaled`). Read after both, they are one event.
- `_RESIZE ON, _STRETCH` in a window that already has another shape changes its size at once: 640 by 480 becomes 640 by 400. `_RESIZE ON` then ends the scaling and leaves the window's size (`win_resize_scaled_late`).

### Mouse

- With `ON`, `_MOUSEX` and `_MOUSEY` are the window's pixels, clamped to the screen's last column and row (`win_resize_mouse`). With `STRETCH` they are the screen's pixels: 301, 151 in a window twice the size is 150, 75 (`win_resize_mouse_stretch`).

### Without a window

- In a `$CONSOLE:ONLY` program the functions read 0, 0 and 0, and 640 and 400 for the scaled size; the statement does nothing and raises no error (`resize_console`).
- Under `$SCREENHIDE` the same, until `_SCREENSHOW` opens the window; its change to the screen's size is then an event (`win_resize_hidden`).

### The picture in the window

Compared by `scripts/window-text-test.sh` with a 320 by 200 screen in a window made 500 by 300:

- `ON`: the screen is at the top left at its own size and the rest is black. qbooster's sdl2 window shows the same pixels (`window-text/resize_on`), which settles the point ADR-1326 left open.
- No `$RESIZE`: qb64pe's window is 320 by 200 again. qbooster's stays 500 by 300.
- `STRETCH` and `SMOOTH`: qb64pe's window is 500 by 312 and the screen fills it, with hard edges for `STRETCH` and filtered for `SMOOTH`. qbooster's stays 500 by 300.

The last two differ today, so their programs are not in `conformance/window-text/`, which has no pending cases. They are `resize_on.bas` with another `$RESIZE` line, or none.

### Rejected forms

qbooster's `conformance/errors/` cases have no pending form, so qb64pe's messages are recorded here for the change that adds the words:

| Form | Message |
|---|---|
| `_RESIZE FOO`, `_RESIZE 1`, `_RESIZE STRETCH`, `_RESIZE _STRETCH`, `_RESIZE _SMOOTH`, `_RESIZE ON _STRETCH`, `_RESIZE ON OFF`, `_RESIZE (ON)`, `_RESIZE (ON, _STRETCH)` | `Syntax error - Reference: _RESIZE [{ON\|OFF}][, {_STRETCH\|_SMOOTH}]` |
| `_RESIZE ,`, `_RESIZE ON,`, `_RESIZE OFF,` | the same |
| `_RESIZE ON, FOO`, `_RESIZE ON, 1`, `_RESIZE , FOO`, `_RESIZE ON, STRETCH`, `_RESIZE ON, ON` | the same |
| `_RESIZE ON, _STRETCH, _SMOOTH`, `_RESIZE ON, _STRETCH _SMOOTH`, `_RESIZE ON, _STRETCH 1` | the same |
| `x = _RESIZE(1)`, `x = _RESIZE(ON)` | `Incorrect number of arguments - Reference: _RESIZE` |
| `x = _RESIZEWIDTH(1)` and the same for `_RESIZEHEIGHT`, `_SCALEDWIDTH`, `_SCALEDHEIGHT` | `Incorrect number of arguments - Reference: ` and the name in capitals |
| `x = _RESIZE()` and the same for the other four | `Expected (...)` |
| `_RESIZE = 1` and the same for the other four | `Expected variable =, look for conflict with a CONST name` |
| `_RESIZEWIDTH`, `_RESIZEWIDTH 1`, `_SCALEDHEIGHT` as statements | `Syntax error` |

### qb64pe's own IDE

Seen in screenshots of the IDE in the container, its window resized with `resize W H`; its cells are 8 by 16 pixels.

| Window asked for | Window afterwards | Columns by rows |
|---|---|---|
| (first start) | 960 by 640 | 120 by 40 |
| 1000 by 704 | the same | 125 by 44 |
| 1003 by 709 | 1000 by 704 | 125 by 44 |
| 800 by 600 | 800 by 592 | 100 by 37 |
| 1270 by 1000 | 1264 by 992 | 158 by 62 |
| 648 by 416 | the same | 81 by 26 |
| 600 by 380, from 648 by 416 | 640 by 400 | 80 by 25 |
| 639 by 399, 480 by 300, 320 by 200 and 100 by 100, from 80 by 25 cells | the same | 80 by 25, cut off at the right and the bottom |

- The grid follows the window in whole cells, rounded down, and the window is then set to the grid's size. The smallest grid is 80 by 25. In a window that is made smaller while the grid is at that size already, the window is left as it is and the picture is cut off.
- A resize about one second after the start made the window larger but the grid stayed, with black around it, in 4 runs of 4, until the next resize. One about five seconds after the start was followed in 3 runs of 3. One made as soon as the window was there was undone in 4 runs of 5; in the fifth the window kept the new size and the grid did not follow.
- With a menu open, the resize was followed and the menu closed (2 runs of 2). With a dialog open, the window went back to its size and the dialog stayed; so did it under the dialogs at the start.
- The size is kept: after an exit at 1200 by 800 the next start opened at that size.

## Decision

Still to be decided: the browser rule, that is, what a change of the page's size does to a program's window, its events and a text grid. Nothing else is decided here either.

## Consequences

- ADR-1326 says that no value a program can read depends on the `$RESIZE` mode. With this family that no longer holds: `_RESIZE`, `_SCALEDWIDTH` and `_SCALEDHEIGHT` do.
- The headless backend does not know the input script's `resize` step yet, so these cases cannot leave `conformance/pending/` before it does.
- **Not verified:** a window manager, which may limit or refuse sizes and sends many resizes during one drag (the dev image has none), and qb64pe on Windows and macOS.

## Evidence

The cases named above; `scripts/xinject.c`; `scripts/window-text-test.sh resize_on`.
