# ADR-1701: The `_RESIZE` family: the runtime keeps the window's size, and the browser page reports its own

- **Status:** Accepted for the compiler, the runtime, the headless backend and the sdl2 window; for the browser page built, with three choices that are still to be decided
- **Date:** 2027-01-01
- **Related:** issues #701, #337, #316 (M6), #551; ADR-0004, ADR-1054, ADR-1055, ADR-1066, ADR-1326, ADR-1331, ADR-1711, ADR-1930, ADR-1959

## Context

`_RESIZE` (a statement and a function), `_RESIZEWIDTH`, `_RESIZEHEIGHT`, `_SCALEDWIDTH` and `_SCALEDHEIGHT` were not in qbooster. The cases below pin what qb64pe 4.5.0 does, blessed in the container under Xvfb without a window manager. The user's resize is made by `scripts/xinject.c`'s step `resize W H` (ADR-1055).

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
- A `SCREEN` during full screen raises no event and leaves the window's size; the scaled size becomes the new picture's, and leaving gives the window that screen's size (`win_resize_fullscreen_screen`). Leaving also drops a size that the user gave the window before (`win_resize_fullscreen_stretch`).

### The statement

- Accepted forms: `_RESIZE` alone, `ON`, `OFF`, each of the two with `, _STRETCH` or `, _SMOOTH`, and `, _STRETCH` and `, _SMOOTH` without a first word. None raises an error (`win_resize_forms`, `win_resize_forms_off`).
- Without a first word, on or off stays as it was. Without a word after the comma, scaling ends; `_RESIZE` alone therefore only ends the scaling (`win_resize_forms`).
- While off, `_RESIZE` is 0 and the window goes back to the screen's size after a resize, also with a scaling word (`win_resize_forms_off`). `OFF` in an enlarged window puts it back as well (`win_resize_statement_off`).
- Events are recorded while off and not lost: the next `_RESIZE ON` makes `_RESIZE` read -1 for a resize that came before it, the program's own `SCREEN` included, without `$RESIZE` too (`win_resize_statement`, `win_resize_statement_off`).

### Scaling

- With `$RESIZE:STRETCH` or `:SMOOTH`, or the statement's words, the screen fills the window, and `_SCALEDWIDTH` and `_SCALEDHEIGHT` are the window's size. With `ON` alone they are the screen's (`win_resize_scaled`, `win_resize_scaled_smooth`, `win_resize_event`).
- The window keeps the screen's shape: qb64pe follows a resize that changes the shape with one of its own. When one edge moved, the other follows; when both moved, the one that moved further decides. The size computed is cut to a whole number: 501 wide gives 313 high for a 320 by 200 screen (`win_resize_scaled`). Read after both, they are one event.
- `_RESIZE ON, _STRETCH` in a window that already has another shape changes its size at once: 640 by 480 becomes 640 by 400. `_RESIZE ON` then ends the scaling and leaves the window's size (`win_resize_scaled_late`).
- A `SCREEN` of another shape does not give the window the new screen's size: the window keeps its width and gets the height that the new shape asks for. After `SCREEN 12` (640 by 480), `SCREEN 13` (320 by 200) leaves a window of 640 by 400, and after 800 by 600 one of 800 by 500, so the screen is shown enlarged and `_MOUSEX` and `_MOUSEY` are divided by that scale (`win_resize_screen_stretch`, `win_resize_screen_smooth`).
- The window gets the new screen's size when it had that shape already, or the last shape that the scaling gave it: 1.6 to 1 at the start, then the shape of the last correction. So `SCREEN 12` after the start, and 800 by 600 after a user's resize that was corrected to 900 by 562, are followed exactly (the same cases).
- The width leads there because the change is the program's own. libqb compares the window with the size it had before, and freeglut reports a program's change twice, so that both sizes are the same and its last test, the width, decides. A user's resize is reported once: when the lower edge alone moved under `ON`, a later `_RESIZE ON, _STRETCH` lets the width follow the height (`win_resize_scaled_edge`).
- A correction that comes to the size the window already has, as at 333 by 208, still raises an event (`win_resize_scaled_edge`).

