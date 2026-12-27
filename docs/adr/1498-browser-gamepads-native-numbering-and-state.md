# ADR-1498: Browser gamepads: the native numbering for standard pads, the pad's state always held, releases on every loss

- **Status:** Accepted
- **Date:** 2026-12-22
- **Related:** issue #498; ADR-1056 (amended), ADR-1066 (item 9), ADR-1071, ADR-1511 (the page's hidden state), ADR-1668 (on-screen keys)

## Context

ADR-1066 passed the Gamepad API's order straight through and noted it as a known difference from ADR-1056, which has backends number buttons and axes as libstem numbers them on Linux. A press on a real pad in Chrome was seen by SSS as a held direction. Three causes in `runtime/backends/browser/browser.js`:

1. With `mapping === "standard"` the d-pad arrived as buttons 12 to 15 (SSS reads the hat axes 7 and 8), Back and Start (SSS: buttons 7 and 8) landed on the triggers, and the on-screen pad (`touch.js`, xpad numbering) disagreed with a real pad in the same browser.
2. A pad's current values were recorded when it first appeared but no events were emitted, while the runtime's device starts at zero (`setup_device` in `runtime/core/qbrt_input.c`): a button held at connection (a browser reveals a pad only after a press) left the runtime out of step, so a later release was not an event for a button the runtime never saw pressed, and a value that never changed back stayed.
3. A pad removed, replaced by another `id` at its index, or removed and re-added (the runtime gives a disconnected controller with the same vendor, product and counts its slot back, `pad_attached`) kept the values the runtime held. Nothing was released when the page lost focus or was hidden.

## Reference numbering

The reference is what the native build reports for the same physical pad, an Xbox 360 pad under the Linux xpad driver (ADR-1056; `runtime/backends/sdl2/pads.c`, `evdev_layout`; SSS `tests/input/pads/xbox360_xpad.txt`), which `touch.js` already reports (ADR-1071), 0-based here, 1-based in QB64:

| native | meaning | evdev code |
| --- | --- | --- |
| button 0 to 3 | A, B, X, Y | BTN_A, BTN_B, BTN_X, BTN_Y |
| button 4, 5 | LB, RB | BTN_TL, BTN_TR |
| button 6, 7 | Back, Start | BTN_SELECT, BTN_START |
| button 8 | Guide | BTN_MODE |
| button 9, 10 | left, right stick pressed | BTN_THUMBL, BTN_THUMBR |
| axis 0, 1 | left stick x, y | ABS_X, ABS_Y |
| axis 2 | left trigger, raw 0 to 255 | ABS_Z |
| axis 3, 4 | right stick x, y | ABS_RX, ABS_RY |
| axis 5 | right trigger, raw 0 to 255 | ABS_RZ |
| axis 6, 7 | d-pad, the hat: x (left -1, right 1), y (up -1, down 1) | ABS_HAT0X, ABS_HAT0Y |

Buttons count in key-code order from `BTN_MISC` and axes in ABS-code order, hats included (`evdev_layout`, libstem `Gamepad_linux.c`), which gives the order above. An axis value is `(raw - min) / (max - min) * 2 - 1` in single precision (`scaled()` in `pads.c` and `touch.js`): a stick's raw range is -32768 to 32767, so it rests at about 1.5e-5, a trigger's 0 to 255, so it rests at -1, a hat's -1 to 1.

## Standard mapping

The W3C Gamepad specification's "Standard Gamepad" layout (https://www.w3.org/TR/gamepad/, section Remapping, "Standard Gamepad button/axis"; MDN, `Gamepad.mapping`) numbers buttons 0 to 3 the bottom, right, left and top buttons of the right cluster, 4 and 5 the top front buttons, 6 and 7 the bottom front buttons (the triggers, analog in `value`), 8 and 9 the left and right buttons of the centre cluster, 10 and 11 the pressed sticks, 12 to 15 the d-pad up, down, left and right, 16 the centre button; axes 0 and 1 the left stick (negative left, negative up), 2 and 3 the right stick. SDL's Emscripten joystick driver (`src/joystick/emscripten/SDL_sysjoystick.c`, SDL 2.30) takes the browser's buttons and axes as they are and does no such translation, so it is no reference for the native numbering.

