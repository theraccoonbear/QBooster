# ADR-1904: In the browser _INPUTBOX$ and _COLORCHOOSERDIALOG are the message box with a field

- **Status:** Accepted
- **Date:** 2026-12-30
- **Related:** issues #904, #692, #366; amends ADR-1343, ADR-1692 and ADR-1710; ADR-1779, ADR-1709

## Context

In a page both were answered as cancelled, with nothing shown. ADR-1343 planned the browser's `prompt` for `_INPUTBOX$` and 0 for `_COLORCHOOSERDIALOG`. A program runs in a sandboxed frame, where `prompt` shows nothing (ADR-1692), and `prompt` has no hidden text. The box of ADR-1692 has what is needed around a field: buttons, keys, controllers, full screen, and that the program gets no input meanwhile.

## Decision

1. **The box is that of ADR-1692**, with a field between the text and the buttons OK and Cancel. All of ADR-1692's points hold for it. The field has the focus first, and its text is selected at the first focus, so typing replaces it. When the page around has the focus as the box comes, it keeps it, as with a message box (ADR-1692, point 6): what a person types into the editor goes on into the editor.
2. **The answers are qb64pe's.** OK, and Enter in the field, give the text or the colour. Cancel, Escape and a box closed without a button give "" or 0. An empty text at OK is "" too, as in qb64pe, so a program cannot tell the two apart. A colour has alpha 255; the default colour is black, and the alpha of one that is given does not count.
3. **The text is hidden only for a password**, where the initial text is given and is "" (qb64pe's `func__guiInputBox`; the second exception of ADR-1710, point 4, for an initial text that is left out).
4. **The text reaches the program as it was typed**, in UTF-8, as from the desktop's tools (ADR-1710, point 4), of any length and with characters outside code page 437. The field has one line: a line break in a pasted text becomes a space, as in qb64pe's answer, and those at its end are dropped. An initial text that nobody has changed comes back as the program's own bytes, also those that are no UTF-8 and cannot be shown.

   This differs from qb64pe 4.5.0 on Linux and macOS in two ways, both read in its source (`tinyfd_inputBox`) and not blessed. It reads the tool's answer in pieces through a buffer of 1,024 bytes and keeps the last piece alone, so an answer of more than about 1,000 bytes loses its beginning, and counts as cancelled unless the last piece happens to begin with a `1`. And its shell `echo` makes a space of a line break, also of one in an initial text that nobody has changed, which comes back here as it was. Both are accidents of how qb64pe reads the answer, and a program has no use for them.
5. **Keys that edit are the field's:** characters, a text that is being composed, Backspace, Delete, Left, Right, Home, End, and undo, copy, cut, paste and select all. Up, Down, Page Up and Page Down scroll the question. The browser's other keys do nothing, as in a message box: F5 would end the program. A key that was down before the box came types nothing.
6. **What is pasted into the field is not the program's clipboard** (ADR-1709), and the page keeps nothing of what is typed once the program has it. The runtime and the page write it to no log. A browser may still offer to keep a password, which a page cannot forbid; the field asks for that not to happen as far as a page can (`autocomplete="new-password"`, and `off` for a text).
7. **On a phone the field is typed to with the browser's own keyboard.** A browser may open it only at a tap on the field. The box stands in the part of the page that can be seen above it (`visualViewport`), a part that is too low for the box scrolls to the field, and the hidden field and the bar of keys of ADR-1779 are out of the way until the box has gone. If they had the keyboard before, they have it again.
8. **A colour is chosen in the browser's own window of colours** (`input type="color"`), which a click, a tap or Space on the field opens, or typed as `#rrggbb` into a text field beside it, for a browser that does not open that window. Each of the two shows what the other has. OK waits while the text is no colour, and marks it. A controller can answer with the default colour and cannot open that window, because a browser wants a key, a click or a tap for it.

The file dialogs and `_NOTIFYPOPUP` stay as ADR-1343 has them. The other targets are not changed.

## Consequences

- A program that never calls one of the dialogs does not link the box.
- With a controller alone a text cannot be typed; the initial text can be taken or the box cancelled.
- The window of colours looks different in each browser.

## Evidence

- qb64pe 4.5.0, `internal/c/parts/gui/gui.cpp`. Answers that a person gives cannot be blessed; `conformance/dialog-tools/answers.bas` gets them from a stand-in for the desktop's tool under qb64pe (`scripts/dialog-test.sh`), with the results in `runtime/tests/dialogs/result.txt`. `scripts/web-test.sh` answers the same program in the page with the same texts and colours, and its results must be those.
- `scripts/web-test-field.mjs`, with both builds, on `runtime/tests/browser/box_field.bas`: texts typed, composed, pasted and very long, bytes that are no UTF-8, passwords, colours chosen and typed, keys and a controller, small stages and full screen; and by touch on a phone's screen in three sizes with a part covered by its keyboard.
- `scripts/web-run-test.mjs` (`boxfield`), in Chrome and in Firefox (ADR-1811): the same boxes in the sandboxed frame, one that comes while the editor has the focus, out of the field to Stop and back, and Stop with a box open.
- What a real phone's keyboard and window of colours do is for a person to check.