### Mouse

- With `ON`, `_MOUSEX` and `_MOUSEY` are the window's pixels, clamped to the screen's last column and row (`win_resize_mouse`). With `STRETCH` they are the screen's pixels: 301, 151 in a window twice the size is 150, 75 (`win_resize_mouse_stretch`).

### Without a window

- In a `$CONSOLE:ONLY` program the functions read 0, 0 and 0, and 640 and 400 for the scaled size; the statement does nothing and raises no error (`resize_console`).
- Under `$SCREENHIDE` the same, until `_SCREENSHOW` opens the window; its change to the screen's size is then an event (`win_resize_hidden`).

### The picture in the window

Compared by `scripts/window-text-test.sh` with a 320 by 200 screen in a window made 500 by 300, or 640 by 300 with a scaling word:

- `ON`: the screen is at the top left at its own size and the rest is black (`window-text/resize_on`), which settles the point ADR-1326 left open.
- No `$RESIZE`, and `_RESIZE OFF` afterwards: the window is 320 by 200 again (`window-text/resize_none`, `resize_off`).
- `STRETCH` and `SMOOTH`: the window is 640 by 400 and the screen fills it, with hard edges for `STRETCH` and filtered for `SMOOTH` (`window-text/resize_stretch`, `resize_smooth`).
- `_RESIZE ON` after that leaves 640 by 400, with the screen at the top left (`window-text/resize_stretch_end`).

qbooster's sdl2 window shows the same pixels in each but `SMOOTH`, whose filter is rounded differently: 7116 of 256000 pixels differ, by at most 5 of 255 (`resize_smooth` allows 8). At a scale that is not a whole number `STRETCH` differs a little too: in a window of 500 by 312, 87 of 156000 pixels, all where a window pixel's middle falls on the edge between two screen pixels, took the other neighbour.

### Rejected forms

qb64pe's messages; each form has its case (`errors/resize_*`, `resizewidth_*`, `resizeheight_*`, `scaledwidth_*`, `scaledheight_*`):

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

- The runtime keeps the window's size, the pending event and the on and scaling states (`runtime/gfx/qbrt_window.c`), as ports of libqb's `sub__resize`, `func__resize`, `GLUT_RESHAPE_FUNC` and the part of `GLUT_DISPLAY_REQUEST` that changes the window's size. A backend reports only what the user did, so every backend gives a program the same values.
- libqb applies the rules when it draws a frame. The runtime applies them when the program asks for one of the five values, at `_DISPLAY`, and before and after a resize of the user's. The frame is the display page while automatic display is on, and the page that the last `_DISPLAY` showed while it is off.
- `QBRT_EV_RESIZE` is a new event of `qbrt_plat_poll_input`, with the new size in `x` and `y`. One with the size the window already has is none.
- `qbrt_plat_window_resize(mode)` may be called at any time, with the new mode `QBRT_RESIZE_OFF` too. The statement calls it with the state that it leaves.
- The five functions read the input first, so they yield and are in `compiler/src/asyncify.c`.
- The headless backend has no window. Its input script has the step `resize W H`, and its `move` steps are window pixels: with a scaling word, `_MOUSEX` and `_MOUSEY` divide them by the scale of the window that the runtime counts with. The libretro core gets the pointer as a screen pixel from its frontend, so its scale is always 1 (`scripts/libretro-test.sh`, `stretch.bas`).
- A case with `' not-backend: NAME` among its first five lines is skipped on that backend, as a fail-fast case is (ADR-1655). Naming the headless backend there is a failure on x86-64 Linux, where every case must run.
- A window side is at most 32767 pixels, so that the arithmetic cannot overflow: the input script refuses more, and a correction is cut to it.

### The sdl2 window

