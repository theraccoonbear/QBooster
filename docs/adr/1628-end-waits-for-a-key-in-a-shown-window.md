# ADR-1628: END waits for a key in a shown window; with no key able to arrive it stops with status 1

- **Status:** Accepted
- **Date:** 2026-12-26
- **Related:** issue #628; ADR-1169, ADR-1055, ADR-1557, ADR-1290, ADR-1223

## Context

ADR-1169 left END of a program without `$CONSOLE` as a fail-fast, since the headless backend had no keyboard. Keyboard input exists since ADR-1055, so the wait can be done. The oracle program Mars-Rescue ends through `END` in SCREEN 0 and could not be compared with qb64pe's build.

libqb's `sub_end` (internal/c/libqb.cpp, qb64pe 4.5.0), read in the dev image:

1. `sub_close(NULL, 0)` closes every file, and the close box may end the program again (`exit_blocked = 0`).
2. `DEPENDENCY_CONSOLE_ONLY` (`$CONSOLE:ONLY`) forces `screen_hide = 1`.
3. With `screen_hide` clear (a shown window, `$CONSOLE` or not): the display page becomes the destination (`sub__dest(func__display())`), `VIEW PRINT y, y` on its last row (`y` is the height of a text page, or the pixel height divided by the font's height), `PRINT` of the empty string (which clears that row by scrolling the one-row view), `PRINT "Press any key to continue";` with no newline, the keys buffered in `INKEY$` are dropped, automatic display is turned on, and the program polls `INKEY$` every 100 ms until it returns a key. The window's close button ends it (`stop_program`).
4. With `screen_hide` set and a console: `"\nPress enter to continue"` and one `fgetc(stdin)` on Linux.
5. With `screen_hide` set and no console (`$SCREENHIDE` in a program without `$CONSOLE`): nothing; the program ends at once.

`SYSTEM` sets `close_program` and calls `end()` without any of this: it never prompts.

The exit status is the code of `END n` after the key (ADR-1557).

Measured in qb64pe (cases below, blessed under Xvfb with xinject typing the keys): END in a shown window ends only on a typed key, and the status is the code; with `$SCREENHIDE` and no console it ends with no key; in a `$CONSOLE` program with a shown window the console receives nothing from END.

## Decision

- `qbrt_end` follows `sub_end`: it closes every file, then, in a shown window (`qbrt_gfx_end_prompt`, `runtime/gfx/qbrt_text.c`: libqb's steps 1 to 3 through the runtime's own `_DEST`, `VIEW PRINT` and raw PRINT), waits for a key (`runtime/core/qbrt_main.c`): `INKEY$` is read until it is empty, then polled every 9 ms (the poll of the other waits; a host-driven program yields at each) until it gives a key or a close request arrives (`qbrt_plat_exit_requests`). Otherwise a program with a console writes the console prompt and reads a line as before, and one without a console ends. This changes a `$CONSOLE` program with a shown window: its END no longer writes `Press enter to continue` (as in qb64pe).
- `platform.h` gains `qbrt_plat_key_can_arrive`: 1 when a key press can still come through `qbrt_plat_poll_input`. A window or frontend always can (the sdl2 backend with a window, or with a page that will open one, the browser, a libretro core); the headless backend can while its input script (`QBRT_INPUT`) has steps left. INPUT on the screen and `INPUT$` ask the same (ADR-1599).
- Where no key can arrive, qb64pe waits forever. The program stops instead, as console `INPUT` at the end of input does (ADR-1290): `qbrt: END in a program without $CONSOLE: no key can arrive to end its wait` on the error channel and status 1 (`failfast/end_no_console`). A script whose steps never come (a `wait` for a file nobody writes) keeps END waiting, as it keeps any other wait.
- The keys dropped are those the headless script delivers before the wait begins: a script that taps a key as END starts loses that key, so scripts tap twice (the first may be dropped) or hand the key over after a handshake file the program writes just before END, as every input case does.

## Consequences

- Programs without `$CONSOLE` that end with END or fall off their end now wait in a window under the sdl2 backend, in the browser and in a core, as qb64pe does. SSS ends with SYSTEM and is unaffected.
- The text of the prompt cannot be compared with qb64pe's window after END: the program is gone and the case's output is only what it wrote before. The prompt is checked in two parts: `win_end_prompt_text` and `win_end_prompt_gfx` carry out libqb's steps by hand in qb64pe (rows of characters and attributes on SCREEN 0, the CRC-32 of each row of pixels on a 32-bit screen of 640x400), and `scripts/end-wait-test.sh` runs the same program with END in their place and reads the display page at exit (`runtime/tests/end_wait/dump.c`). Whether libqb's own END draws the same pixels is read from its code (steps above), not measured.
- The sdl2 backend does not show a text page (ADR-1054), so on SCREEN 0 the prompt is in the page's cells only, and a program that has never opened a window there has no window to take a key from: END stops as the headless backend does when its script has no steps left (`qbrt_plat_key_can_arrive` is 1 only once the window is up).
- A close request during the wait ends the program with END's status on every backend that reports one; qb64pe's `stop_program` path is read, not exercised.

## Evidence

- `conformance/win_end_key`, `win_end_key_gfx`, `win_end_key_sub`, `win_end_key_fall`, `win_end_code` (status 7), `win_end_screenshow`, `win_end_console_shown`, `win_end_hidden` and `win_end_key_drop`, `win_end_prompt_text`, `win_end_prompt_gfx`, blessed with `scripts/dev.sh scripts/bless.sh`.
- `scripts/end-wait-test.sh`: the prompt cells and pixels against the hand-made cases; a step that never comes holds END until the run limit; a script with no key, or only other steps, gives the message and status 1; a key that arrives as END begins is dropped; a key after it ends END; `END 7` gives 7; `$SCREENHIDE` ends at once.
- `internal/c/libqb.cpp` `sub_end`; `source/qb64pe.bas` (`SYSTEM` writes `close_program=1; end();`).
