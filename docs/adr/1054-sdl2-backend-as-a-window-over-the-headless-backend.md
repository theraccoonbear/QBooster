# ADR-1054: The SDL2 backend is a window layered over the headless backend

- **Status:** Accepted
- **Date:** 2026-12-16
- **Related:** issue #54 (tracking #39); #46, #47, #49, #52, #55, #56, #57, #58; ADR-0005, ADR-1041, ADR-1047, ADR-1083

## Context

M4 needs a window so that a person can play SSS. CLAUDE.md allows a backend to depend on its platform library (SDL2 for the sdl2 backend) behind `runtime/platform.h`; the default build must keep needing only a C compiler.

- The headless backend already does everything a window backend needs apart from the window: console text, files, time, storage, the audio queue model (ADR-0005), and frame and audio output (`QBRT_FRAME_DIR`, `QBRT_AUDIO_WAV`; ADR-1047).
- Program output must not depend on the backend. Under SDL's dummy drivers, `make test` must give the headless results.
- The development host has no SDL2 headers (`pkg-config sdl2` fails there). The dev image has `libsdl2-dev` 2.30.0 (ADR-1083).
- With neither `DISPLAY` nor `SDL_VIDEODRIVER` set, SDL 2.30 in the dev image picks its `offscreen` driver. With `SDL_VIDEODRIVER=dummy` it gives a software renderer. Under `xvfb-run` it picks `x11` with an OpenGL renderer. All three were checked with a probe program in the dev image.
- How libqb places the screen in its window is in `internal/c/libqb.cpp` of QB64-PE 4.5.0: in the display code that sets `environment_2d__screen_x1` ... `y2`, and in the callback that applies `full_screen_set`.
  - In a window, the screen is drawn 1:1 at the window's size. A new screen size reshapes the window.
  - With `$RESIZE:STRETCH` (`resize_auto`), the screen is stretched to fill the window.
  - `_FULLSCREEN _STRETCH` (mode 1) stretches to the whole display.
  - `_FULLSCREEN _SQUAREPIXELS` (mode 2) keeps the aspect ratio and adds black bars. It is not whole-number scaling.
  - `_SMOOTH` (`fullscreen_smooth`) selects linear filtering in full screen.
  - A full-screen request takes effect in the display callback, not in the statement. This is why `win_fullscreen` and `win_fullscreen_shown` read the request, not the applied mode.
  - A window close sets `exit_value |= 1`. Until the program has called `_EXIT` (`exit_blocked`), the main loop then ends the program (`end_program`).

## Decision

1. **Build.**
   - `make BACKEND=sdl2` builds `build/libqbrt.a` with the sdl2 backend, with flags from `pkg-config sdl2`.
   - `BACKEND=headless` stays the default. Any other value is an error, and so is `sdl2` without SDL2's development files.
   - `build/backend-id` records the backend, and the archive is rebuilt from scratch when it changes.
   - Both runtime archives (`build/libqbrt.a`, and `build/libqbrt-curl.a` with `HTTP=curl`, ADR-1059) hold the chosen backend. `make -s print-libs` adds `-lSDL2` for `sdl2`, and every script that links programs uses it.
2. **Layering.**
   - `runtime/backends/sdl2/` compiles `runtime/backends/headless/headless.c` a second time, with `runtime/backends/sdl2/layer.h` included first.
   - `layer.h` renames the platform calls that the window replaces to `qbrt_headless_*`.
   - `sdl2.c` defines those calls and passes on to the headless versions. Everything else is the headless code unchanged, frame and audio output included.
