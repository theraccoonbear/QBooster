# ADR-1709: The clipboard is the program's own store, joined to the system's where there is one

- **Status:** Accepted
- **Date:** 2026-12-28
- **Related:** issues #709, #337, #366, #708, #365, #751; ADR-1343, ADR-1054, ADR-1066, ADR-1041

## Context

ADR-1343 decides what `_CLIPBOARD$` and `_CLIPBOARDIMAGE` do per target. This ADR records how, and what qb64pe 4.5.0 on Linux was found to do.

- Forms: `_CLIPBOARD$ = text$`, `_CLIPBOARD$`, `_CLIPBOARDIMAGE = handle&`, `_CLIPBOARDIMAGE`. Anything else is an error when translating (`errors/clipboard_*`, `errors/clipboardimage_*`).
- The clipboard holds a text or an image; setting one replaces the other. After an image `_CLIPBOARD$` still gives the last text (`clipboard_window`).
- With a display a text read back ends at its first NUL byte (`clipboard_window`); in a console program with no display every byte comes back (`clipboard_text`). Bytes are passed on as they are, UTF-8 or not.
- An error raised by the argument does not stop `_CLIPBOARD$ =`: the clipboard gets the value the expression had, and the error follows. It does stop `_CLIPBOARDIMAGE =`, whose handle is checked as every image handle is, error 258 (`clipboard_errors`).
- An image is copied when it is set, and each `_CLIPBOARDIMAGE` is a new 32-bit image. A palette image goes through its palette, alpha included; a text image is drawn 8 pixels a column with the font 8, 14 or 16 (`clipboard_image`). With no display qb64pe keeps no image: `_CLIPBOARDIMAGE` is always -1.

What browsers allow (W3C Clipboard API and events; MDN, read 2026-12-28): `navigator.clipboard` exists only on a page served securely; `writeText` needs a recent key or click, or a permission; `readText` asks the user, by a permission prompt or a paste button. A `paste` event needs neither: it comes when the user pastes, also where nothing can be edited, and carries the text.

## Decision

1. `runtime/gfx/qbrt_clipboard.c` keeps the last text and the last image. An image never leaves it (SDL 2 carries text only). It gives this image back on every target, also where qb64pe, for lack of a display, gives -1 (ADR-1343).
2. Two calls in `runtime/platform.h`: `qbrt_plat_clipboard_set_text` offers a text to the system, `qbrt_plat_clipboard_text` asks for the system's; NULL means there is no clipboard to reach, and the store alone answers. Nothing is reported to the program.
3. **sdl2**: SDL's text clipboard. A program that has no window yet, or never has one, starts SDL's video for it without a window and without a message; where that fails, or there is no display server, the store answers. SDL's dummy driver counts as no display. On X11 and Wayland the bytes go as they are; elsewhere, where the system takes Unicode only, a text that is not UTF-8 leaves the system clipboard empty and stays in the store.
4. **headless and libretro**: the store alone.
5. **browser**: a text the program sets is offered with `writeText`; a refusal changes nothing for the program. The system clipboard is read only by the user's paste: Ctrl+V, Command+V and Shift+Insert are left to the browser, the `paste` event gives the text to the store, and the key waits in the page's queue for that event (at most 100 ms), so a program that pastes on the key finds the text. `readText` is never called, so no page asks for a permission. A paste from the browser's menu works the same, for the next `_CLIPBOARD$`.
6. After a refused `writeText`, a paste would bring back an older text of the system's in place of the one just copied in the program. The program's own text therefore stays until the page loses the focus, which it does before another program can copy.
7. **Tests never touch the caller's clipboard.** A case with the line `' clipboard` runs with no display, or in an X server of its own (`scripts/conformance.sh`, `scripts/bless.sh`), and is left out of `scripts/cocoa-window-test.sh`.

## Consequences

- `scripts/clipboard-test.sh` runs the same programs built by qb64pe and by the sdl2 backend against another X11 program (`scripts/xclip.c`), both directions, and compares the bytes; CI job `sdl2`. `scripts/web-test.mjs --check clipboard` does it in headless Chrome with both builds; other browsers are not tested.
- Known differences from qb64pe on X11 (#751): a long text that another program hands over in pieces is not read, and another program gets a text only up to its first NUL byte.
- SDL answers other programs' requests while the program handles its events: at `_DISPLAY`, `_LIMIT`, `_DELAY`, input and the clock. qb64pe has a thread for it. A program that computes for long without any of these makes a paste elsewhere wait.
- The text is gone from the X11 clipboard when the program ends, unless the desktop's clipboard manager has taken it. qb64pe asks a manager to take it at the end.
- A program that sets an image and then sees another program copy a text finds the text: the image is dropped when the system's text is no longer the one it held when the image was set. A copy of the same text is not noticed.

## Evidence

`conformance/clipboard_text`, `clipboard_errors`, `clipboard_image`, `clipboard_window`; `conformance/errors/clipboard_*`, `clipboardimage_*`; `conformance/clipboard-x11/`; `runtime/tests/browser/clipboard.bas`.