For `mapping === "standard"` the page reports 11 buttons and 8 axes (the pad of ADR-1071) from `qbrtTouch.fromStandard` (`touch.js`):

| standard | native |
| --- | --- |
| buttons 0, 1, 2, 3 | buttons 0, 1, 2, 3 |
| buttons 4, 5 | buttons 4, 5 |
| button 8 (Back) | button 6 |
| button 9 (Start) | button 7 |
| button 16 (Guide) | button 8 |
| buttons 10, 11 | buttons 9, 10 |
| axes 0, 1 (left stick) | axes 0, 1 |
| axes 2, 3 (right stick) | axes 3, 4 |
| button 6, 7 value (triggers) | axes 2, 5: `round(value * 255)` scaled from 0..255 |
| buttons 14, 15 (left, right) | axis 6: right minus left |
| buttons 12, 13 (up, down) | axis 7: down minus up |

A stick deflection d is the raw value `round(d * 32767)` scaled from -32768..32767 (as `touch.js` does for the on-screen stick). Buttons beyond 16 are dropped; a standard pad with fewer buttons has the missing ones released.

## Decision

- **Standard pads** are translated as above, so a real pad, the on-screen pad and the native build give a program the same numbers. The name is the browser's `id`; vendor and product are parsed from it as before.
- **Other mappings** are passed through unchanged: the browser's own counts, order and axis values, a button 0 or 1 by `pressed`. Nothing is guessed about layouts the browser does not describe.
- **State.** The page keeps, per pad, what it has told the runtime, which starts at zero as the runtime's device does. On first sight the pad is added and then every value that differs from zero is reported as an event (buttons first, then axes in index order): held buttons are presses, every axis not at 0 is an axis event, so a standard pad's resting triggers come as -1 and its resting sticks as about 1.5e-5. libstem reports nothing until a value changes, so the native build reads 0 for an axis until its first move; the browser build gives the real value from the start, and a later release or return to rest is always a change from what the runtime holds.
- **Releases.** When a pad disappears, or its `id` or mapping changes at its index, the values the runtime holds are set back to zero (button releases and axis events) before the pad is removed, so a slot reused by the runtime for a pad with the same vendor, product and counts starts clean and the new pad's held input is reported afresh. On `blur` and when the page is hidden (`visibilitychange` or `pagehide`, the hidden state of ADR-1511) every pad is released the same way, and so are the on-screen pad's held controls (`Controls.release`) or, in a program with a touch layout, its held on-screen keys (`KeyControls.release`, ADR-1668). The pads are not read until the window is focused and visible again, when what is held is reported afresh.
- **Tests.** `scripts/web-test.mjs --check pads` runs `runtime/tests/browser/pads.bas`, which prints what it sees through `_DEVICES`, `_DEVICE$`, `_LASTBUTTON`, `_LASTAXIS`, `_BUTTON` and `_AXIS`, against synthetic `navigator.getGamepads()` results: every control of a standard pad, a pad held at first sight, disconnect, reconnect and a new pad at the same index with input held, blur, hiding and leaving the page, a pad with no mapping, a standard pad with fewer or more controls than the layout; with `--touch 1`, the on-screen pad beside a standard pad, equal numbers for each control, both released on blur and hiding. `scripts/web-test-touch-keys.mjs` (Deepcable) checks that a held on-screen key is released on blur and hiding. The expected lines are written in the test from the table above: there is no qb64pe output to diff against (ADR-1056: qb64pe cannot be run with a controller in the dev image).

## Consequences

- The reference numbering is that of an xpad-driven Xbox 360 pad. Another physical pad whose Linux evdev layout differs (a DualShock's trigger codes, for instance) is reported by the native build in its own order and by the browser build, when its mapping is standard, in this one. A person with a pad confirms this build against `tools/padrecord.bas` (see the pull request for #498).
- A trigger's value is quantised to 255 steps, as the native 0 to 255 range gives.
- The first events of a pad on connection are more than the native build's none; a program that drains `_DEVICEINPUT` sees them as ordinary input.
- Pads with another mapping are unchanged in numbering, with the same state and release rules.
