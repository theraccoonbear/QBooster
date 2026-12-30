# ADR-1830: A console program in a page reads the lines that a person types behind its text

- **Status:** Accepted
- **Date:** 2026-12-29
- **Related:** issues #830 and #851 (Shift+Tab); amends ADR-1066; ADR-1223, ADR-1290, ADR-1599, ADR-1731, ADR-1779

## Context

A page had no console input: a read was at the end of input at once (ADR-1066). A `$CONSOLE:ONLY` program ended with status 1 at its first `INPUT`, and END's "Press enter to continue" did not wait. The programs that people type into the browser IDE and the compile-and-run page are often of this kind.

`qbrt_wait_input` already yields until `qbrt_plat_console_line_ready` reports a line, and `INPUT`, `LINE INPUT` and END read it with `qbrt_plat_console_read_line` (ADR-1223, ADR-1290). Only the page's side was missing.

## Decision

1. **The runtime's console reading stays as it is.** The page delivers lines, as a terminal does: the UTF-8 bytes of the text and a newline. What a program makes of them is ADR-1290's editor, checked against qb64pe by the `input_console*` cases.
2. **`Module.qbrtStart` takes `askLine`**, a function that gets the text of the line that the program has begun (its prompt) and returns a promise of the line typed. `qbrt_browser_js_line_ready` calls it once per line, and the host loop waits for that promise and not on a timer. A page without `askLine` is at the end of input, as before; that is also what an older `page.js` from the browser's cache gives.
3. **`page.js` shows a text field behind the program's text** while a line is wanted, and only then. Enter hands the line over, and the text typed joins the text above. Several lines pasted are several lines. The field is a real input element, so selection, the clipboard, composed text and a phone's keyboard are the browser's own. Tab types a tab, as in a terminal. Shift+Tab leaves the field in the browser's own order, in the IDE to Stop and in the compile-and-run page to the editor and then to Stop, and Tab comes back to it with the text unchanged and the cursor at its end. The field's title says so, which is also its description for a screen reader, and once Tab has typed a tab a short line in the corner does, hidden from a screen reader, until the line is done; not on a touch screen, and outside the text, which a person may select. Escape does nothing.
4. **On a computer the field has the focus**, and a key pressed elsewhere in the page goes to it, except that Tab, Enter and Space are those of another control of the page, such as the link to the credits, while it has the focus. On a touch screen a tap on the text or the field brings the keyboard, since a browser opens it only for a tap; the field stays between two questions so that the keyboard does. The visualViewport keeps it in sight above the keyboard, unless a person has scrolled the text up: it then stays where it is until the field gets the focus or text. The bar of keys of ADR-1779 is hidden meanwhile.
5. **What is typed before a program asks is kept**, whole lines, empty ones and the beginning of one, as a terminal keeps it. Until its first question a program without a window also gets these keys as key events, as before; from then on the field takes them all.
6. **END's prompt waits for Enter in a page too**, as in qb64pe. This replaces the last part of item 5 of ADR-1066.
7. **A `$CONSOLE` program with a window** that reads after `_DEST _CONSOLE` gets the text and the field over its screen; only the text and the field have a dark ground, so that the picture a question is about can be seen beside them. While the field is there the keys are its; with the answer it goes, and the keys are the window's again. On a coarse pointer it stays for 100 ms, because the phone's keyboard would go with it and come back only at a tap: what is typed in that time is kept for the next question. A key belongs to the one it was pressed for, the field or the window, until its release, repeats included. What was typed before the first frame is the window's.
8. **`INPUT$` and `INKEY$` are not part of this.** qb64pe gives them nothing from the console's stream (`console_inkey_end`, ADR-1599).
9. In a frame (`tools/web-run/program.js`) a question counts as output, for the page's time to the first output. Stop removes the frame, and with it the promise that the program waits for.

`qbrtPage.output` has the program's output alone, as a pipe would; the page shows what was typed as well. `qbrtPage.asks()` tells whether a line is awaited.

## Consequences

- A person's console program runs in the page and in the IDE as it does in a terminal, but for the terminal's own line editing: the field has the browser's.
- There is no key for the end of input (Ctrl+D).
- Enter held down on the IDE's Stop, or to go back from a program that has ended, closes the program; the repeats and the release of that key do not reach the IDE.
- Shift+Tab is a way out only while the field is there. A running program with a window takes every key (ADR-1066, item 7), and so does a console program until its first question.
- A page's check that plays a console program to its END presses Enter. `runCase` of `scripts/web-test.mjs` types a case's `'< ` lines whenever the page asks; bytes that are no text (`'<x `) cannot be typed there.
- The libretro core still has no console input (ADR-1069).
- Background music plays while a console program waits for a line: the wait hands what `SOUND` and `PLAY` queued to the backend before it begins (#846, ADR-1339).

## Evidence

- Blessed from qb64pe 4.5.0: `input_console`, `input_console_types` and `input_console_targets` (ADR-1290), and new `input_console_text` (a line of 1500 characters, UTF-8, a tab, empty lines), `input_console_end` (END's prompt takes the next line) and `input_dest_console` (a `$CONSOLE` program's questions after `_DEST _CONSOLE`). `scripts/web-test.sh` plays them in the page with both builds.
- `--check line` of `scripts/web-test.mjs` (`scripts/web-test-keyboard.mjs`), on `runtime/tests/browser/ask_line.bas` and `ask_console.bas`, with a computer's keys and by touch with composed text: type-ahead, an empty line, a pasted text of several lines, the field in sight below 200 rows and above a phone's keyboard, END, and a reload while a line is awaited, the picture beside the text, keys held across the beginning and the end of a question, and Shift+Tab out of the field and Tab back. With the backend from before this change they fail at the first question.
- `scripts/web-run-test.mjs` (`input`, `phone`) and `scripts/web-ide-test.mjs` (`asks`, `phoneasks`): the same in the frame; Stop at a question, with the mouse and with Shift+Tab and a held Enter, Tab from Stop and from the editor back into the line, and Stop at END, and a new run after it.
- A program that prints and never asks takes the same time as before (20,000 lines, three runs each: 4.2 to 4.3 s before, 4.0 to 4.2 s after, the start of Chrome included). That this time grows faster than the number of lines is older (#842; ADR-1842 ends it).
