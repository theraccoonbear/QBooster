# ADR-1055: Keyboard state in the runtime, fed by platform key events; input cases typed into qb64pe's window

- **Status:** Accepted
- **Date:** 2026-12-15
- **Related:** #55, #39, #188, #195, #196, ADR-0016, ADR-1041, ADR-1054

## Context

SSS reads the keyboard with `_KEYDOWN` and `_KEYHIT` only (game sources at the pinned SSS commit; `tools/` also uses `INKEY$`, `_KEYCLEAR` and the mouse). The codes it reads: letters in both cases, digits, space, Return, Escape, BackSpace, Tab, `` ` ``, `, - . / = + [ \ ]`, the arrows, Home, End, Delete, PgUp, PgDn, F1 to F12, the shift, control and alt keys, and in text entry any printable character.

qb64pe 4.5.0 on Linux gets keys from freeglut. freeglut's `fgPlatformProcessSingleEvent` calls `XLookupString`: a key that yields characters goes to libqb's `GLUT_key_ascii`, any other key to `GLUT_key_special`. Both call `keydown`/`keyup` in libqb.cpp, which append the code to the `_KEYHIT` buffer and keep the held list `_KEYDOWN` reads. So a code depends on the X keymap's character for the key and its modifiers: Caps Lock changes letters only, Caps Lock with shift gives lower case, shift with Tab (ISO_Left_Tab), control and alt with an F key, and alt with shift (Meta) give nothing; control maps characters as Xlib does. `qb64_os_event_linux` releases the shift, control and alt keys on FocusOut. freeglut leaves X key repeat on and does not ask for detectable auto-repeat, so a repeat is a release and a press.

These rules come from the blessed cases below, not from reading: each was found by a case and the case's expected file is qb64pe's output.

`INKEY$` is not implemented yet (ADR-1062 lists it as implemented; it is not in the compiler).

## Decision

1. **The keyboard state machine is in the runtime**, `runtime/core/qbrt_keys.c`: the `_KEYHIT` ring (8192 entries, the oldest dropped when full), the held list, and ports of `GLUT_key_ascii`, `GLUT_key_special` and the X11 lookup for a US keymap. `_KEYDOWN` and `_KEYHIT` read it.
2. **Backends report key events, not codes.** `runtime/platform.h` has `qbrt_plat_poll_input`, which returns `qbrt_input_event`s: `QBRT_EV_KEY` with the key's USB HID usage ID (equal to `SDL_Scancode`), pressed or released, and the modifier state (shift, control, alt, Caps Lock) before the event; `QBRT_EV_FOCUS` for a focus change. The runtime turns them into qb64pe codes, so every backend gives the same codes.
3. **The headless backend plays a script.** With `QBRT_INPUT=FILE` it reads the case's `'> ` lines (`wait FILE`, `down KEYSYM`, `up KEYSYM`, `tap KEYSYM`, `focus out|in`) and returns them as events; `wait` blocks until the file exists. Keysyms are X keysym names. An unknown name or a malformed line ends the program with exit status 1.
4. **Input cases** are window cases with `'> ` lines. `scripts/bless.sh` runs qb64pe's build under `xvfb-run` and `scripts/xinject.c`, which types the script into the window as real server events with XTest (`XTestFakeKeyEvent`), with server auto-repeat off and 20 ms after each key event. The dev image has libXtst but not its headers, so xinject declares the two XTest calls it uses and links `-l:libXtst.so.6`. The program writes a file at each point where it is ready for more input (`OPEN ... FOR OUTPUT: CLOSE`), and the script's `wait` lines wait for it, so the run does not depend on timing. `scripts/conformance.sh` runs the same script through the headless backend, with no X server.
5. **SDL2** (`runtime/backends/sdl2/sdl2.c`) passes each SDL key event's scancode on. A repeat becomes a release and a press, as under freeglut; a repeat of a modifier key is dropped (X does not repeat them: xkb/compat/basic, `interpret.repeat = False`). Caps Lock is tracked by the backend (read when the window opens, toggled by each press), since `KMOD_CAPS` did not follow it under Xvfb. With `QBOOSTER_INPUT_INJECT=PATH_TO_XINJECT`, conformance.sh runs an input case under its own `xvfb-run` and xinject, so the SDL2 build is typed into like qb64pe's. The sdl2 CI job does this for `win_keys_hit`, `win_keys_shift` and `win_keys_ctrl_alt`.

## Consequences

- A backend for another platform maps its key events to HID usage IDs; the codes come out the same.
- The X11 lookup assumes a US layout, which is what the cases were blessed with. Other layouts give other characters in qb64pe; they are not handled.
- **Known SDL2 differences** (follow-up issues):
  - On a focus loss SDL2 releases every held key, and on a focus gain it presses the modifiers that are down; qb64pe releases only the modifiers and reports nothing on a gain. Filters for SDL's focus-time events were tried and made the injected runs worse, so none is used. `win_keydown` does not pass on the SDL2 build (#195).
  - Under Xvfb and XTest the SDL2 build sometimes reports a left-shift press with Caps Lock, about 2 runs in 6 of `win_keys_caps` (#196).
  - These two cases are left out of the sdl2 CI job's injected step until the issues are resolved.
- Insert, the keypad and Num Lock, `INKEY$`, `_KEYCLEAR`, the mouse and keyboard and mouse events through `_DEVICEINPUT` are not part of this change (#55).

## Evidence

- `conformance/win_keys_hit.bas`: the press and release codes of every key SSS reads, with no modifier held.
- `conformance/win_keys_shift.bas`: the same keys with shift; alt under shift; a letter released after shift is pressed.
- `conformance/win_keys_ctrl_alt.bas`: control and alt with letters, digits, punctuation, space, Return, the arrows and F keys.
- `conformance/win_keys_caps.bas`: Caps Lock with and without shift.
- `conformance/win_keydown.bas`: `_KEYDOWN` of 31 codes in six held states, including a focus loss and return.
- `scripts/dev.sh scripts/bless.sh --check win_keys_hit win_keys_shift win_keys_ctrl_alt win_keys_caps win_keydown` reports every case the same on repeated runs.
- The SDL2 build with XTest input: `scripts/dev.sh env BACKEND=sdl2 SDL_VIDEODRIVER=x11 SDL_AUDIODRIVER=dummy QBRT_WINDOW_REQUIRED=1 QBOOSTER_INPUT_INJECT=$PWD/build/xinject scripts/conformance.sh win_keys_hit win_keys_shift win_keys_ctrl_alt`; passed 8 runs in 8.
