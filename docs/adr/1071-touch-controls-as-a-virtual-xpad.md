# ADR-1071: Touch controls: an on-screen Xbox 360 pad beside the game, and a touch on the canvas as the left mouse button

- **Status:** Proposed (the choices marked "for review" below are open)
- **Date:** 2026-12-16
- **Related:** #71 (this decision), #40 (M5), #72, #73; ADR-1055, ADR-1056, ADR-1066, ADR-1069
- **Amended by:** ADR-1779: the pad is for a page that names it (`"touch": "pad"`, as SSS's does); a page that names no touch controls gets the platform's own keyboard, which option 2 below calls ruled out

## Context

Phones and tablets have no keyboard and rarely a gamepad. #71 asks for an on-screen control layer with which every screen of SSS can be used by touch alone, without a change to SSS. The browser page (ADR-1066) is the first target; the Android and iOS builds (#72, #73) are expected to reuse the page.

The rule every backend follows: a program sees the standard devices (keys, mouse, game controllers) exactly as qb64pe gives them; platform input is translated into those and never into a new program-visible API.

What SSS reads, at `sss.ref`:

- every screen can be driven by a game controller: menus and options by the stick or the d-pad past a dead zone of 0.25 (`E3D_PadApply`), confirm, back, pause and the camera by A, B, Start and Back, the roll and the nova by X and Y, and the callsign through an arcade letter spinner (`src/state/username.bas`, `usernamelogic.bas`: up and down spin, left and right or A move, B deletes, Y colours, Start confirms, Back skips) while the last device used is the pad;
- the pad it picks is the last device whose `_DEVICE$` names a controller; it knows the Xbox 360 pad under Linux's xpad driver by name and counts (`E3D_PadLayoutFor%`: "X-BOX" in the name, 11 buttons, 8 axes) and gives an unknown pad the xpad defaults and the setup wizard;
- a pad found at startup makes the pad the last device, so the prompts name pad buttons from the first screen (`E3D_CtrlInit`); without one it rescans every 60 frames;
- the mouse is not read by the game (only by a developer option, `--backdrop-dev`).

The libretro core already reports its RetroPad as that Xbox 360 pad (ADR-1069), and the headless backend can script one (`QBRT_PADS`, ADR-1056).

Measured in the dev image's headless Chrome (159.0.8154.107) with a scratch page: after `Emulation.setTouchEmulationEnabled`, `matchMedia('(pointer: coarse)')` matches and `navigator.maxTouchPoints` is 5; `Input.dispatchTouchEvent` gives pointer events with `pointerType` "touch", one pointer id per finger, each pointer's events targeted at the element it went down on; a `touchStart` or `touchMove` lists every finger down, a `touchEnd` the fingers that lift (none: all).

## Options

How touches become program input:

1. **A virtual gamepad, reported as the Xbox 360 pad under xpad** (recommended). SSS already has a full pad path, the callsign included, and knows this pad by name, so it needs no change and no setup wizard; the core's RetroPad is the same device, so a program sees one controller layout on every host. A program written for keys only gets nothing from it.
2. **On-screen keys** (arrows, Space, Enter, Escape, letters). Works for a keyboard-only program, but SSS's callsign is free text: an on-screen keyboard (or the platform's, which ADR-1066 rules out: its input methods hide and merge key events, #275) would be needed, and SSS's prompts would keep naming keys a phone does not have.
3. **Touch as the mouse only.** Costs nothing (pointer events are already the mouse), but SSS does not read the mouse.
4. **A change to SSS** (its own touch UI). Not needed while option 1 covers every screen.

Options 1 and 3 do not exclude each other: the controls are a pad, and a touch on the game itself stays the mouse it already was.

## Decision

1. **The controls are a game controller.** `runtime/backends/browser/touch.js` (a pre-js beside `keys.js`) draws them and keeps a virtual pad that reaches the runtime through the browser backend's pad queue, as `navigator.getGamepads` pads do: added as "Microsoft X-Box 360 pad", vendor 045e, product 028e, 11 buttons and 8 axes, numbered as qb64pe numbers that pad under xpad (ADR-1056, ADR-1069): A 1, B 2, X 3, Y 4, Back 7, Start 8; the left stick axes 1 and 2. Buttons 5, 6, 9, 10, 11, the triggers (3, 6), the right stick (4, 5) and the d-pad (7, 8) are not on screen and stay at rest. A stick deflection d (each axis -1 to 1, within the unit circle) is xpad's raw value round(d × 32767), scaled as libstem scales -32768 to 32767, in single precision as `scaled()` in `libretro.c` computes it; at rest that is 1.52587891e-05, not 0. Like libstem, the pad reports nothing until a value changes.
2. **When they appear.** `?touch=1` turns them on, `?touch=0` off. By default (`Module.qbrtStart({ touch: 'auto' })`) they come on when the program starts on a device whose primary pointer is coarse (`matchMedia('(pointer: coarse)')`: phones and tablets), so SSS finds the pad at startup and shows pad prompts; elsewhere at the first touch (a laptop's touch screen), after which SSS finds it at its next rescan. Once on they stay on; the pad is never removed.
3. **On screen** (for review): the left stick, A, B, X, Y in a diamond as on the pad (Y over A, X left of B), Back and Start as small buttons above them. The stick floats: its centre is where the finger lands in the stick's zone, full deflection one radius (0.9 of a face button) away; a finger dragged past it keeps full deflection in its direction. Several fingers work at once: a button is held while any finger that went down on it is down; a finger that went down on a control drives only that control wherever it moves. The controls are drawn half transparent; a held one lights up.
4. **They never cover the game.** The stage is split: in landscape the controls take a column on each side (stick and Back on the left, face buttons and Start on the right), in portrait a band at the bottom (stick and Back left, face buttons and Start right). A face button is 16% of the stage's shorter side, between 44 and 76 CSS pixels; a column is at most 30% of the width, the band at most 45% of the height, and the face buttons shrink to fit. The canvas is placed in the rest of the stage; with the controls on, a window is drawn as large as that part allows with the screen's aspect ratio kept (for review: a phone has no room for ADR-1066's whole-number scaling, which at three device pixels per CSS pixel would leave a 640 by 480 screen 213 CSS pixels wide in portrait), unless `?scale=N` fixes the scale. Full-screen modes apply to that part too; the controls stay on screen in full screen, since they are in the stage.
5. **A touch on the canvas is the left mouse button**, as it already was through pointer events, with two changes to ADR-1066's item 8 that make it what an X server gives for a touch screen: a press where the pointer was not last reported (a finger has no position before it lands) comes after a motion there, and there is one pointer: while a button is held only the pointer that pressed it counts, and a touch counts only while it is down, so a second finger, or one on the controls, never moves the mouse. A pointer the browser takes back (`pointercancel`) releases what it held.
6. **The page** says "Tap to start" on a coarse pointer. The stage takes no touch gestures (`touch-action: none`) once the controls are on.

## Differences and limits

- Only one pad layout is offered, the Xbox 360 pad's; a program that knows only another pad's numbering (or only keys) gets no use of it. A program could pick the controls up by name like any pad, but nothing tells it the pad is on a touch screen.
- No haptics, no remapping of the on-screen layout, no hiding of the controls when a keyboard or gamepad is used on a touch device (for review).
- Safe-area insets (a phone's notch, with `viewport-fit=cover`) are not used: the page does not ask for `viewport-fit=cover`, so the browser keeps the page out of those areas.
- Analog triggers, the right stick and the d-pad are not on screen; SSS needs none of them.

## Tests

- `scripts/pad-test.sh` (`make test`): `runtime/tests/pads/touch.bas`, a probe that prints the first controller's `_DEVICE$` and counts and every change of its buttons and axes (each axis with its SINGLE's bits), run with `runtime/tests/pads/touch.pads` (the controller events the touch sequence below should give, as a `QBRT_PADS` script) must print `runtime/tests/pads/touch.txt`. The file is written for this test, not blessed: no controller can be attached where qb64pe runs (ADR-1056).
- `scripts/web-test.sh` (CI job `web`), for the JSPI and the Asyncify build:
  - `touch`: the probe on an emulated phone screen (844 by 390 CSS pixels, three device pixels to one, a coarse pointer), started with a tap; the controls must come on by themselves; taps on A, B, X, Y and Back, A and B held together, the stick touched, dragged a radius right and two radii up, A tapped while the stick is held, the stick let go, Start tapped, all as `Input.dispatchTouchEvent` fingers at the controls' places, must print `touch.txt` exactly, axis bits included.
  - `win_mouse_touch` with `--touch 1`: a blessed case whose mouse input a finger can give (left-button drags and clicks, the pointer moved only right before a press or while the button is held) played as touches must print its blessed output; the same case also runs with the mouse.
  - SSS with `--touch 1`: on the phone screen in landscape and then in portrait, the controls must be on, inside the viewport, clear of the canvas and of each other, the canvas at least a fifth of the viewport; taps on the stick, A, B and Start must be read by the program (the pad queue drains); then the usual 600 frames with audio and no error. A screenshot of each orientation is in the `web` artifact (`build/web-test/sss-touch-*-landscape.png`, `-portrait.png`).
- A person checks the page on a real phone (#71's acceptance; the steps are on the pull request): every screen of the #61 checklist with touch alone.

## Consequences

- SSS is unchanged and uses its xpad layout, prompts and callsign spinner on a phone.
- On a coarse-pointer device the game is drawn smaller than without the controls, to leave them room.
- Android and iOS (#72, #73) can load the same page in a web view and get the same controls; a native SDL2 build would need the same layer in its own backend (SDL touch events), which #71 first suggested; that is left to those issues.

## Evidence

- `QBOOSTER_DEV_TARGET=emscripten scripts/dev.sh scripts/web-test.sh` (Chrome for Testing 159.0.8154.107, HeadlessChrome): see the pull request for #71.
- `scripts/pad-test.sh` on Linux x86-64: `touch.bas with touch.pads prints touch.txt`.
- The single-precision values: a C program with `scaled()` as in `libretro.c` and `touch.js` under node give the same bits for raw -32767, 0 and 32767 (BF7FFE00, 37800000, 3F800000).
- SSS at `sss.ref`: `src/3d/input.bas` (`E3D_CtrlInit`, `E3D_PadLayoutFor%`, `E3D_PadMap`, `E3D_PadApply`), `src/state/username.bas`, `src/state/usernamelogic.bas`, `src/state/title.bas`.
