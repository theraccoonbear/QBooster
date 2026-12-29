# ADR-1668: Touch controls as keyboard keys, per app, for the gallery's keyboard-only games

- **Status:** Accepted
- **Date:** 2026-12-27
- **Related:** #668, #641, #654, #662; ADR-1066, ADR-1071, ADR-1550, ADR-1639, ADR-1654

## Context

ADR-1071's touch controls are an Xbox 360 pad: a program sees game controller events and nothing else. SSS reads a pad; the gallery's other games read only the keyboard (`INKEY$`): Deepcable (ADR-1639), qTrek and Mars-Rescue (ADR-1654), and Hoverlob (ADR-1638). On a phone or tablet they cannot be played. qTrek and Mars-Rescue are pinned third-party sources that stay unmodified, and the rule of ADR-1071 holds: a program sees the standard devices exactly as qb64pe gives them, and a platform's input is translated into those.

What each game reads, from its source at the pinned commit (`INKEY$`; arrows arrive as `CHR$(0)` plus the scan code):

- Deepcable: arrows or WASD steer (one key read per tick, 9 ticks a second in chamber 1), P pause, M sound, Enter or Space to confirm, Esc leaves.
- qTrek: arrows move the ship 8 pixels per key read, H phaser, G plasma, N torpedo, S sound, P pause (any key resumes), Space or Enter starts, Esc.
- Mars-Rescue: arrows or WASD thrust (one key read per frame, each thrust spends a unit of fuel), 1 to 4 the difficulty, any key on the intro and score screens, Esc.
- Hoverlob: Left and Right the barrel, Up and Down the power, PgUp and PgDn the power by 5, Space or Enter fires, Esc.

## Decision

1. **A touch layout per app.** An entry of `apps/apps.json` may have `touch`: `{ "dpad": true | { "up": CODE, "down": CODE, "left": CODE, "right": CODE }, "buttons": [ { "label": TEXT, "code": CODE }, ... ] }`, at most 8 buttons; `CODE` is a `KeyboardEvent.code` of `keys.js`'s table (`true` is the arrow keys), `label` the game's own word for the key. `scripts/web-app.sh` passes it to `scripts/web-build.sh --touch JSON`, which writes it to `config.js` as `touch`; `page.js` gives it to `Module.qbrtStart` as `touchKeys`. `scripts/apps-check.sh` checks its shape, `scripts/browser-touch-keys-test.sh` that every code is a key `keys.js` knows. An app with `"touch": "pad"` (SSS) gets ADR-1071's pad, one with no `touch` the device's own keyboard (ADR-1779, before which it got the pad).
2. **A touch is a key event.** `touch.js`'s `KeyControls` (the same `start`, `enable`, `layout` and `rects` interface as the pad's `Controls`, so `?touch=1|0` and the automatic start on a coarse pointer work unchanged) holds keys through a `KeyPad`. The `KeyPad` emits `{ type, code, repeat }` to the page's own `qbrtKeys.State.event`, the function the real `keydown` and `keyup` listeners call, and queues what it returns as `QBRT_EV_KEY` with the HID usage and the modifier state: the same events as a keyboard, so `INKEY$`, `_KEYHIT` and `_KEYDOWN` see them. A key is down while any finger holds it (a set of codes per finger); a key held 500 ms repeats every 33 ms as a release and a press, as a browser repeats a held key (`State.event` with `repeat`). No pad is attached for such an app.
3. **The controls.** The d-pad is one round zone: a finger's place gives up to two arrow keys, eight directions with a dead zone of 0.2 of the radius, and sliding the finger changes the keys (`dpadDirs`). Each button is a key held while a finger that went down on it is down. Fingers are independent: thrust with one thumb and fire with the other. A mouse click on a button gives the same events (pointer events), which helps on a desktop with `?touch=1`.
4. **The layout** keeps ADR-1071's bands: in landscape a column on each side (the d-pad left, the buttons right), in portrait a band at the bottom (d-pad left, buttons right). The face-button size rule (16% of the shorter side, 44 to 76 CSS pixels) sets the unit; buttons are one column up to four, then two, at most 2.6 units wide, centred in the band. At 844 by 390 the canvas takes 30% of the stage and at 390 by 844 29%; every control is at least 44 CSS pixels high and wide (the d-pad 88), inside the stage and clear of the canvas.
5. **Per-game layouts** (`apps/apps.json`):

