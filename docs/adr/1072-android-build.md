# ADR-1072: The Android build: SDL2's SDLActivity over the sdl2 backend, host-driven, assembled without Gradle in a pinned container stage

- **Status:** Proposed
- **Date:** 2026-12-16
- **Related:** #72 (this decision), #40 (M5), #63, #71, #222, #57; ADR-1054, ADR-1055, ADR-1056, ADR-1057, ADR-1062, ADR-1071, ADR-1083, ADR-1222

## Context

#72 asks for an Android build of SSS through the sdl2 backend, an APK built in CI, and a person playing it on a device with touch and with a gamepad.

- SDL2's Android support is a Java activity (`SDLActivity`, in `android-project/` of SDL's source) that loads `libSDL2.so` and the program's `libmain.so` and calls `SDL_main` on a thread of its own (`SDLMain` in `SDLActivity.java`, SDL 2.32.10). SDL's own template builds with Gradle and the Android Gradle plugin, which fetch their dependencies from Maven repositories at build time.
- The runtime is host-driven on hosts that own the loop (ADR-1062 item 2: mobile uses the thread mechanism); since ADR-1222 every SDL call of the sdl2 backend is made on the host thread.
- SSS embeds its data with `$EMBED` and keeps its settings under `$HOME/.config/sss` on Linux (`SETTINGS_DirFor$`, `src/sys/settingsio.bas` at `sss.ref`). On Android `/proc/self/exe` is the app process (`app_process64`), not the program.

## Decision

1. **Toolchain.** A container stage `android`, built `FROM dev` (ADR-1083), holds the Android NDK r29 (29.0.14206865), build-tools 37.0.0, the `android-36` platform and SDL2 2.32.10's release source, each archive checked against a pinned SHA-256 (`tools/container/install-android-image.sh`), and the JDK, `zip` and `unzip` from the pinned apt snapshot. SDL2 is built in the image with the NDK from SDL's own `Android.mk` (`ndk-build`, API level 21, static libc++) for `arm64-v8a` and `x86_64`. A stage `android-emu` adds platform-tools 37.0.3, the emulator (build 16970787) and the AOSP `android-34` x86_64 system image; `QBOOSTER_DEV_KVM=1 scripts/dev.sh` passes `/dev/kvm`.
2. **No Gradle.** `scripts/android-build.sh` calls the tools directly: the runtime with `make BACKEND=sdl2` and the NDK's clang (`-fPIC`, the project's flags, warnings fail the build), the program's C and the entry linked into `lib/ABI/libmain.so` beside `libSDL2.so`; SDL's Java sources and `QbrtActivity` through `javac` and `d8`; the manifest and SDL's launcher icon through `aapt2`; `zipalign -P 16` (16 KB pages) and `apksigner` with a debug key. Every input is in the image or the repository, so the build needs no network.
3. **Entry.** `runtime/backends/android/qbrt_android.c` defines `SDL_main`: it enters the app's internal storage, sends stdout and stderr to `stdout.txt` and `stderr.txt` there, sets `HOME` to it (a program's per-user settings live in the app's storage; SSS's under `.config/sss`), copies the assets listed in `qbrt-assets.txt` when their stamp changed, and runs `qbrt_host_main` with `argv[0]` naming the program in that directory, so `_STARTDIR$`, the program's directory and the current directory are the app's storage. The headless backend does not read `/proc/self/exe` on Android.
4. **Activity.** `QbrtActivity` (package `qbrt.android`) extends `SDLActivity`. In a debuggable build the launching intent's string arrays `args` and `env` give the program's arguments and environment (for tests: `am start --esa args ...`). The process ends when the activity finishes, so a program started again starts in a fresh process.
5. **Presentation and lifecycle** are SDL's: landscape (`sensorLandscape`), full screen, `SDLActivity`'s pause and resume (the event pump blocks while paused and audio is paused).

## Consequences

- The APK is debuggable and signed with a debug key; a store release needs a release key and is out of scope.
- Touch controls on Android (ADR-1071's virtual pad from SDL's touch events) are a separate change; until then a device is played with a gamepad or a keyboard.

## Evidence

- In a container from the dev image with the pinned NDK, build-tools and platform: SDL2 2.32.10 builds for both ABIs; `make BACKEND=sdl2` with the NDK's clang for `aarch64-linux-android21` prints no warning; `scripts/android-build.sh conformance/win_display_frames.bas` gives an APK that `aapt2 dump badging` reads (minSdk 21, targetSdk 36).
