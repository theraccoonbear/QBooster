# ADR-1055: Keyboard and mouse state in the runtime, fed by platform input events; input cases typed into qb64pe's window

- **Status:** Accepted
- **Date:** 2026-12-15 (keyboard for SSS); 2026-12-16 (`INKEY$`, `_KEYCLEAR`, Insert, the keypad, the mouse, `_DEVICEINPUT`)
- **Related:** #55, #39, #188, #192, #195, #196, ADR-0016, ADR-1041, ADR-1054, ADR-1056

## Context

SSS reads the keyboard with `_KEYDOWN` and `_KEYHIT` only (game sources at the pinned SSS commit; `tools/` also uses `INKEY$`, `_KEYCLEAR` and the mouse). The codes it reads: letters in both cases, digits, space, Return, Escape, BackSpace, Tab, `` ` ``, `, - . / = + [ \ ]`, the arrows, Home, End, Delete, PgUp, PgDn, F1 to F12, the shift, control and alt keys, and in text entry any printable character.

qb64pe 4.5.0 on Linux gets keys from freeglut. freeglut's `fgPlatformProcessSingleEvent` calls `XLookupString`: a key that yields characters goes to libqb's `GLUT_key_ascii`, any other key to `GLUT_key_special`. Both call `keydown`/`keyup` in libqb.cpp, which append the code to the `_KEYHIT` buffer and keep the held list `_KEYDOWN` reads. So a code depends on the X keymap's character for the key and its modifiers: Caps Lock changes letters only, Caps Lock with shift gives lower case, shift with Tab (ISO_Left_Tab), control and alt with an F key, and alt with shift (Meta) give nothing; control maps characters as Xlib does. `qb64_os_event_linux` releases the shift, control and alt keys on FocusOut. freeglut leaves X key repeat on and does not ask for detectable auto-repeat, so a repeat is a release and a press.

`keydown` also feeds `INKEY$`: libqb's BIOS keyboard buffer (15 characters; later keys are dropped), filled from its `scancode_lookup` table by the modifiers held (alt over control over shift), so a key with no character gives `CHR$(0)` and a scan code. Insert toggles insert mode (`_KEYDOWN(200012)`) unless a modifier is held. Alt+Enter goes to neither buffer: it steps full screen through off, `_STRETCH`, `_STRETCH _SMOOTH`, `_SQUAREPIXELS` and `_SQUAREPIXELS _SMOOTH`. The keypad gives its digits and `.` when Num Lock and shift differ, else the navigation keys; its operators and Enter always give characters.

The mouse goes through freeglut's motion and button callbacks to libqb's message queue (65536 messages; a motion adds one message with the movement and one without, a button change one message) and to the mouse device's events for `_DEVICEINPUT` (`GLUT_MOTION_FUNC`, `GLUT_MouseButton_Down`, `GLUT_MouseButton_Up`). X11's wheel arrives as buttons 4 to 7. `func__mousex`/`func__mousey` map the window pixel to the screen by where the window draws it, clamp to the size of the last frame shown (none before the first, or under `$SCREENHIDE`: then -1) and to the display page, and give the character cell on a text page. On Linux libqb reports key states to the keyboard device (device 1) only under Windows (`reportKeyState`), so the keyboard adds no `_DEVICEINPUT` events.

These rules come from the blessed cases below, not from reading: each was found by a case and the case's expected file is qb64pe's output.

## Decision

1. **The keyboard state machine is in the runtime**, `runtime/core/qbrt_keys.c`: the `_KEYHIT` ring (8192 entries, the oldest dropped when full), the held list, the `INKEY$` buffer with the rows of `scancode_lookup` it uses (checked against libqb.cpp's table row by row), insert mode, Alt+Enter, and ports of `GLUT_key_ascii`, `GLUT_key_special` and the X11 lookup for a US keymap. `_KEYDOWN`, `_KEYHIT`, `INKEY$` and `_KEYCLEAR` read it. **The mouse is in `runtime/core/qbrt_mouse.c`**: the message queue, `_MOUSEINPUT`, `_MOUSEBUTTON` and `_MOUSEWHEEL`, and the mouse device's events, which go into the device table of ADR-1056 (`qbrt_device_event_*`). `_MOUSEX` and `_MOUSEY` are in `runtime/gfx/qbrt_window.c`, which knows the display page.
2. **Backends report input events, not codes.** `runtime/platform.h` has `qbrt_plat_poll_input`, which returns `qbrt_input_event`s: `QBRT_EV_KEY` with the key's USB HID usage ID (equal to `SDL_Scancode`), pressed or released, and the modifier state (shift, control, alt, Caps Lock, Num Lock) before the event; `QBRT_EV_FOCUS` for a focus change; `QBRT_EV_MOUSE_MOVE` and `QBRT_EV_MOUSE_BUTTON` (X11's button numbers, the wheel as 4 to 7) with the pointer's window pixel. `qbrt_plat_screen_place` says where the window draws the screen, and whether it has shown a frame yet. The runtime turns events into qb64pe codes and messages, so every backend gives the same ones.
3. **The headless backend plays a script.** With `QBRT_INPUT=FILE` it reads the case's `'> ` lines (`wait FILE`, `down KEYSYM`, `up KEYSYM`, `tap KEYSYM`, `focus out|in`, `move X Y`, `press N`, `release N`, `click N`) and returns them as events, at most one every 10 ms as xinject spaces them; `wait` blocks until the file exists. Keysyms are X keysym names. An unknown name or a malformed line ends the program with exit status 1. It draws the screen 1:1 at the window's corner and counts it shown at once.
4. **Input cases** are window cases with `'> ` lines. `scripts/bless.sh` runs qb64pe's build under `xvfb-run` and `scripts/xinject.c`, which types the script into the window as real server events with XTest (`XTestFakeKeyEvent`, `XTestFakeButtonEvent`, `XTestFakeMotionEvent` at the window's pixel), with server auto-repeat off and 20 ms after each event. The dev image has libXtst but not its headers, so xinject declares the XTest calls it uses and links `-l:libXtst.so.6`. The program writes a file at each point where it is ready for more input (`OPEN ... FOR OUTPUT: CLOSE`), and the script's `wait` lines wait for it, so the run does not depend on timing. `scripts/conformance.sh` runs the same script through the headless backend, with no X server.
5. **SDL2** (`runtime/backends/sdl2/sdl2.c`) passes each SDL key event's scancode on. A repeat becomes a release and a press, as under freeglut; a repeat of a modifier key is dropped (X does not repeat them: xkb/compat/basic, `interpret.repeat = False`). Caps Lock and Num Lock are tracked by the backend (read when the window opens, toggled by each press), since `KMOD_CAPS` did not follow Caps Lock under Xvfb. Mouse motion and buttons pass on with X11's numbering (left, middle, right 1 to 3, the side buttons 8 and 9), each wheel step as a press and release of 4 to 7. SDL reports a motion when the pointer crosses into the window; freeglut reports only X11's own motion, which X11 does not send when the window opens under a still pointer, so a crossing's motion to where the pointer already was is dropped. The screen's place is where `render()` last drew it; a page the window shows counts as not shown until then, so `_MOUSEX` reads -1 until the first frame, as in qb64pe. With `QBOOSTER_INPUT_INJECT=PATH_TO_XINJECT`, conformance.sh runs an input case under its own `xvfb-run` and xinject, so the SDL2 build is typed into like qb64pe's. The sdl2 CI job does this for `win_keys_hit`, `win_keys_shift`, `win_keys_ctrl_alt`, `win_inkey`, `win_keyclear`, `win_keypad`, `win_mouse`, `win_mouse_device` and `win_alt_enter`.