| app | d-pad | buttons (label: key) |
|---|---|---|
| Deepcable | arrows | Pause: P, Sound: M, Enter: Enter, Esc: Escape |
| qTrek | arrows | Phaser: H, Plasma: G, Torpedo: N, Space: Space, Pause: P, Sound: S, Esc: Escape |
| Mars Rescue | arrows | 1, 2, 3, 4: Digit1 to Digit4, Any key: Space, Esc: Escape |
| Hoverlob | arrows | PgUp: PageUp, PgDn: PageDown, Fire: Space, Esc: Escape |

6. **Hoverlob** (`artillery`, #641) has the same d-pad and the buttons PgUp: PageUp, PgDn: PageDown, Fire: Space, Esc: Escape (its Left and Right set the barrel, Up and Down the power).

## Tests

- `scripts/browser-touch-keys-test.sh` (`make TARGET=wasm test`, node only): the manifest's layouts against a table of each game's key list (HID usages) written in the test, so that a wrong mapping fails; `checkSpec`'s refusals; the d-pad's directions; the key events of presses, releases, two fingers, a key held by two fingers and a finger sliding on the d-pad, through `keys.js`'s `State`; repeats on a fake clock; and `keyLayout` for ten phone and tablet sizes in both orientations (controls inside the stage, clear of the game box and of each other, at least 44 pixels, the game box at least 35% of the stage).
- `scripts/web-site-test.sh` (CI job `site`, each build): `scripts/web-test.mjs --check APP --touch 1` for each app with a layout (`scripts/web-test-touch-keys.mjs`), in headless Chrome on a phone's screen (coarse pointer, `Input.dispatchTouchEvent` fingers), in landscape, portrait and landscape again: the controls are inside the viewport, clear of the canvas and of each other, big enough, say what the manifest says, and a touch at the centre of each lands on it. The game is then played by touch only. Every tap must give exactly the key events of the game's key (down, up; a repeat is tolerated), and the program must react, read from the canvas by waiting for its state (a tap is repeated while the screen has not changed; no wait is a time):
  - Deepcable (`?args=--seed 7`): Sound changes the title line and back, by touch and by a mouse click; Enter to the splash and to the dive; Pause shows its footer and the second tap takes it away; a bot reads the cave from the canvas and steers to the nearest ore core with the d-pad alone until the score and the ore bar change; Esc to the title and out (status 0).
  - qTrek: Space starts level 1; Up, Up, Down, Left, Right and Up with Right together (one finger, two keys) move the ship by exactly the expected pixels; each weapon changes the score; Pause then a second tap resumes (the ship still answers); Esc to the title and out.
  - Hoverlob (`?args=--seed 5`): Space on the title to the first aim; left, right, up, down, PgUp and PgDn each change the ANGLE and POWER line; Fire shoots and the turn passes; Esc quits.
  - Mars-Rescue: Any key to the difficulty choice, 2 to wave 1; thrust up, right and left each spend fuel; a held up-and-right keeps spending fuel (repeat); a second finger's Esc leaves the wave while the d-pad is held; Esc and a key leave through END.
- The same play with `--mutate 1 --expect-fail 1` (the page's config gets the buttons' codes rotated and the d-pad's directions swapped before it loads) must fail, for each game (one build).
- `touchoff` with `?touch=0` on a touch screen: no controls, the canvas placed as without them.
- `scripts/apps-check-test.sh`: the manifest rules for `touch`.

## Consequences

- Keyboard games are playable on phones and tablets without a change to their sources. The cost is a longer `site` job: about 40 to 60 seconds per game and build.
- Keys that need a modifier, free text and letters not in a game's list have no button; a game that needs them needs a layout with more buttons (at most 8) or a keyboard.
- No haptics, no remapping by the player, no hiding of the controls when a keyboard is attached to a touch device (as ADR-1071).
- A person's check on a real phone is still due for the feel of the d-pad and the buttons; the layout and the events are checked by the tests above.

## Evidence

- `QBOOSTER_DEV_TARGET=emscripten scripts/dev.sh scripts/web-site-test.sh` and `node scripts/browser-touch-keys-test.mjs`: see the pull request for #668.
- Measured in the dev image's headless Chrome (159.0.8154.107): with the keys sent by touch, qTrek's ship moves 8 pixels per tap (the left and top of the ship's rows, from 20, 100 to 28, 84 over the sequence above) and Mars-Rescue's fuel readout changes per thrust key; Deepcable's HUD bar (`SCORE`, ore bar) changes when a core is taken.
