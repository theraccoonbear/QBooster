# ADR-1599: INPUT, LINE INPUT and INPUT$ read INKEY$'s keys; INPUT on a page or an image draws as libqb's qbs_input does

- **Status:** Accepted
- **Date:** 2026-12-29
- **Related:** issue #599; ADR-1290, ADR-1055, ADR-1580, ADR-1628, ADR-1655, ADR-1779

## Context

`INPUT` and `LINE INPUT` worked in a `$CONSOLE:ONLY` program (ADR-1290) and stopped every other program with `not implemented: INPUT on a text page` or `on a graphics image`, on every backend. In the browser a `$CONSOLE:ONLY` program has no input either, so no program could ask for a line there. `INPUT$(n)` without a file number, which waits for n keys, was refused by the compiler.

qb64pe runs all forms through `qbs_input` (libqb.cpp). On a page or an image it differs from the console in the source of its keys and in what it draws. Observed in qb64pe 4.5.0, in the container, with keys typed into the program's window (the cases are under Evidence):

1. **There is no "Redo from start".** Each key is printed first and then checked. A key that does not fit the variable's type, a comma past the last variable and a character after a closing quote are taken off the page again at once. So `32768` typed for an INTEGER stores 3276, and Enter ends the statement whatever has been typed; a variable not reached is 0 or "".
2. **Only the end of the text can be edited, with Backspace.** The cursor keys, Home, End, Delete, Insert, Page Up, Page Down and the F keys do nothing. Tab types spaces up to a length that is a multiple of 8.
3. **Escape and most control characters are typed as characters**; 10 to 12 and 28 to 31 are not.
4. **Backspace draws the page again as it was before the statement** and prints the rest of the text on it. Rows that a long text had scrolled away come back. The one trace: after a Backspace with the cursor held at the last column, the next key goes to the next row, because libqb copies the cursor's place and not its held state (`win_input_wrap`).
5. **Automatic display is on while INPUT waits.** A program that has used `_DISPLAY` shows its page during INPUT, with what was drawn before it, and shows no more after it until the next `_DISPLAY`.
6. **A graphics image has a cursor only during INPUT**, drawn by inverting pixels with the text colour: the whole cell and steady in the palette modes of `SCREEN`, a line one pixel wide that blinks (512 ms on, 512 ms off) in 256 and 32-bit colours. A text page shows its own cursor, also when `LOCATE` has hidden it.
7. **Keys typed before the statement are taken by it**, as many as `INKEY$` keeps (15); what is typed after its Enter is left to `INKEY$`.
8. **Closing the window ends the program**; in a program that has used `_EXIT`, INPUT goes on and `_EXIT` tells of the request after it.
9. `ON TIMER` events do not run while INPUT waits (observed with a program of its own: 3 events in the 2.2 seconds of an INPUT with a timer of 0.05 seconds, all at its ends). qbooster has no events yet (#333).
10. The text `.` or `-.` typed for a `_FLOAT` stores the value of the last `_FLOAT` that INPUT read, of another variable too (a static that libqb does not reset); `.` for a SINGLE or DOUBLE is 0. qbooster stores 0 in every case.

`INPUT$(n)` from the keyboard is `func_input` (libqb.cpp), observed in the same way:

1. **It returns n of `INKEY$`'s keys**, those typed before it first; what is typed beyond n is left to `INKEY$`. Enter, Backspace, Tab, Escape and the control characters are one character each. **Of a cursor key, an F key or a letter with Alt only the first character, CHR$(0), is taken**, and it counts as one: `INPUT$(3)` for q, Left and r is `q`, CHR$(0), `r`, and which key it was is lost.
2. **Nothing is drawn**: no echo, no cursor of its own, and automatic display stays as it was, so what a program that uses `_DISPLAY` has drawn since its last one stays hidden while `INPUT$` waits.
3. n is rounded to a LONG; 0 returns "" at once, a negative n is error 52, and after an error in the same statement no key is taken.
4. `_DEST` does not matter: with `_DEST _CONSOLE` the keys are still the window's. **In a `$CONSOLE:ONLY` program it never returns**, whether stdin is a pipe or a terminal.
5. Closing the window is as for INPUT.
6. `ON TIMER` events do run while `INPUT$` waits (45 events in 2.2 seconds with a timer of 0.05 seconds).

## Decision

- **One line editor.** `qbrt_console_input` (`runtime/core/qbrt_cinput.c`) serves the console and every page and image. The split into fields and the check of each type are shared; the source of the keys, the echo and what a removed key leaves differ.
- **The keys are `INKEY$`'s** (`qbrt_inkey`), polled every 9 ms through `qbrt_wait_ns`, as END's wait does. So they come through `runtime/platform.h` alone, a host-driven program yields at each poll, and automatic frames go on. No backend has code for INPUT: a phone's keyboard (ADR-1779) works because its text arrives as keys.
- **`runtime/gfx/qbrt_lineedit.c` draws**: the two copies of the image that libqb makes (two, since `_NEWIMAGE` after INPUT reuses their numbers), the page drawn again after a key is removed, the cursor of a graphics image, and automatic display, switched on for the statement and off again after one more frame.
- **`qbrt_gfx_window_cursor` also gives the cursor of an image while INPUT waits on it**, so that the browser's page keeps it in view above a phone's keyboard and opens the keyboard at a tap on its line, as on a text page.
- **Where no key can ever arrive** (`qbrt_plat_key_can_arrive`, ADR-1628: the headless backend with no input script, or one whose steps are used up) the program stops with `qbrt: INPUT on the screen: no key can arrive` and status 1, where qb64pe waits forever. A window, a page and a core can always receive a key. The sdl2 backend now answers so from the start of a program whose page will be shown; before, it did only once the window was open, and an INPUT as the first statement would have ended the program.
- **`INPUT$` is a function of its own**, `qbrt_input_keys` (`runtime/core/qbrt_keys.c`), with the same poll and yield as INPUT's; the compiler picks it or `qbrt_input_file` by the number of arguments, so only a program that reads keys has a yielding call. Its message where no key can arrive is `qbrt: INPUT$ from the keyboard: no key can arrive`, also in a `$CONSOLE:ONLY` program outside a page. In a page such a program gets the keys of a computer until its first question for a line, where qb64pe's would wait forever; from then on the keys are the line's (ADR-1830).

## Consequences

- An ordinary program with INPUT runs on every backend, the browser with a phone's keyboard included.
- A `$CONSOLE:ONLY` program in a page still ended at its first INPUT; ADR-1830 gives it a line to type in.
- INPUT copies its image twice, as in libqb: 16 MB for the time of the statement on a 1920 by 1080 screen in 32-bit colours.
- Ctrl+G is not a key of the cases: qb64pe's beep runs a shell command there, and `BEEP` is silent in the runtime.

## Evidence

- `conformance/win_input_forms`, `win_input_values`, `win_input_types`, `win_input_keys`, `win_input_line`, `win_input_wrap`, `win_input_scroll` (with `VIEW PRINT` and `COLOR`), `win_input_image` (SCREEN 12, 13 and 7, 256 and 32-bit colours, a sum over all pixels), `win_input_state`, `win_input_fonts` (WIDTH, the fonts of 8, 14 and 16 rows), `win_input_pages` (pages and an image that are not shown, each `_PRINTMODE`); with keys in real time `win_input_early`, `win_input_close` and `win_input_exit`, which run where `QBOOSTER_INPUT_INJECT` types into the sdl2 window.
- `conformance/win_input_dollar_keys`, `win_input_dollar_forms`, `win_input_dollar_state`; with keys in real time `win_input_dollar_early`, `win_input_dollar_close` and `win_input_dollar_exit`; `conformance/errors/input_dollar_string`.
- `conformance/window-text/input.bas` (`scripts/window-text-test.sh`): what the window shows while INPUT waits, pixel for pixel as qb64pe's, in 12 situations: text page, hidden and shaped cursor, each kind of image, the last column, and programs that use `_DISPLAY`. `conformance/window-text/input_after.bas`: what it shows after INPUT, with the cursor hidden again and the last picture in a program that uses `_DISPLAY`. `conformance/window-text/input_dollar.bas`: the wait of `INPUT$`, in 7 situations.
- `runtime/tests/host/input_digits.bas` (`scripts/host-test.sh`, also under the sanitizers): a `_FLOAT` typed with more digits than libqb's array of 1,024 holds; `input_waits` and `input_dollar_waits`: every step of the wait hands the host 9 ms, so waiting does not keep the processor busy.
- `scripts/end-wait-test.sh`: INPUT and `INPUT$` wait, take keys, and end with their message where none can arrive.
- `scripts/asyncify-check.sh`: the runtime's list with the functions of INPUT and `INPUT$`.
- `runtime/tests/browser/ask.bas` (`scripts/web-test.mjs --check ask`), with the keys of a computer and by the phone's keyboard; the checks `asks` and `phoneasks` of `scripts/web-ide-test.mjs`: a program with INPUT and `INPUT$` typed into the IDE, started and answered.