- The runtime sets the window's size with `qbrt_plat_window_size(w, h)`, wherever libqb calls `glutReshapeWindow`; the backend no longer picks one itself. It is called before a frame is shown, so a window opens at its size. Headless, libretro and the browser do nothing there.
- `SDL_WINDOWEVENT_SIZE_CHANGED` gives the newest size, in the renderer's pixels, a slot of its own: the event queue drops events when it is full. A size that the runtime counts with already, its own included, is not reported.
- The size is handed to the runtime as `QBRT_EV_RESIZE`, or at once when the backend reads the window's events by its own clock, so that the window goes back or gets its shape also in a program that reads no input.
- Not every size that the window gets is its user's. A window manager may refuse the size that the runtime set, round it to whole cells, give another one a moment later, or apply it late, so that an older size is seen first. Answered each time with a correction, it could go on for ever, or make the window smaller step by step. So the backend tells sizes apart:
  - The size from before the last one set, or one of the last four that the program set, is not reported at once. If the window still has it 400 ms after the last size was set, it is reported with value 1.
  - Another size that comes instead of the one set is reported with value 1 at once when it is within 16 pixels of the one set, else the third time in a row. So is the size last reported when it comes again less than 250 ms after the one set. A different size as soon after that, or any size less than a second after it, can be a quick user's as well as a system's, and gets value 1 only the ninth time in a row (`win_resize_scaled` has four in a row that must all be corrected). 400 ms after the third or ninth time the runtime tries once more, since a user who drags an edge is as quick as such a window manager.
  - At value 1 the runtime leaves the window alone and reports that size until the program changes its screen or the `_RESIZE` state. So the functions tell the window's real size.
  - Limit: a window manager that takes each size back only after a second or more cannot be told from a user, so the two go on answering each other, at most once a second.
  - These numbers are chosen, not measured on window managers: 16 pixels is about one character cell, the largest step a window manager is expected to round by; 3 is the fewest that tells insistence from one or two late answers; 250 ms is shorter than a person's next deliberate resize; 400 ms leaves a slow window manager time to answer, and is still a short time to see a wrong shape.
- `_RESIZE ON` and `OFF` call `SDL_SetWindowResizable`; during full screen that waits for its end.
- In full screen the runtime takes the display's size from the backend's event and computes the picture's. On leaving it sets the screen's size; where a `$RESIZE:STRETCH` or `:SMOOTH` window is enlarged, the enlarged size or the larger one that its user had chosen (ADR-1054).
- The headless input script's `resize W H` gives the real window that size too, when there is one.
- On mobile and consoles the window is the display: no size is reported.

### The browser page

A page cannot give its window another size, and what it has room for is not what a program asks for. So the page tells a program with `$RESIZE:ON` or `_RESIZE ON` the size that it has room for, as if a person had dragged the window to it, and draws what the program makes of that.

**The size** (`browser.js`, `qbrtWebPart`, `qbrtWebUnit` and `qbrtWebWanted`):