## Consequences

- A backend for another platform maps its key events to HID usage IDs; the codes come out the same.
- The X11 lookup assumes a US layout, which is what the cases were blessed with. Other layouts give other characters in qb64pe; they are not handled.
- **Known SDL2 differences** (follow-up issues):
  - On a focus loss SDL2 releases every held key, and on a focus gain it presses the modifiers that are down; qb64pe releases only the modifiers and reports nothing on a gain. Filters for SDL's focus-time events were tried and made the injected runs worse, so none is used. `win_keydown` does not pass on the SDL2 build (#195).
  - Under Xvfb and XTest the SDL2 build sometimes reports a left-shift press with Caps Lock, about 2 runs in 6 of `win_keys_caps` (#196).
  - These two cases are left out of the sdl2 CI job's injected step until the issues are resolved.
  - The SDL2 window does not show text pages, so `win_mouse_text` runs on the headless backend only.
  - A window that opens away from the pointer drops the motion that first brings the pointer to the place it was at when the window opened; it is the next motion that counts.
- The keypad's keys and Num Lock are known by their X keysyms. The keypad's period key is `KP_Delete` in the scripts: under Xvfb's keymap the `KP_Decimal` keysym belongs to a different key, which always gives `.`.
- The mouse's relative mode (`device_mouse_relative`, wheels 1 and 2 as movement) is never on in qb64pe 4.5.0 and is not ported.

## Evidence

- `conformance/win_keys_hit.bas`: the press and release codes of every key SSS reads, with no modifier held.
- `conformance/win_keys_shift.bas`: the same keys with shift; alt under shift; a letter released after shift is pressed.
- `conformance/win_keys_ctrl_alt.bas`: control and alt with letters, digits, punctuation, space, Return, the arrows and F keys.
- `conformance/win_keys_caps.bas`: Caps Lock with and without shift.
- `conformance/win_keydown.bas`: `_KEYDOWN` of 31 codes in six held states, including a focus loss and return.
- `conformance/win_inkey.bas`: `INKEY$` for every key above with no modifier, shift, control, control with shift, alt, and control with alt, and for Caps Lock.
- `conformance/win_keyclear.bas`, `conformance/keyclear_range.bas`: `_KEYCLEAR` 1, 2, 3 and with no argument, held keys across it, the 15-character `INKEY$` buffer, error 5 outside 1 to 3.
- `conformance/win_keypad.bas`: the keypad with Num Lock off and on, with shift and control; Insert and insert mode with and without modifiers.
- `conformance/win_alt_enter.bas`: four Alt+Enter steps through the full-screen modes.
- `conformance/win_mouse.bas`, `conformance/mouse_range.bas`: messages for motion, buttons 1 to 3 (and `_MOUSEBUTTON`'s swap), the wheel and buttons 6 and 7, clamping to the screen while a button is held; `_MOUSEBUTTON` out of range.
- `conformance/win_mouse_text.bas`: `_MOUSEX`/`_MOUSEY` on a text page around cell borders.
- `conformance/win_mouse_device.bas`: the mouse device's events for motion, buttons and the wheel; no keyboard device events.
- A one-off C program that includes `qbrt_keys.c` and parses `scancode_lookup` out of the image's libqb.cpp compared the two tables: 204 rows, none different.
- `scripts/dev.sh scripts/bless.sh --check` of every case above reports them the same on repeated runs.
- The SDL2 build with XTest input: `scripts/dev.sh env BACKEND=sdl2 SDL_VIDEODRIVER=x11 SDL_AUDIODRIVER=dummy QBRT_WINDOW_REQUIRED=1 QBOOSTER_INPUT_INJECT=$PWD/build/xinject scripts/conformance.sh win_keys_hit win_keys_shift win_keys_ctrl_alt`; passed 8 runs in 8. With the cases added on 2026-12-16 (the list in decision 5), 3 runs in 3.
