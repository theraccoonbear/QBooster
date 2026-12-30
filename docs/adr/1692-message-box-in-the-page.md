# ADR-1692: In the browser _MESSAGEBOX is a box of the page's own, for every set of buttons

- **Status:** Accepted
- **Date:** 2026-12-30
- **Related:** issues #692, #366; amends ADR-1343; ADR-1710, ADR-1066, ADR-1731, ADR-1779, ADR-1830; ADR-1904 (the same box with a field)

## Context

In a page `_MESSAGEBOX` was answered as cancelled, with nothing shown. ADR-1343 planned the browser's `alert` and `confirm`, with `yesnocancel` always cancelled; issue #692 a dialog of the page; ADR-1710 left the choice open.

- The page that compiles and runs programs, and the browser IDE, run a program in a frame with `sandbox="allow-scripts"` (ADR-1731). There `alert`, `confirm` and `prompt` show nothing and return at once, `confirm` with false. A `dialog` element works.
- `confirm` has two buttons, with the browser's labels, no icon and no default button.
- `alert` and `confirm` stop the page's script, and with it the sound that the runtime has still to hand over, and Asyncify's and JSPI's host loop.

## Decision

1. **`_MESSAGEBOX` in a page is a modal `dialog` element** with the title, the text, one of four icons and the buttons, for all of `ok`, `okcancel`, `yesno` and `yesnocancel`. This replaces the `alert` and `confirm` of ADR-1343's table and is not in conflict with ADR-1710: the system's dialogs are not available to a page. In a browser without `dialog` the answer is the cancelled one.
2. **The answers are qb64pe's**, as on a desktop: 1 for OK and Yes, 2 for the No of three buttons, 0 for Cancel, the other No, and a box closed without a button (a phone's Back). Enter and Space choose the button with the focus, which is the default button at first; Escape is the last button, so OK where that is the only one, as with SDL's message box (`scripts/dialog-test.sh`).
3. **Title and text are only ever set as text**, so nothing in them is HTML. The bytes are read as UTF-8, as for `_TITLE`, and carriage returns are line ends too. A long text scrolls between the icon and the buttons, which stay in sight; the arrows, Page Up, Page Down, Home and End scroll it.
4. **The program waits as for the other dialogs**, in `qbrt_wait_ns` between two looks at the answer (ADR-1710), so its window is still drawn, `SOUND` and `PLAY` go on, and the page is free. It is not a wait for a promise, as the line of console input is (ADR-1830), because the wait is also what hands on sound and frames.
5. **While a box is open the program gets no input.**
   - What the program holds as the box comes is let go: keys, the buttons of a mouse or a pen, the touch controls and controllers. It does not come back by itself: a key or button that stays down is the program's again after a new press. The sticks and triggers of a controller are positions and are the program's again at once.
   - Every key is the box's. A key that was down before the box came does not answer it, and what is left of a press that the box had, its repeats and its release, reaches neither the program nor the line of console input.
   - A click or a tap answers only when its press began in this box, and not in the first 300 ms after the first frame that shows the box, which a long text delays. A finger that is on the canvas as the box comes would otherwise press the button that has appeared under it when it is lifted, since a browser looks for the button only then; and the second tap of two would answer the next box at the same place. A click without a pointer, which is a key's or a screen reader's, counts at once.
   - The touch controls, the key bar and the canvas are out of reach under a modal element, and a phone's keyboard goes with the focus.
   - A controller with the standard mapping answers: the d-pad or the left stick moves between the buttons and scrolls the text, A is Enter and B is Escape. Only a press made while the box is open counts, and every button that is down when the box closes, the d-pad included, is up for the program until it is released. qb64pe's boxes know no controller; without this a program played with one alone would wait for ever where it was answered as cancelled before. Pads without the standard mapping cannot answer, as nothing says which button is which.
6. **The focus goes back to where it was**, the line of console input and the phone's keyboard included. The browser does this for a modal element, but after a click on one of its buttons a text field has the focus and no text cursor, and typing gives nothing; the box sets the cursor again.
   When the page around a program's frame has the focus as a box comes, it keeps it, and the first focus that comes into the box is the default button's. Shift+Tab on the first button leaves the box, so that a person with a keyboard alone gets to Stop also from a program that shows boxes without an end. The browser's own order, which takes the focus out of a line of input (ADR-1830), does not do it everywhere: Firefox keeps the focus in a modal element. So the run page and the browser IDE do it themselves (#898): at a real press of the key the program's frame sends a message, and the page gives the focus to Stop, but only while the frame has it. A program that sent the message by itself could give its own focus away and take nobody else's. The first button's title says so there. In a frame of any other page it is still the browser's order, without that title, and in Firefox there is then no way out by the keyboard. In a page of its own there is nothing to leave for, and Shift+Tab goes round to the last button.
7. **Full screen.** The box is over a stage that fills the screen, also when that begins while it is open. A request of the program's that still waits for a click or a key is not made under a box but after it.
8. **Stop and leaving the page** end the program with the box; nothing is asked.

The other dialogs of #692 (`_INPUTBOX$`, the file dialogs, dropped files) are not part of this and stay answered as cancelled; `_INPUTBOX$` and `_COLORCHOOSERDIALOG` are ADR-1904's since.

## Consequences

- A program's question can be answered in every page: the gallery's apps, the compile-and-run page, and programs run from the browser IDE. The IDE's own few boxes appear too.
- A program that never calls `_MESSAGEBOX` does not link the box.
- On a stage below 260 pixels in height or 330 in width the box has less space around its parts and, in a low one, smaller letters. Where even that is too large the whole box scrolls.
- The box looks the same in every browser and is not the system's.

## Evidence

- `scripts/web-test.sh`, with both builds (`scripts/web-test-box.mjs`):
  - `conformance/dialog-tools/box.bas`, the program that `scripts/dialog-test.sh` answers on a desktop, gets the same answers here for every type, default button, Escape and a closed box;
  - `runtime/tests/browser/box.bas`: texts with HTML, quotes and each kind of line end; every button, icon and default button; keys, mouse buttons and a controller held before, during and after a box; several boxes in a row; long texts; full screen; the time that the page is busy and a tone that plays under a box; a reload; stages down to 160 by 90; and on a phone's screen in three sizes, by touch, with a finger that was down before the box and a double tap;
  - `runtime/tests/browser/box_console.bas`: a box between two lines of console input.
- `scripts/web-run-test.mjs` and `scripts/web-ide-test.mjs` (`box`): the same in the sandboxed frame, Stop with a box open, and Stop by the keyboard alone from boxes without an end.
- The first point of the context was checked in headless Chrome 159 before anything was built: in a frame with `sandbox="allow-scripts"`, `alert`, `confirm` and `prompt` returned at once with undefined, false and null, and `showModal` opened a `dialog` with its button focused.
- While a box is open and nothing else happens, the page was idle for 0.95 s of 1 s (headless Chrome, the dev machine).
