# ADR-1056: Game controllers go through libqb's device table; backends report them as numbered events

- **Status:** Accepted
- **Date:** 2026-12-15
- **Related:** issues #56, #39, #55, #10; ADR-0004, ADR-0016, ADR-1054

## Context

SSS reads a game controller through `_DEVICES`, `_DEVICE$`, `_DEVICEINPUT`, `_LASTBUTTON`, `_LASTAXIS`, `_AXIS` and `_BUTTON` (`src/3d/input.bas`: `E3D_CtrlInit`, `E3D_CtrlScan`, `E3D_CtrlPick%`, `E3D_PadRead`; `tools/padrecord.bas`), at pinned commit `f360ad901d9e48bf7ce9fff970c8e4d804f63f9a`. It picks the last device whose `_DEVICE$` contains `[CONTROLLER]`, `[GAMEPAD]` or `[JOYSTICK]` and not `[DISCONNECTED]`, takes the pad's name from the `[NAME][...]` part, drains `_DEVICEINPUT` every frame and copies every axis and button of its pad when an event is the pad's, and rescans `_DEVICES` every 60 frames while it has none. Its mapping assumes qb64pe's Linux numbering: on the xpad driver the left stick is axes 1 and 2, the d-pad axes 7 and 8, A, B, X, Y buttons 1 to 4, Back 7, Start 8 (`tests/input/pads/xbox360_xpad.txt`, recorded from a qb64pe build). SSS uses neither `STICK` nor `STRIG`.

What qb64pe 4.5.0 does, from its source:

- `libqb.cpp` `main()` creates device 1, `[KEYBOARD][BUTTON]` with 512 buttons, and device 2, `[MOUSE][BUTTON][AXIS][WHEEL]` with 3 buttons, 2 axes and 3 wheels (blessed with no window: `conformance/input_devices.bas`).
- Each device holds an array of events: index 0 the previous event, 1 the current one, 2 and up the queue. `createDeviceEvent` appends a copy of the newest event stamped with a program-wide sequence number (`device_event_index`); the input handler changes one value in it. Past 1024 slots the oldest slot is dropped. `func__deviceinput` with no argument picks the device whose first queued event has the lowest sequence number, shifts its array by one and returns its number; with nothing queued it returns 0 and deselects. With a device number it selects that device, shifts it if it had an event and returns -1, else 0. `func__button`, `func__buttonchange`, `func__axis` and `func__wheel` read the selected device's event 1 (`_BUTTONCHANGE` against event 0); every device function's argument is optional (`subs_functions.bas` format `[?]`).
- Controllers come from `parts/input/game_controller/game_controller.cpp` over libstem_gamepad. `onDeviceAttached` re-acquires a disconnected controller with the same vendor, product, axis and button counts, removing the 14 characters of `[DISCONNECTED]`, and otherwise adds a device named `[CONTROLLER][[NAME][<description>]]` followed by `[BUTTON]` and `[AXIS]` when it has any. `onDeviceRemoved` appends `[DISCONNECTED]` and keeps the slot. `onButtonDown`, `onButtonUp` and `onAxisMoved` add one event each, axis values clamped to -1..1.
- On Linux, libstem (`Gamepad_linux.c`, `Gamepad_detectDevices`) takes every `/dev/input/event*` node with `EV_KEY`, `EV_ABS`, `ABS_X`, `ABS_Y` and one of `BTN_TRIGGER`, `BTN_A`, `BTN_1`. Its description is the evdev name (`EVIOCGNAME`). Axes are the `ABS_*` codes it has, in code order, skipping those whose minimum equals the maximum, so the hat's `ABS_HAT0X`/`ABS_HAT0Y` are ordinary axes after the sticks and triggers. Buttons are the key codes from `BTN_MISC` up, in code order. An axis value is `(value - min) / (max - min) * 2 - 1`. No initial state is read: axes and buttons are 0 until their first event.

With `$CONSOLE:ONLY` and no window these rules are observable only for devices 1 and 2, and blessed for them (`input_devices`, `input_range`, `input_select`). The dev image has no `/dev/uinput` or `/dev/input` (checked with `scripts/dev.sh ls -l /dev/uinput /dev/input`), so qb64pe cannot be run there with a controller, real or virtual.

## Decision

- `runtime/core/qbrt_input.c` implements the device table and event arrays as libqb lays them out (same event size, sequence numbers, 1024-slot limit, selection and error 5 rules), with every device function's argument optional and `_BUTTONCHANGE` added.
- Controllers reach the runtime only through `platform.h`'s `qbrt_plat_pad_poll`: added (backend id, name, button and axis counts, vendor, product), removed, button (index from 0, down or up) and axis (index from 0, -1 to 1) events, numbered as libstem numbers them on Linux. The runtime drains them whenever the program calls a device function, then applies the `game_controller.cpp` rules above. `qbrt_plat_joystick_count` is removed, and controllers no longer fail fast (ADR-0016 addendum).
- `qbrt_device_event_button`, `_axis` and `_wheel` are the entry points through which keyboard and mouse input reaches devices 1 and 2 (#55); `qbrt_device_button_state` gives the newest value, which libqb's `reportKeyState` compares before adding a key event.
- The headless backend has no controllers unless `QBRT_PADS` names an event script (`add`, `remove`, `button`, `axis`, `wait N` polls; button and axis numbers from 1), read at startup.
- The controller rules are not oracle-checked. `runtime/tests/pads/pad_events.c` is a self-checking driver whose every expectation names the libqb function it comes from, run by `scripts/pad-test.sh` in `make test` with `pad_events.pads`. It is not an ADR-0004 driver: there is no qb64pe output to diff against.

## Consequences

- A person with a controller still has to compare a qbooster build of SSS's `tools/padrecord.bas` with the qb64pe build's fixture for the same pad (#56's acceptance criterion); until then numbering, names and axis scaling rest on the source reading above.
- The runtime sees controller input only when the program calls a device function, where qb64pe's main loop thread adds events continuously. A program that reads the queue (as SSS does every frame) sees the same events in the same order.
- `STICK` and `STRIG` are not implemented: SSS does not use them.

## Evidence

`conformance/input_devices.bas`, `input_range.bas`, `input_select.bas`; `runtime/tests/pads/pad_events.c`, `pad_events.pads`, `scripts/pad-test.sh`; qb64pe 4.5.0 sources: `internal/c/libqb.cpp` (`main`, `reportKeyState`), `internal/c/qbx.cpp` (`setupDevice`, `createDeviceEvent`, `func__deviceinput`, `func__button`, `func__buttonchange`, `func__axis`, `func__wheel`, `func__lastbutton`), `internal/c/parts/input/game_controller/game_controller.cpp`, `libstem_gamepad/Gamepad_linux.c`; SSS `src/3d/input.bas`, `tools/padrecord.bas`, `tests/input/pads/`.
