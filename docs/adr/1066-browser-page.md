# ADR-1066: The browser backend: one static page that picks the JSPI or the Asyncify build, a canvas, keys by KeyboardEvent.code, Web Audio

- **Status:** Accepted
- **Date:** 2026-12-16
- **Related:** #66 (this decision), #40 (M5), #63, #64, #67, #275; ADR-1054, ADR-1055, ADR-1056, ADR-1057, ADR-1062, ADR-1064, ADR-1083

## Context

ADR-1062 decided that a browser build comes in two variants, a JSPI build and an Asyncify build, and that the page feature-detects JSPI and loads the Asyncify build where JSPI is missing, so that browsers released before JSPI support keep working. ADR-1064 built both mechanisms for node with the headless backend. #66 puts a program on a web page: its frames on a canvas, the keyboard and mouse, audio, its data files, and a host loop the browser drives.

What the program sees must be what it sees with the other backends, which follow qb64pe on Linux: the same `_KEYHIT`, `_KEYDOWN` and `INKEY$` codes (ADR-1055; the runtime's tables in `runtime/core/qbrt_keys.c` give them from a USB HID usage and the modifier state), the same mouse messages (X11 button numbers, ADR-1055), the same audio accounting (ADR-1057).

Facts established while building it (Emscripten 7.0.5, Chrome for Testing 159.0.8154.107 headless shell, in the dev image):

- **A page cannot block.** Emscripten's `nanosleep` without pthreads spins on the clock (ADR-1064). A program's wait must therefore be the host's: the step returns `QBRT_STEP_WAIT` with `wait_ns`, and the page steps again from a timer.
- **The physical key is in `KeyboardEvent.code`.** W3C "UI Events KeyboardEvent code Values" names each physical key whatever the layout (`KeyA`, `Backslash`, `IntlBackslash` "between the left Shift and Z keys", `MetaLeft`, `NumpadDecimal`...); the US `\|` and the UK `#~` key report the same code, `Backslash`. Firefox named the meta keys `OSLeft` and `OSRight` before it followed the spec (recalled, not verified this session; both names are accepted).
- **Pointer capture did not hold for DevTools mouse events in headless Chrome.** With `setPointerCapture` called in `pointerdown`, `hasPointerCapture` stayed false and the moves and the release outside the canvas went to its parent. The page therefore also listens on the window while a button pressed on the canvas is held.
- **A second button held with the first is reported in `PointerEvent.buttons`**: in the Pointer Events model `pointerdown` and `pointerup` mark only the first press and the last release (recalled, not verified this session). `win_mouse` presses 1 and 3 together; it passes since the page takes every button change from `buttons`.
- **Middle-button press starts autoscroll** unless `mousedown` is cancelled; the canvas cancels it.
- **The lock state Chrome reports with DevTools key events does not follow the lock keys pressed through DevTools**: `win_keys_caps` saw Caps Lock still on after its second press. Real keyboards report it through `getModifierState`, which the page follows.
- **No server headers are needed.** Neither build uses threads or `SharedArrayBuffer`, so no COOP/COEP; the page uses relative URLs only. `scripts/web-test.sh` serves `build/` and opens each page under a sub-path (`/web/`, `/web-test/NAME/`).

## Decision

1. **`make TARGET=wasm BACKEND=browser WASM=jspi|asyncify`** builds `build/wasm/libqbrt-browser-<mechanism>.a`: the runtime, the headless backend compiled again under the sdl2 backend's layer renames (`runtime/backends/sdl2/layer.h`), `runtime/backends/browser/browser.c` over it, and the context of ADR-1064. Programs link with `-sENVIRONMENT=web`, no entry point (`--no-entry`), `-sFORCE_FILESYSTEM`, the same stack and memory as under node, `browser.js` as a JS library and `keys.js` as a pre-js. Under JSPI the promising exports are `qbrt_browser_step` and `qbrt_em_program`; the Asyncify list qbooster writes is unchanged (no browser call yields).
2. **One directory of static files per program**, made by `scripts/web-build.sh FILE.bas OUT`: `index.html`, `page.js`, `config.js` (name, path, arguments, title), `jspi/NAME.{js,wasm}`, `asyncify/NAME.{js,wasm}`, and with `--data DIR@PATH` one Emscripten data package `NAME.data` plus its loader, shared by both builds. qbooster translates once; every compile and link must print nothing.
3. **The page picks the build.** `page.js` loads `jspi/` when `typeof WebAssembly.Suspending === 'function'` (V8's documented check for the current JSPI API, ADR-1062) and `asyncify/` otherwise. `?wasm=jspi|asyncify` forces one, `?args=` replaces the arguments, `?scale=N` fixes the scale, `?console=1` keeps the console text over the frames. `window.qbrtPage` reports the phase, the mechanism, the output and the frame count.
4. **The program starts on the first click or key**, which lets the AudioContext start (autoplay rules) and gives the page the focus.
5. **The host loop** (`browser.js`) calls `qbrt_browser_step` (`qbrt_host_step` underneath):
   - after a frame, the next step is at the next `requestAnimationFrame`;
   - after a wait, after `wait_ns` on a timer; the program's own sleep then only spins out what is left of the wait counted from the yield (`qbrt_plat_sleep_ns` in `browser.c`);
   - after a poll yield, at once, but after the page's own events (a `MessageChannel` message, which timer clamping does not delay);
   - `QBRT_WAIT_INPUT` (the END prompt): the page has no console input; a read is at end of input at once.
6. **Frames.** The canvas has the screen's size; frames are converted from BGRA to opaque RGBA (`putImageData`). `_AUTODISPLAY` shows the display page at most every 16 ms when the program reads the clock or sleeps, as the sdl2 backend does. The canvas is placed in the page's stage (the whole viewport, or the full-screen element):
   - a window: the largest whole number of device pixels per screen pixel that fits (at least one), centred; `?scale=N` fixes it;
   - `$RESIZE:STRETCH`: as large as the stage allows with the screen's aspect ratio kept;
   - `_FULLSCREEN _STRETCH`: the whole stage; `_FULLSCREEN _SQUAREPIXELS`: aspect kept, bars around; `_SMOOTH` filters in full screen only, as in the sdl2 backend;
   - a full-screen request goes to `requestFullscreen` on the stage at the next frame; a browser refuses it without a recent user gesture, so a refused request is made again at the next key or click. Escape is kept for the program where the browser has the Keyboard Lock API (`navigator.keyboard.lock(['Escape'])`); leaving full screen through the browser reports mode 0.
7. **Keys.** `keys.js` has the only table: `KeyboardEvent.code` to the HID usage (keyboard page 7) that the platform's key events carry (`platform.h` section 3). The runtime's tables do the rest, so the codes are those of a pc105 keyboard with the "us" layout whatever layout the user has, as with the other backends. The modifier and lock state of each event is the state before it, kept as an X server keeps it: a modifier is on while one of its keys is down, Caps Lock and Num Lock toggle on each press; on any other key's event it is brought in line with the browser's `shiftKey`, `ctrlKey`, `altKey` (or `AltGraph`) and `getModifierState('CapsLock' | 'NumLock')`, which then hold the state before and after alike. A repeat is a release and a press, a modifier's repeat is dropped (sdl2.c). `KeyboardEvent.key`, text input and IME composition are not used (`isComposing` events are ignored): an input method hides and merges key events (#275). Every key's default action is cancelled while the page runs.
8. **Mouse.** A pointer position is the program's window pixel, the window being the canvas's box measured in screen pixels, so the window pixel is the screen pixel under the pointer and `screen_place` is 0, 0, 1, 1 once a frame is shown: `_MOUSEX`, `_MOUSEY` and the mouse device's axes (ADR-1055) come out as in a desktop window at 1:1. Buttons come from `PointerEvent.buttons` as X11 numbers (1 left, 2 middle, 3 right, 8 back, 9 forward); a wheel step is a press and a release of 4, 5, 6 or 7, one per 100 pixels, 3 lines or a page of `deltaY` or `deltaX`, the remainder carried over. Events count over the canvas, and anywhere while a button pressed on it is held. The page's focus and blur are `QBRT_EV_FOCUS`. (Amended by ADR-1071: one pointer at a time, a touch is the left button, and a press where the pointer was not last reported comes after a motion there.)
9. **Gamepads.** `navigator.getGamepads()` is read at each device poll: a pad that appears is added with the browser's button and axis counts and the vendor and product parsed from its id where the browser gives them, then each button and axis change is an event. Numbering follows the browser (its "standard" layout where it has one), not Linux evdev's order that qb64pe uses (ADR-1056): a known difference.
10. **Audio.** `_SNDRATE` is the AudioContext's own rate. Each block the runtime pushes (1024 frames, `qbrt_snd.c`) becomes an `AudioBuffer` scheduled at the end of the one before (or now, after an underrun); `_SNDRAWLEN`'s queue is the time scheduled and not yet played. Without an AudioContext the headless queue drains in real time, as the sdl2 backend does without a device. #67 may move this to an AudioWorklet.
11. **Files.** Data files are packaged with Emscripten's file packager (`--data DIR@PATH`) and loaded before the program into its in-memory file system; the program is at `/app/NAME` (`--program`), and its directory is created before it starts. Files it writes live in memory until the page is closed (#67 persists them). For SSS: `assets/` at `/app/assets`, the game at `/app/sss`, started with `--no-telem`; settings go to `/home/web_user/.config/sss`.
12. **SSS for the browser:** `make TARGET=wasm web` (in the emscripten stage) or `make sss-web` (from the host: builds in the container, then serves `build/web` with `scripts/web-serve.py` on `127.0.0.1:8066`).
13. **Tests.**
    - `scripts/browser-keys-test.sh` (in `make TARGET=wasm test`): every conformance case whose input script presses a key, with each key turned by `scripts/browser-keys-filter.mjs` into the `KeyboardEvent` a browser gives (its code, flags and lock state) and through `keys.js` into platform events, which the headless backend's input script hands to the runtime as `key USAGE VALUE MODS` steps; the blessed output must come out. The lock cases are here.
    - `scripts/web-test.sh` (`make TARGET=wasm web-test`, CI job `web`): headless Chrome from the emscripten stage of the dev image (Chrome for Testing's headless shell, pinned by version and SHA-256 in `install-emscripten-image.sh`), driven over the DevTools protocol by `scripts/web-cdp.mjs` with node's own WebSocket. For both builds: input cases built for the browser, their scripts played as Chrome key and mouse events (codes of the physical keys, mouse positions on the canvas, `?scale=1`), must print their blessed output; SSS must start on a click, take keys, run 600 frames with a running AudioContext and audio scheduled, draw more than a few colours and write nothing to stderr. The job uploads `build/web` as the workflow artifact `web`.
14. **SSS's page is published on GitHub Pages** (below): `main`'s at the site's root, each pull request's from this repository at `pr-N/`.

## Differences from the sdl2 backend

- A window opens at the screen's size; a page scales the screen by a whole number to fit the viewport (`?scale=1` gives the window's size).
- `$RESIZE:STRETCH` keeps the screen's aspect ratio in the stage; a desktop window stretches to whatever size a person drags it to.
- Full screen needs a user gesture: a request made with none waits for the next key or click. Leaving full screen with the browser's own key or gesture sets the mode to 0 (as a desktop window manager might too). Where the Keyboard Lock API is missing (Firefox; recalled, not verified this session) Escape leaves full screen and does not reach the program.
- There is no close button: `_EXIT` never reports a close request; closing the tab ends the program without SYSTEM.
- A hidden tab gets no animation frames and slow timers: the program stops between frames, and its audio queue runs dry.
- Some key combinations never reach a page (the browser's own, such as closing the tab); the codes of those that do are the pc105 "us" codes whatever the user's layout.
- Pointer positions outside the browser window are reported only where the browser gives pointer capture.
- Gamepad numbering is the browser's, not evdev's.
- Text screens are not drawn (as in the sdl2 backend).
- No console input: a read is at end of input at once.

## Publishing on GitHub Pages

`main`'s page at `https://<owner>.github.io/QBooster/`, each pull request's at `https://<owner>.github.io/QBooster/pr-N/`.

- **Mechanism.** The `gh-pages` branch holds the site, and Pages serves it from its root ("Deploy from a branch"). The `pages` job of `ci.yml` runs after the `web` job in the same run and downloads its `web` artifact, which holds only static files. It pushes the files with `peaceiris/actions-gh-pages`, pinned by commit (v4.1.0, `84c30a85c19949d7eee79c4ff27748b70285e453`): to the root for a push to `main`, to `pr-N/` for a pull request. `keep_files` is on, so a deploy adds and replaces files and never removes another deploy's directory. The action also writes `.nojekyll`. Then `pages-comment` posts the preview's address on the pull request with `scripts/pages-comment.sh`, as one comment edited on each push. `pages-cleanup.yml`, on the pull request's `closed` event, removes `pr-N/` with `scripts/pages-remove.sh`. Every job that pushes `gh-pages` shares the concurrency group `gh-pages` and never cancels a run in progress, so pushes do not race.
- **Why not `workflow_run`, or `actions/deploy-pages`.** A `workflow_run` deploy runs from the default branch only, so a pull request that changes the deploy could not preview itself. `actions/deploy-pages` publishes one artifact as the whole site, so previews would mean reassembling `main` and every open pull request's artifact on each deploy, and artifacts expire.
- **Permissions.** `ci.yml` and `pages-cleanup.yml` default to `contents: read`. Only `pages` and `remove-preview` get `contents: write`, to push `gh-pages`. Only `pages-comment` gets `pull-requests: write`. Pages is enabled in the repository settings with `gh-pages` as its source.
- **Fork pull requests.** They get no preview. Their `pull_request` runs get a read-only token and no secrets (GitHub Actions documentation, "Events that trigger workflows"). Publishing a fork's code would also put a stranger's JavaScript on `<owner>.github.io`, an origin that every project page of the owner shares, storage included. So the deploy jobs run only when the pull request's head repository is this repository. Nothing uses `pull_request_target` or `workflow_run`, the triggers that would give a fork's run a write token.
- **Size.** One preview is about 18 MB (below). Closed pull requests' directories are removed. The branch keeps its history: deploys never force-push.

Known limits: a preview's address works only once Pages is enabled. A file that a later build no longer makes stays in place until its directory is removed (`keep_files`). GitHub documents size limits for a Pages site; they were not checked this session.

## Consequences

- Every browser build ships both mechanisms; a browser downloads one wasm module (SSS: 4.9 MB JSPI or 5.5 MB Asyncify) and the shared data package (7.2 MB). `build/web` for SSS is 17 779 421 bytes in all, of which 7 212 298 the data package.
- The key path is one table of physical keys plus the runtime's tables, tested against qb64pe's blessed output both under node (every key case, locks included) and in a real browser (the cases without lock keys).
- The dev image's emscripten stage carries Chrome's headless shell and the libraries it links (about 130 MB more).
- `make TARGET=wasm test` and `make test` are unchanged by the browser backend, which is built only with `BACKEND=browser`.

## Evidence

- `QBOOSTER_DEV_TARGET=emscripten scripts/dev.sh scripts/web-test.sh` (Chrome for Testing 159.0.8154.107, HeadlessChrome): with JSPI and with Asyncify, `win_keys_hit`, `win_keys_shift`, `win_keys_ctrl_alt`, `win_keydown`, `win_keyclear`, `win_sleep_key`, `win_alt_enter`, `win_mouse`, `win_mouse_device`, `win_exit_mouse` and `win_resize_stretch` print their blessed output; SSS ran 601 and 603 frames at 60.3 frames per second, the AudioContext running at 44 100 Hz with 91 to 100 ms scheduled.
- `scripts/browser-keys-test.sh`: 13 cases with keys (`win_inkey`, `win_keys_caps` and `win_keypad` among them) pass through `keys.js`.
- Measured in headless Chrome with a scratch page: `hasPointerCapture` false after `setPointerCapture` in `pointerdown` for DevTools mouse events; Caps Lock still on in `win_keys_caps` after its second press through DevTools.
- Documentation, fetched 2026-12-16: W3C "UI Events KeyboardEvent code Values" (www.w3.org/TR/uievents-code/); GitHub Docs "Using custom workflows with GitHub Pages" (`pages: write`, `id-token: write`, the `github-pages` environment) and "Events that trigger workflows" (read-only token for forks, `workflow_run` write access); Chrome for Testing's `last-known-good-versions-with-downloads.json` (Stable 159.0.8154.107).
