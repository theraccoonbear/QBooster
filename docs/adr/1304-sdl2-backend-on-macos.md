# ADR-1304: The sdl2 backend is built and tested on macOS with Homebrew's SDL2 (sdl2-compat over SDL3)

- **Status:** Accepted
- **Date:** 2026-12-16
- **Related:** #304, #222, PR #303; ADR-1036, ADR-1054, ADR-1057, ADR-1062, ADR-1209, ADR-1222

## Context

CI built and tested the sdl2 backend (ADR-1054) on Linux only, in the dev image. The macOS portability job builds the headless backend. macOS differs from Linux in two ways that matter to the backend: SDL comes from a package manager rather than the system, and AppKit allows window and event calls only on the process's main thread (ADR-1062 decision item 2, ADR-1222).

Diagnostic runs on the `macos-latest` runner (branch `diag/macos-sdl2-304`, runs 49857219554, 49859115521 and 49860324301; 3 CPUs, arm64) found:

- **SDL2 from Homebrew is sdl2-compat.** `brew install sdl2` installs `sdl2-compat` 2.32.74 ("SDL2 compatibility layer that uses SDL3 behind the scenes"; `sdl2` is an alias) with `sdl3` 3.4.22. `pkg-config --libs sdl2` gives `-L/opt/homebrew/lib -lSDL2main -lSDL2 -Wl,-framework,Cocoa`. Runner: macOS 26.7.3, Apple clang 21.0.0, Homebrew 7.0.19. The dev image has SDL2 2.30.0 itself (Ubuntu 24.04's `libsdl2-dev`).
- **The build is clean:** `make BACKEND=sdl2 WERROR=1` builds with no warnings.
- **The audio device's default rate differs under the dummy driver.** `SDL_GetDefaultAudioInfo` (scripts/diag-ainfo.c on the diagnostic branch, which opens the default device the way `audio_ready` in `runtime/backends/sdl2/sdl2.c` does):

  | SDL | driver | default info | device opened at |
  |---|---|---|---|
  | 2.30.0 (dev image) | dummy, disk | none ("That operation is not supported") | 48000 Hz |
  | sdl2-compat 2.32.74 / SDL3 3.4.22 (macOS) | dummy, disk | 44100 Hz | 44100 Hz (the backend asks for the default) |
  | sdl2-compat 2.32.74 / SDL3 3.4.22 (macOS) | coreaudio | 48000 Hz | 48000 Hz |

  The backend asks for the device's default rate and `_SNDRATE` is the rate it got (ADR-1057), as qb64pe takes miniaudio's device rate. So under the dummy driver a program on macOS sees `_SNDRATE` 44100 and on Linux 48000. That is the host's SDL, not qbooster. It showed in one place: `scripts/headless-output-test.sh` ran `snd_raw_file` with the audio unset, so a `BACKEND=sdl2` build opened the dummy device, and the WAV header's rate (the program's rate) was 44100 where the test expects the headless backend's 48000 ("FAIL wav: header fields", run 49857219554). The conformance cases do not see it: `scripts/conformance.sh` runs every case with `QBRT_AUDIO_DRAIN=never` unless it sets the variable, which opens no device.
- **Under the dummy drivers everything else matches the Linux results:** `make test` straight through and host-driven (625 cases pass, 11 skipped by `' requires:`: the x87, glibc-libm and fine-sleep cases, ADR-1036, ADR-1209), `make rt-test`, `scripts/sdl2-audio-test.sh` (disk driver: the device played exactly the captured frames), and SSS's game: `make sss-render` 26 of 26 scenes and 53 of 53 frames, `make sss-playthrough` with all four milestone logs identical to the qb64pe build's, straight through and host-driven.
- **Real Cocoa windows work straight through.** With SDL's default video driver the runner opens Cocoa windows: every case passes except the 21 input cases, which `scripts/conformance.sh` runs under `xvfb-run` when the display is kept, and macOS has none (exit 127).
- **Host-driven, the window must be on the main thread.** On main before PR #303 the sdl2 backend calls SDL on the program thread (ADR-1062 implementation note). Run host-driven with Cocoa, `win_display_frames` exits with status 1 and `sdl2: cannot start video: No available video device`; straight through it prints `frames 5`. With PR #303 merged (every SDL call on the host thread, ADR-1222), the same run prints `frames 5`, and every non-input case passes host-driven with Cocoa windows (604 of 604, run 49860324301). In `qbrt_host_main` the host thread is the one that called `main()`, so the process's main thread; the Cocoa run is what shows SDL's window work actually happens there.

## Decision

1. **A CI job `sdl2-macos`** on `macos-latest`, in the "All checks pass" gate, one job per execution mode (`straight`, `host`): `scripts/macos-sdl2-deps.sh` installs coreutils, bash, pkgconf and sdl2 from Homebrew without updating Homebrew (so the formulae are the runner image's) and writes the versions to the step summary; then `make BACKEND=sdl2 WERROR=1`, and under SDL's dummy drivers with a window and an audio device required, `make test`, `make rt-test`, `make sss-game`, `make sss-render` and `make sss-playthrough`. The straight-through job also runs `scripts/sdl2-audio-test.sh` and `scripts/cocoa-window-test.sh`, the window cases without input scripts with real Cocoa windows. The host-driven job (since PR #303 is on main) also runs `scripts/host-test.sh --sdl2`, which checks that the sdl2 backend's host side runs only on the host thread, and `scripts/cocoa-window-test.sh --host-driven`, the same Cocoa window cases with the program on its own thread and SDL on the main thread; its `make test`, `make sss-render` and `make sss-playthrough` run host-driven (`EXEC=host`). Homebrew installs one version of a formula, so the versions are recorded, not pinned; a new runner image can bring a new SDL, and the summary says which.
2. **`scripts/headless-output-test.sh` runs its audio cases with `QBRT_AUDIO_DRAIN=never`,** the headless backend's default, so that it tests the headless WAV writer on every backend and no SDL device decides the rate. The 48000 Hz header it checks is the headless backend's rate.
3. **The device's default rate stays the device's.** No macOS-only case is needed: no blessed case depends on the rate of an opened SDL device.
4. **The input cases run under the dummy drivers on macOS** (`make test`), not with Cocoa windows: on a shared desktop the focus changes of other cases' windows could reach them, which is why `scripts/conformance.sh` gives each its own X server on Linux.

## Consequences

- The sdl2 backend, its gamepad code (`runtime/backends/sdl2/pads.c`, `scripts/pad-test.sh` in `make test`), its audio and host-driven execution are compiled and run on macOS on every pull request.
- A window opened off the main thread in host-driven mode fails `scripts/cocoa-window-test.sh --host-driven` on macOS, where the dummy driver would not notice.
- Real keyboard and mouse input through Cocoa, and what a person sees in the window, are not checked by CI; that is a hand check on #304.

## Evidence

- Diagnostic workflow `.github/workflows/diag-macos-sdl2.yml` on branch `diag/macos-sdl2-304` (deleted after use), runs 49857219554 (main and PR #303 side by side), 49859115521 (default audio info, Cocoa host-driven on main) and 49860324301 (the suites as the job runs them, with PR #303 merged).
- `scripts/macos-sdl2-deps.sh`, `scripts/cocoa-window-test.sh`, `scripts/headless-output-test.sh`, `.github/workflows/ci.yml` (`sdl2-macos`).