3. **Window.**
   - Video starts, and the window opens, at the first frame shown.
   - The backend asks the runtime through `qbrt_gfx_window_page()` whether the program has a shown window with a 32-bit display page. A `$CONSOLE:ONLY` program has no window even when it presents a 32-bit screen with `_DISPLAY`.
   - So a `$CONSOLE:ONLY` program, a `$SCREENHIDE` program before `_SCREENSHOW`, and a program that never shows a 32-bit screen never touch the video system.
   - `$RESIZE` reaches the backend through `qbrt_plat_window_resize(mode)` (ADR-1326; at first `$RESIZE:STRETCH` alone, as `qbrt_plat_window_resize_stretch()`). The generated code calls `qbrt_resize(mode)` at startup.
   - The window opens as "Untitled" and `_TITLE` sets its title (ADR-1337; the first version used the executable's file name).
   - Placement and scaling follow libqb as listed above, with one deliberate difference: with `$RESIZE:STRETCH`, the window opens at the largest whole multiple of the screen that fits in three quarters of the desktop, not 1:1. SSS's 320x240 would otherwise open as a postage stamp. The `_RESIZE` functions report that real size, where qb64pe's report the screen's (ADR-1701).
   - Each `SCREEN` of another size is enlarged in the same way while the window has a size that this rule gave it; a screen too large to enlarge gets its own size. A size that the user gives the window follows qb64pe's rules from then on (the window keeps its width and gets the new screen's shape), until the program shows a screen of the window's own shape, which gets its multiple again.
   - After full screen the window gets the enlarged size again, where qb64pe gives it the screen's. A window whose user had chosen a size gets that one back, in the shape of the screen of that moment, unless it is smaller than the enlarged size in either direction. This is a second deliberate difference: qb64pe drops the user's size (`win_resize_fullscreen_stretch`, ADR-1701), and a player would have to enlarge the window again after every visit to full screen.
   - When the `_RESIZE` statement ends the scaling, qb64pe's rules apply for the rest of the run, and a window that only this rule enlarged goes back to the screen's size. `QBRT_WINDOW_ENLARGE=0` switches all of this off, for comparisons with qb64pe.
4. **Full screen.** A request is applied at the next presented frame, with SDL's desktop full-screen mode. `qbrt_plat_fullscreen_mode` reports the mode in effect, so the `_FULLSCREEN` function behaves as in libqb.
5. **Events.**
   - The window's events are read at each presented frame, at `_EXIT`, every 4 ms of `qbrt_plat_sleep_ns` (`_DELAY`, `_LIMIT`), and when `qbrt_plat_time_ns` is called (TIMER) at least 4 ms after the last read.
   - A close request ends the program as SYSTEM does, unless `_EXIT` has been called. In that case `_EXIT` returns 1 once.
   - Exposure and resize redraw the last frame.
   - While automatic display is on and the program has a shown window with a 32-bit display page, the display page is presented when events are read, at most once every 16 ms. These frames go only to the window, not to `QBRT_FRAME_DIR`.