1. The *part* is the stage by its layout size (`clientWidth`, `clientHeight`), less fixed strips: 40 pixels (48 on a touch device) at the side or, in a stage that is not wider than 1.6 to 1, above, where the size buttons of ADR-1959 are in the stage; and what is below the top of the link to the credits. In full screen it is all of the stage. It does not depend on where the screen is. Where nothing is left for it, it counts as not shown.
2. The *base* is the size of the first screen that the program showed, 960 by 640 for the IDE. It never changes.
3. The *unit* is the number of the page's pixels for one of the program's: 1, or less where the base would not fit; with `?scale=N` it is N. Where the base would fit only at less than a half, as in a stage of 1700 by 100, letters of 8 by 16 would be smaller than 4 by 8 and could not be read. There the unit is 1 again, and the stage shows the middle of a screen that it cuts off, as it did before this; "Fill the window" shows all of it.
4. The size is the part divided by the unit, cut to whole pixels (with 0.01 added, as a quotient can come out a little too small), and never below the base.
5. **The limit:** in a part of more than 4 million of the page's pixels the unit rises with the square root of the area, so that the program's screen stays at 4 million. In a flat or narrow part the unit cannot rise, as the base would not fit: there the long side ends at the 4 million, and the screen is in the middle of the part. A part of 5000 by 330 gives the IDE 6250 by 640. Only a base that is larger itself is over the limit. Measured in CI, run 53281901371 (headless Chrome without a graphics card, the two builds; the middle of 1.5 s of a program that draws without a pause, from the use of the program's picture to the end of `qbrt_browser_js_present`):

   | Screen | Pixels | A frame, JSPI build | Asyncify build | Frames in 1.5 s |
   |---|---|---|---|---|
   | 960 by 640 | 0.6 million | 1.4 ms | 1.1 ms | 90, 90 |
   | 1920 by 1080 | 2.1 million | 4.5 ms | 3.6 ms | 90, 90 |
   | 2560 by 1600 | 4.1 million | 8.9 ms | 7.2 ms | 90, 90 |
   | 3840 by 2160 | 8.3 million | 18.7 ms | 18.4 ms | 64, 61 |

   At 4 million a frame takes about half of the 16.7 ms that there are at 60 a second, which leaves the other half to the program; at 8 million it takes more than all of them. (The next run had 6.1 and 12.6 ms for the last two with the JSPI build: the runners differ.) A window of 2560 by 1440 is below the limit, and one of 3840 by 2160 has a unit of about 1.4. Just above the limit the picture is made sharp as well, which costs as much again: 15.4 ms for a frame of the IDE of 2536 by 1568 (run 53288015840). The IDE draws only when something changes, and the blinking cursor is such a change.

**When it is sent.** 100 ms after the last change, the newest size only, and only when it is another one than the last that was sent. At the start the last one is that of the first screen. It waits in a slot of its own, which the program's next read of its input finds before every key. None is sent while `_RESIZE` is off, during the program's own full screen, with touch controls or while the stage is not shown; the size of afterwards is sent if it is another one. The program's own full screen counts from the request until the browser has left it again, as both can take longer than the 100 ms. A size that waits when the program asks for it is given after a refusal and dropped otherwise. A request without a key or a click just before it is refused by the browser and repeated with each frame: such a one holds nothing back. Full screen by the page's own button makes the whole page larger and gives a size like any other change. Pinch zoom and the keyboard of a phone change only the visual viewport, which nothing here reads.

**Why there can be no loop.** Nothing in the rule depends on what the program does after its first screen: not on its screen's size, nor on where the screen is, nor on whether the buttons are shown. So each change of the page gives at most one event, whatever the program answers.

**Limit: the functions can tell the runtime's own window size.** The runtime gives its window the screen's size after the program's full screen, at a `SCREEN` of the program, and when `_RESIZE` goes off and on again, as qb64pe does. The page does not send its size again then, since it is not a new one. So until the page's size changes, `_RESIZEWIDTH` and `_RESIZEHEIGHT` are the screen's size and not what the page has room for. To send it again after `_RESIZE ON` would take away the reason why there can be no loop: a program that answers a size with `_RESIZE OFF`, `SCREEN` and `_RESIZE ON` would get it again after each answer, without end.

**Where the screen is.** When the program's screen fits the part at the unit, it is drawn at the unit, or at the whole-number scale of ADR-1066 if that is larger and the screen still fits. Any other screen is placed as before, so a program that does not listen looks as it did. This holds too while `_RESIZE` is off for a time after a size was sent: the IDE does that while it shows a dialog, and its screen stays where it is. The second canvas of ADR-1959 makes it sharp where a pixel is not a whole number of the device's. The place of the canvas decides which pixel the mouse is on, as before.

**`STRETCH` and `SMOOTH`.** The program gets the same size, and the runtime corrects it to the screen's shape, as above, so after a size from the page `_SCALEDWIDTH` and `_SCALEDHEIGHT` tell the size of the picture with the page's pixels at the unit. After the program's full screen, a `SCREEN` of its own or `_RESIZE` off and on they are the size that the runtime gives its window by the rules above, until the page's size changes, while the picture still fills the stage. It does so as before, and `_MOUSEX` and `_MOUSEY` are the screen's pixels. In a page with the buttons in the stage the picture can be larger than the reported size by their strip, since the default never gives way to them (ADR-1959).

**The IDE.** Its cells are 8 by 16 pixels, so its grid is the size divided by that, and up to 7 and 15 pixels of the page stay free. By the measurements above it loses a size that comes in its first seconds: with the repeating below taken out, it had 120 by 40 still after 20 seconds (run 53281901371). No fixed pause would do, as how long the start takes depends on the machine. So the page asks the IDE for a sign:

1. After each size that the IDE has got, the page writes a file, 250 ms later. `web_ide_open&` (ADR-1916), which the page's own additions to the IDE call each time it waits for a key in its editor, and only there, finds that file, deletes it and gives the command `web-ide-grid`.
2. At that sign the grid has either followed or it will not. If the screen is not the size in whole cells, the page gives the size once more: first that of the IDE's screen, then the one wanted, since the runtime takes a size that it has already for none.
3. This is done at most six times for each size of the page, with pauses of 0.25, 0.5, 1, 2, 4 and 8 seconds, each of which begins only after a sign. Only another size of the page begins the count again. So it ends, whatever the IDE does. (`Grid` in `tools/web-ide/commands.mjs`.)
4. The IDE that is built inside the IDE has the same: the call of `web_ide_open&` is the fifth insertion of ADR-1930. Its place is the only optional one: in a source that was changed there, this line alone is left out, Run works, and the IDE inside gets each size once. When none of the five is made, it gets each size once too.

Under a dialog the IDE has `_RESIZE` off: in CI its screen moved to the place of a program without it when a dialog came (run 53285279548, before the rule above for its place), and a size that the page got meanwhile was given once, after the dialog. So nothing is sent then, and the size comes afterwards by the rule above, without being repeated. With a menu open it follows at once or, at the latest, when the menu is closed.

Seen in Chrome in CI, run 53288015840; the page has a strip of its own at the side, or above in a window that is not wider than 1.6 to 1, and the link to the credits below:

| Window | Columns by rows |
|---|---|
| 900 by 560 | 120 by 41, letters smaller than normal |
| 1100 by 700 | 137 by 40 |
| 1280 by 800 | 160 by 46 |
| the same at a zoom of 125% | 140 by 40 |
| 1700 by 1000 | 197 by 61 |
| the same at a zoom of 80% | 250 by 77 |
| 1920 by 1080 | 225 by 66 |
| 2680 by 1600 | 317 by 98, at the limit |
| 3840 by 2160 | 329 by 94, letters 1.45 times as large |
| a phone | 120 by 40 |

**To be decided.** These three are built as follows, and each is a small change:

- The grid grows in the default state too, not only with "Fill the window" or in full screen. Where the screen fills its part by itself, which for the IDE is always, "Fill the window" has no button, by ADR-1959's own rule; over a program that is run from the IDE it is there. (`full` in `qbrtWebLayout`; `cover` in `page.js`.)
- With touch controls no size is sent, so the IDE on a phone or a tablet has 120 by 40 as before. This reaches a laptop with a touch screen too: the controls come on at the first touch and do not go off again (`start` in `touch.js`), so after a single touch the grid keeps its size for the rest of the visit. (`qbrtWebResize`.)
- Letters have the page's normal size, and the browser's zoom makes them larger; there is no control for their size. (`qbrtWebUnit`.)

**Rejected:**

- *A size worked out from the screen's present size or place.* The program's answer would then change what it is told, and two that round differently would go on answering each other.
- *The size in the device's pixels.* On a display with two of them for each of the page's, letters would be half as large, and zoom would do nothing.
- *The sizes of a default that scales by whole numbers*, as for other programs: in a window of 1930 by 1290 the IDE would have 120 by 40 cells twice as large, and in one of 1900 by 1290 237 by 80 small ones.
- *A fixed pause before the first size*, or repeating it by the clock alone: see above.
- *A change of the IDE's own source* for it: the page's build adds lines of its own to the IDE and changes none of the IDE's for this.
- *Events with touch controls:* each turn of the phone would change the grid, and a phone has no room for more than the 120 columns anyway.

## Consequences

- ADR-1326 says that no value a program can read depends on the `$RESIZE` mode. With this family that no longer holds: `_RESIZE`, `_SCALEDWIDTH` and `_SCALEDHEIGHT` do; ADR-1326 says so now.
- **Different from qb64pe:** in the browser a program does not open in a window of its screen's size: with `$RESIZE:ON` it gets an event with the page's size soon after its first screen. And the window of a program that answers with another size does not become that size; the page shows the screen in the middle of its part.
- **Different from qb64pe:** a `$RESIZE:STRETCH` or `:SMOOTH` window on the sdl2 backend opens enlarged (ADR-1054), and the functions report that size: 960 by 600 for a 320 by 200 screen on a 1280 by 1024 display, where qb64pe reports 320 by 200. `_RESIZE ON` then sets the window back to the screen's size, with an event, where qb64pe's has that size already. After full screen such a window has its enlarged size or its user's again, where qb64pe's has the screen's. The cases that print such sizes set `QBRT_WINDOW_ENLARGE=0`.
- **Different from qb64pe:** a resize away and back between two reads of the window's events (4 ms while the program waits, longer while it computes) raises no event, since only the newest size is kept.
- `win_resize_fullscreen` and its two companions stay in `conformance/pending/`: every case of `conformance/` must pass on the headless backend, which never enters full screen and has no display size (`win_fullscreen`: the request stays pending). They pass on the sdl2 backend, and its CI job runs them by name.
- While full screen is in effect the runtime leaves the window's size alone, as libqb does.
- **Not verified:** qb64pe on Windows and macOS.
- **Only a person can check,** as the dev image has no window manager and CI no desktop:
  - dragging an edge and a corner under a real window manager, with no `$RESIZE`, `:ON`, `:STRETCH` and `:SMOOTH`: many sizes in a row, and the correction during the drag;
  - a drag with `:STRETCH` under a window manager that ignores corrections while it lasts: the shape then stays wrong until the next resize;
  - a drag to a wider window with `:STRETCH`: the corrections during it can end it back at the enlarged size;
  - maximising, restoring and tiling or snapping, where the window manager may refuse the screen's shape or size (`runtime/tests/window/sdl_resize.c` has only stand-ins for that, for rounded and for late sizes);
  - that `_RESIZE OFF` takes away the edges and the maximise button, and `ON` brings them back;
  - entering and leaving full screen under a window manager, from an enlarged and from a maximised window;
  - all of these on Wayland, macOS (where a drag holds up the program's events) and Windows, and with a scaled display;
  - in the browser: dragging the window's edge with the IDE open, how its letters look at a zoom that is not a whole number and on a display with several pixels for each of the page's, a very large display, and a tablet with a keyboard and a mouse.

## Evidence

The cases named above; `scripts/xinject.c`; `scripts/window-text-test.sh`: `resize_on`, `resize_none`, `resize_off`, `resize_stretch`, `resize_smooth`, `resize_stretch_end` and `sdl_resize`; `scripts/conformance.sh` with `BACKEND=sdl2` and `QBOOSTER_INPUT_INJECT`. For the browser page: `scripts/web-test-size-places.mjs`, the rule in many windows and when a size is sent, under node; `scripts/web-test-resize.mjs` with `runtime/tests/browser/resize.bas`, a program that answers with another size each time, follows, or does not, on a page of its own in Chrome and as a program of the IDE in Chrome and Firefox; the check `grid` of `scripts/web-ide-test.mjs` in both, the IDE's columns and rows at many sizes; `scripts/web-ide-own-test.mjs`, how often a size is given again.
