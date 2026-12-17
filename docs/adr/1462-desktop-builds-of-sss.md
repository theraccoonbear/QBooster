# ADR-1462: Desktop builds of SSS: a self-contained, unsigned SSS.app from the sdl2-macos job; the Steam Deck tarball as the Linux build; Windows waits for the sdl2 backend there

- **Status:** Proposed
- **Date:** 2026-12-17
- **Related:** #462 (this decision), PR #384, PR #408, PR #454; ADR-1054, ADR-1073, ADR-1304, ADR-1380

## Context

#462 asks CI for SSS builds a person can download and run on a desktop without building anything: unsigned (no signing with a developer identity, no notarisation), each in one file, with first-launch notes.

What was established:

- **macOS runners.** `macos-latest` is arm64 with 3 CPUs (ADR-1304's diagnostic runs; this branch's run writes `uname -m` and the toolchain to the step summary). macOS runner time is the scarcest CI resource, so the app is built in the existing `sdl2-macos` job's straight-through leg, not a job of its own.
- **Homebrew's SDL2 cannot be shipped as it is.** The `sdl2-macos` job links Homebrew's `sdl2`, which is sdl2-compat 2.32.74 over SDL3 3.4.22 (ADR-1304): `libSDL2` loads `libSDL3` at run time, not through a load command, so `otool -L` would not show the second library a bundle must carry, and Homebrew's bottles are built for the runner's macOS version. SDL2 2.32.10 from its release source (the pin and checksum the iOS and Android builds use, ADR-1072, ADR-1073) builds as one `libSDL2-2.0.0.dylib` with CMake for any deployment target.
- **SSS's data is in the program.** At `sss.ref` every asset the game reads is `$EMBED`ded (`sss.bas` lines 18 to 77; ADR-0015), so qb64pe's build is one executable, and qbooster's is too. The game's other file reads (searched in `sss.bas` and `src/`: `OPEN ... FOR INPUT|BINARY`, `_LOADIMAGE`, `_READFILE$`, `_FILEEXISTS`) are its settings, `--input-script`, the telemetry CSV and the developer modes (`--backdrop-dev`, `--explosion-dev`, `--thruster-dev`, `--enemy-dev`, `--speech-dev`), which re-read files from disk; every `_LOADIMAGE` reads memory; `MUS_LoadOverlayFile%` and `SPK_FormantsLoadFile%` are called only by SSS's tools and tests; `E3D_OBJMtlPath$` only builds a path string. None is a qbooster gap. SSS has no icon file (no `.icns`, `.ico` or icon PNG in the checkout). Under qbooster `_OS$` is `[LINUX][64BIT]` on every target (ADR-1343), so SSS keeps its settings in `~/.config/sss` on macOS (`SETTINGS_DirFor$`, `src/sys/settingsio.bas`). An app started from Finder starts in `/`, which is not writable, and SSS then writes no telemetry CSV (`sss.bas` line 145).
- **Linux.** The Steam Deck tarball (PR #408, ADR-1380, artifact `sss-steamdeck`) is built in Valve's Steam Runtime 3 SDK with SDL2 2.32.10 built to need only glibc (every display and audio library loaded with `dlopen`), needs glibc 2.29 symbols at most, and its CI job runs `sss.sh --version` and a 300-frame run in Arch Linux's base image, which has no SDL2. That is a generic x86-64 Linux build already.
- **Windows.** PR #384's `windows` job (MSYS2 UCRT64, MinGW-w64 gcc) builds and tests the headless backend only: it runs `make WERROR=1` without `BACKEND=sdl2`, installs no SDL2 package, and its description says "The sdl2 backend is not built on Windows yet."

## Decision

1. **macOS: `scripts/macos-app.sh` builds `SSS.app`** for the machine's architecture in `build/macos/ARCH/`:
   - SDL2 2.32.10 from its pinned, checksummed release as a shared library, deployment target macOS 11.0 (the first for arm64), cached in CI by the script's hash, with a stamp naming the release, arch, target and Xcode;
   - the runtime (`BACKEND=sdl2`, its own `BUILD` directory) and SSS (`scripts/sss-game.sh`, which also checks `--version` and `--help` against the qb64pe build's) linked against that SDL2 through `PKG_CONFIG_PATH`, with `MACOSX_DEPLOYMENT_TARGET=11.0`; the Makefile is unchanged;
   - the bundle holds the program and what the sdl2 backend needs beyond qb64pe's build of SSS, nothing else: `Contents/MacOS/sss`; `Contents/Frameworks/libSDL2-2.0.0.dylib` with the install name `@rpath/libSDL2-2.0.0.dylib`, the program's only rpath `@executable_path/../Frameworks`; `Contents/Info.plist` with the bundle ID `org.qbooster.sss` (as the iOS build, ADR-1073), SSS's `VERSION`, `LSMinimumSystemVersion` 11.0. No data files (SSS embeds them, as qb64pe's single executable does) and no icon (SSS has none);
   - **an ad hoc signature** (`codesign --force --sign -`) on the library, then on the app, verified with `codesign --verify --deep --strict`. This is not signing with an identity: arm64 macOS runs no code without a valid signature, the linker's ad hoc signature covers the file as linked, and `install_name_tool`'s changes void it;
   - the script fails if the program or the library names a library other than the bundled SDL2, `/usr/lib/` and `/System/Library/` (`otool -L`), or has any other rpath;
   - the zip `SSS-macos-ARCH.zip`, written with `ditto -c -k --keepParent`, which keeps the bundle's permissions and signature.
2. **`scripts/macos-app-test.sh ZIP`** unpacks the zip (`ditto -x -k`) as a download would be, into a new directory outside the repository (`mktemp -d`), so no SSS checkout or build tree is reachable, and runs the app from an empty directory there, with time limits: checks that the zip holds only the program, SDL2, `Info.plist` and the signature, and verifies the signature; runs `Contents/MacOS/sss --version` (the build's output, exit 0); runs `--no-telem --frames 300` under SDL's dummy drivers with a window and an audio device required, with `DYLD_PRINT_LIBRARIES`, and fails unless the bundle's SDL2 was loaded and every other image is the program or under `/usr/lib/` or `/System/Library/`; then starts the app through Launch Services (`open -n -W`), as Finder does, with `--version` (its standard output must be the same) and with `--no-telem --frames 300` in a real window (it must exit by itself); and checks that the run directory is still empty.
3. **CI:** the `sdl2-macos` job's straight-through leg runs both after SSS's game targets and uploads the zip as the artifact `sss-macos`. arm64 only (see Consequences for a universal build).
4. **Linux:** the Steam Deck tarball is the Linux x86-64 download; no second Linux package is built. The README names it as such.
5. **Windows:** nothing is packaged until the `windows` job builds the sdl2 backend. What is missing is recorded on #462: an SDL2 for MinGW-w64 UCRT64 (MSYS2's `mingw-w64-ucrt-x86_64-SDL2`, or the release source as the other targets build it), `make BACKEND=sdl2` and the suites under SDL's dummy drivers on the runner, then a zip of `sss.exe` and `SDL2.dll` (no data files: they are embedded) as the artifact `sss-windows`.
6. **No publishing.** The builds are workflow artifacts: downloading needs a GitHub login and they expire with the repository's artifact retention. A public download page or GitHub Releases would be publishing, which needs a person's go-ahead, and is not done here.

## Consequences

- A person on Apple silicon with macOS 11 or later downloads one zip and opens `SSS.app` after allowing it once (README, "Try it"): right-click Open, System Settings > Privacy & Security > Open Anyway, or `xattr -dr com.apple.quarantine SSS.app`.
- The app's SDL2 is not the one the `sdl2-macos` suites run against (Homebrew's sdl2-compat): the shipped build is checked by its own launch test, and SDL2 2.32.10 is the version the iOS, Android and Steam Deck builds already use.
- **A universal (arm64 and x86_64) app is not cheap here.** SDL2 builds for both in one CMake run, but the runtime and SSS would be compiled a second time with `-arch x86_64` (the step's time is on the run's summary) on the busiest runner type, and the x86_64 slice could not be launched without Rosetta 2, which was not checked on the runner. It is left out until an Intel Mac build is asked for.
- What a person sees and hears (a real Cocoa window, CoreAudio, a controller, Gatekeeper's dialogs on a quarantined download) is not checked by CI; that is a hand check on #462.

## Evidence

- `scripts/macos-app.sh`, `scripts/macos-app-test.sh`, `.github/workflows/ci.yml` (`sdl2-macos`).
- The CI runs of PR for #462: the step summary of `scripts/macos-app.sh` (`otool -L`, the `minos` of the program, the zip's size) and `scripts/macos-app-test.sh`'s output.
- PR #408 and ADR-1380 for the Linux tarball; PR #384's workflow and description for Windows.