6. **Not yet in this backend.**
   - Keyboard, mouse and game controllers (#55, #56): no input, as on the headless backend.
   - Audio (#57): the headless 48000 Hz queue, whose samples are dropped.
   - SDL's signal handlers are disabled (`SDL_HINT_NO_SIGNAL_HANDLERS`), so Ctrl+C and `timeout` stop the program as before.
7. **Failure.**
   - When SDL cannot start video or open the window, the backend writes one line to stderr and continues without a window.
   - With `QBRT_WINDOW_REQUIRED=1`, it exits with status 1 instead.
8. **CI.** An `sdl2` job runs in the dev image:
   - `make BACKEND=sdl2 WERROR=1`;
   - then `make test`, `make rt-test` and `make sss-test`, with `SDL_VIDEODRIVER=dummy`, `SDL_AUDIODRIVER=dummy` and `QBRT_WINDOW_REQUIRED=1`;
   - then every conformance case under `xvfb-run` with the `x11` driver. `QBOOSTER_WINDOW_DISPLAY=keep` makes `scripts/conformance.sh` leave `DISPLAY` set for window cases.

   The job is Linux only, because the dev image is where SDL2's development files are. The macOS and arm64 portability jobs keep building the default, C-compiler-only backend. (Since ADR-1304 a job of its own builds and tests this backend on macOS, with SDL2 from Homebrew.)

## Consequences

- The window does not respond while the program computes without calling the platform (no frame, TIMER, `_DELAY` or `_LIMIT`). The same holds while END's `Press enter to continue` waits on stdin. Both go away when the program yields at `_DISPLAY` (M5).
- A new platform call that only a window changes needs a rename in `layer.h` and a definition in `sdl2.c`. The headless version stays the fallback behaviour.
- #55 to #57 replace input and audio by adding their calls to `layer.h`.
- Window behaviour (size, stretching, full screen both ways, closing) is checked by a person on a desktop. Under the dummy and Xvfb drivers, CI checks that the window code runs and that output equals the headless output. It does not check what the window shows.

## Evidence

- `make BACKEND=sdl2 WERROR=1` in the dev image: no warnings.
- `scripts/dev.sh env SDL_VIDEODRIVER=dummy SDL_AUDIODRIVER=dummy QBRT_WINDOW_REQUIRED=1 make BACKEND=sdl2 test`: every case passes, as with the headless build. The same run under `xvfb-run` with `SDL_VIDEODRIVER=x11` and `QBOOSTER_WINDOW_DISPLAY=keep` also passes.
- The window cases that present frames (`win_display_saveimage`, `win_autodisplay`, `win_display_frames`, `win_resize_stretch`, `win_screenshow`) exercise window creation, texture upload and presentation under both drivers.

## Addendum: game controllers (#56)

Game controllers are no longer the headless backend's: `runtime/backends/sdl2/pads.c` reads them through SDL's joystick API and reports them through `qbrt_plat_pad_poll`; layer.h renames the headless version, which still supplies `QBRT_PADS` controllers (ADR-1056).

## Addendum: audio (#57)

`layer.h` also renames `push_audio`, `audio_rate` and `audio_queued`: the sdl2 backend plays the raw queue on an SDL audio device, after the headless backend has captured each block for `QBRT_AUDIO_WAV`. The CI job adds `QBRT_AUDIO_REQUIRED=1` and runs `scripts/sdl2-audio-test.sh`. See ADR-1057.

## Addendum: frame pacing and SLEEP in a window (#191)

- **`_LIMIT` with presentation.** A program that draws a 640x480 screen, presents it with `_DISPLAY` and calls `_LIMIT 60`, 300 times, timed with TIMER(.001), in the dev image under `xvfb-run` (host load average about 20, three runs each): qb64pe 4.5.0 took 4.992, 4.999 and 5.018 s (shortest frame 6 to 14 ms, longest 21 to 34 ms); the SDL2 build 4.990, 4.991 and 4.990 s (shortest 6 to 7 ms, longest 20 to 25 ms). The rates match; `qbrt_limit` already pumps the window through `qbrt_plat_sleep_ns`, so nothing changed. `conformance/win_limit_display.bas` keeps it as a window case with wide bounds (120 frames in 1.9 to 4 s), which the sdl2 CI job runs in a real window on its shared display.
- **SLEEP ends on a key press.** libqb's `keydown` sets `sleep_break` at its end (`key_handled`), `sub_sleep` clears it when it starts and checks it after each `evnt(0)`, timed or not. The runtime ports that: `keydown` in `qbrt_keys.c` sets the flag, and `qbrt_sleep` clears it, then reads the input events and checks the flag on each turn. So a key pressed during the SLEEP ends it on every backend that reports keys (the headless backend's input script, the SDL2 window); a key already down when the SLEEP began, and its release, do not. `conformance/win_sleep_key.bas` (blessed from qb64pe with xinject) covers SLEEP with no argument, 0, -1, a count, and the held key; the sdl2 CI job's injected step runs it in the SDL2 window. Alt+Enter, which the runtime handles inside `keydown` before the flag is set, does not end a SLEEP; no case covers what qb64pe does there.

## Addendum: SSS's game on the SDL2 backend in CI (#292)

The `sss-game-sdl2` job (a separate job, so the headless build's output is untouched; part of "All checks pass") builds SSS's game with `BACKEND=sdl2` and runs, under `SDL_VIDEODRIVER=dummy`, `SDL_AUDIODRIVER=dummy`, `QBRT_WINDOW_REQUIRED=1` and `QBRT_AUDIO_REQUIRED=1`, the same targets as the `sss-game` job: `make sss-game`, `make sss-render` (the ratchet in `conformance/sss-render-passing.txt`, tolerance 0 with the scenes' masks) and `make sss-playthrough` (each `milestones.log` byte-identical to the qb64pe build's). The scripts are the headless job's; `BACKEND=sdl2` in the environment makes `scripts/sss-game.sh` link `-lSDL2`. Run in the dev container: 26 of 26 scenes and 53 of 53 frames match (56 s with the build), and all four playthrough runs pass with identical milestone logs (89 s). The SDL2 window and renderer do not change a pixel or a frame number the game records.
