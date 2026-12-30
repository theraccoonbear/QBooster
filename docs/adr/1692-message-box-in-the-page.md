# ADR-1692: In the browser _MESSAGEBOX is a box of the page's own, for every set of buttons

- **Status:** Accepted
- **Date:** 2026-12-30
- **Related:** issues #692, #366; amends ADR-1343; ADR-1710, ADR-1066, ADR-1731, ADR-1779, ADR-1830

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
   - What the program holds as the box comes is let go: keys, mouse buttons, the touch controls and controllers. It does not come back by itself: a key or mouse button that stays down is the program's again after a new press.
   - Every key is the box's. A key that was down before the box came does not answer it, and what is left of a press that the box had, its repeats and its release, reaches neither the program nor the line of console input.
   - The touch controls, the key bar and the canvas are out of reach under a modal element, and a phone's keyboard goes with the focus.
6. **The focus goes back to where it was**, the line of console input and the phone's keyboard included. The browser does this for a modal element, but after a click on one of its buttons a text field has the focus and no text cursor, and typing gives nothing; the box sets the cursor again.
7. **Full screen.** The box is over a stage that fills the screen, also when that begins while it is open. A request of the program's that still waits for a click or a key is not made under a box but after it.
8. **Stop and leaving the page** end the program with the box; nothing is asked.

The other dialogs of #692 (`_INPUTBOX$`, the file dialogs, dropped files) are not part of this and stay answered as cancelled.

## Consequences

- A program's question can be answered in every page: the gallery's apps, the compile-and-run page, and programs run from the browser IDE. The IDE's own few boxes appear too.
- A program that never calls `_MESSAGEBOX` does not link the box.
- A controller cannot answer a box, as it cannot on a desktop.
- The box looks the same in every browser and is not the system's.

## Evidence

- `scripts/web-test.sh`, with both builds (`scripts/web-test-box.mjs`):
  - `conformance/dialog-tools/box.bas`, the program that `scripts/dialog-test.sh` answers on a desktop, gets the same answers here for every type, default button, Escape and a closed box;
  - `runtime/tests/browser/box.bas`: texts with HTML, quotes and each kind of line end; every button, icon and default button; keys, mouse buttons and a controller held before, during and after a box; several boxes in a row; long texts; full screen; the time that the page is busy and a tone that plays under a box; a reload; and on a phone's screen in three sizes, by touch;
  - `runtime/tests/browser/box_console.bas`: a box between two lines of console input.
- `scripts/web-run-test.mjs` and `scripts/web-ide-test.mjs` (`box`): the same in the sandboxed frame, and Stop with a box open.
- The first point of the context was checked in headless Chrome 159 before anything was built: in a frame with `sandbox="allow-scripts"`, `alert`, `confirm` and `prompt` returned at once with undefined, false and null, and `showModal` opened a `dialog` with its button focused.
- While a box is open and nothing else happens, the page was idle for 0.95 s of 1 s (headless Chrome, the dev machine).
