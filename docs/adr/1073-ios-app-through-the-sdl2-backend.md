# ADR-1073: An iOS app is the sdl2 backend linked with SDL2 built from source, its start directory the app's Documents folder; CI runs it in the iOS Simulator

- **Status:** Accepted (the device build is unsigned in CI; a person's device check is open on #73)
- **Date:** 2026-12-16
- **Related:** #73 (this decision), #40 (M5), #72, #71, #303; ADR-1054, ADR-1055, ADR-1057, ADR-1062, ADR-1071, ADR-1222, ADR-1304

## Context

#73 asks for an iOS build of SSS through the SDL2 backend. iOS differs from the desktop in what matters here: no SDL2 package exists for the iOS SDKs, an app's process is started by the system (SpringBoard) with no launch folder and no environment from a person, UIKit allows window and event calls on the main thread only, and an app can be installed on a device only when it is signed for that device.

Diagnostic runs on the `macos-latest` runner (branch `diag/ios-73`, runs 49882511623, 49883577328 and 49900664592; 3 CPUs, arm64) found:

- **Toolchain.** macOS 26.7.3, Xcode 26.6 (17F113), iphonesimulator and iphoneos SDK 26.5; simulator runtimes iOS 26.2, 26.4 and 26.5 installed; CMake 4.5.1 and jq in the image; Homebrew's bash and coreutils as the portability job installs them.
- **SDL2 from source.** SDL2 2.32.10 (`SDL2-2.32.10.tar.gz`, SHA-256 `5f5993c5…5165`, as GitHub lists the release asset) builds with CMake (`CMAKE_SYSTEM_NAME=iOS`, static, no tests) for each SDK in about two minutes. `sdl2-config --static-libs` names `libSDL2.a`, `-lpthread -lm` and the frameworks (CoreVideo, CoreAudio, AudioToolbox, AVFoundation, CoreBluetooth, CoreGraphics, CoreMotion, Foundation, GameController (weak), Metal, OpenGLES, QuartzCore, UIKit, CoreHaptics (weak)), but not `libSDL2main.a`, SDL's UIKit `main`, which starts the application and calls `SDL_main` on the main thread once it has launched. Linking the runtime's own `main` (`core/qbrt_entry.c`) instead leaves `_main` undefined (run 49882511623).
- **The runtime builds warning-free** for `arm64-apple-ios14.0-simulator` and `arm64-apple-ios14.0` with Xcode's clang and the project flags, and so do the probe and SSS's 26k-line program.
- **A simulator app runs as a process on the host.** `xcrun simctl launch --console-pty` passes arguments, passes `SIMCTL_CHILD_NAME` as the environment variable `NAME`, and copies the app's stdout to its own. The app reads the host's files by absolute path (`/Users/runner/...`), but `/tmp` is the device's own. `HOME` is the app's data container; its `Documents` folder exists and is writable, and `simctl get_app_container ... data` names it on the host. The app's current directory at launch is not a launch folder a person chose.
- **simctl's status is not the app's.** The launch probe exits with `SYSTEM 3` and `simctl launch` returns 0. RunningBoard logs `[app<ID((null))>:PID] termination reported by launchd (0, 0, 768)`: 768 is the wait status of exit status 3.
- **The first launch after a boot can take minutes.** In run 49883577328 the first two launches of the probe printed nothing within 120 s; in run 49900664592 three launches took 7, 5 and 5 s.
- **Straight through works.** SDL2's UIKit main calls `SDL_main` on the main thread, and the program draws its window and pumps its events there. The probe prints its 120 frames; SSS `--version` prints what the qb64pe build prints; SSS's whole playthrough (`--settings-dir . --input-script .../playthrough.txt`, `SSS_MILESTONE_LOG=milestones.log`) ran in 86 s with its milestone log identical to the qb64pe build's (`conformance/sss-game/milestones/playthrough.log`) and three `boss_defeated` rows in `sss_telemetry.csv`, both written in Documents. A screenshot mid-run shows the game drawn in the simulator's window, upright in a portrait screen.
- **Host-driven before #303 does not.** With `QBRT_EXEC=host` the program thread calls SDL, and UIKit reports `threading violation: expected the main thread`; the probe prints its first lines and never its frames. ADR-1222 (#303) moves every SDL call to the host thread, which in `qbrt_host_main` is the thread that called the entry, here the main thread.

## Decision

1. **`make TARGET=ios`** builds the runtime for an app: the sdl2 backend only, Xcode's clang (`xcrun -sdk SDK clang -target ARCH-apple-iosMIN[-simulator]`), `IOS_SDK=iphonesimulator` (default) or `iphoneos`, `IOS_ARCH=arm64`, `IOS_MIN=14.0` (the first iOS that honours an empty `UILaunchScreen`, without which an app runs letterboxed in a legacy screen size), and `IOS_SDL2`, the prefix of an SDL2 built for that SDK. The archive is `build/ios/SDK/libqbrt.a`; `build/qbooster` stays native. No HTTP yet.
2. **The entry is `runtime/backends/sdl2/ios_main.c`**, `SDL_main` in place of `core/qbrt_entry.c`, linked with `libSDL2main.a`. It makes the app's `Documents` folder (`$HOME/Documents`) the start directory, then runs the program as `main()` does: `_STARTDIR$` is Documents, the current directory the bundle. Documents is the directory of the container a person can reach (`UIFileSharingEnabled`, the Files app), and it is kept across launches and backed up, so settings and the files a program writes beside its launch folder (SSS: `sss_settings.ini`, `sss_telemetry.csv`, screenshots) go there. `QBRT_EXEC` selects the mode as on the desktop; straight through is the default until #303 is merged.
3. **`scripts/ios-sdl2.sh`** builds SDL2 2.32.10 from the release tarball, checked against the pinned SHA-256 before it is unpacked, into `build/ios/sdl2/SDK-ARCH`; a stamp (release, checksum, SDK, arch, deployment target, Xcode) keeps a prefix that is current. **`scripts/ios-build.sh`** links one program (`.bas` or the C qbooster wrote) into `NAME.app` with an `Info.plist`, the data files given and an ad hoc signature for the simulator; for `iphoneos` it signs with `QBOOSTER_IOS_IDENTITY` and `QBOOSTER_IOS_PROFILE` when they are set, else leaves the app unsigned.
4. **Tests run in the iOS Simulator.** `scripts/ios-sim.sh boot` creates a device of the newest installed iOS runtime and an iPhone type it supports. `scripts/ios-run.sh` runs an installed app like a local executable: arguments, the `QBRT_*` and `SSS_*` variables, console output, the files left in Documents copied to the current directory, and the exit status read from RunningBoard's log. `scripts/ios-sim-test.sh` runs the launch probe (`runtime/tests/ios/probe.bas`, its arguments, environment, start directory, a host file, a data file in the bundle, 120 frames, exit status 3) against `probe.expected`, a file written for this test, as nothing here is QB semantics. `scripts/sss-playthrough.sh --ios` runs SSS's own playthrough and tutorial runners with `scripts/ios-run.sh` as the game, one case at a time (one app instance runs at a time), and compares each milestone log with the qb64pe build's as for every other build.
5. **A CI job `ios`** on `macos-latest`, in the "All checks pass" gate: SDL2 for both SDKs (cached by the script's hash and the Xcode version), the probe built for the device unsigned, the launch probe and SSS's four runs in the simulator. The account has five macOS runners and each `ci.yml` run already used three (`sdl2-macos` twice, `portability` once); `ios` adds one, so a run takes four and every change is checked on iOS. A path filter was not used: a filtered job leaves the gate without a result to wait for.

## Signing and a device

CI has no signing identity, so the device build is proven to compile and link only. To install on a device a person needs:

- an Apple developer account (the paid Apple Developer Program for a profile that lasts a year; a free Apple ID in Xcode gives a 7-day development profile);
- an Apple Development certificate with its private key in the Mac's login keychain (`security find-identity -v -p codesigning` lists it; its name is `QBOOSTER_IOS_IDENTITY`, for example `Apple Development: Name (TEAMID)`), and the team ID it belongs to;
- a development provisioning profile for an App ID matching the bundle ID (`org.qbooster.sss`, or an explicit ID through `--bundle-id`; a wildcard App ID `TEAMID.*` covers any) that lists the device's UDID (Xcode's Devices window or Finder show it); its path is `QBOOSTER_IOS_PROFILE`;
- Developer Mode on the device (iOS 16 and later: Settings, Privacy & Security, Developer Mode).

Then: `scripts/fetch-sss.sh && make && make sss-game`, `QBOOSTER_IOS_IDENTITY='Apple Development: …' QBOOSTER_IOS_PROFILE=~/Downloads/x.mobileprovision scripts/ios-build.sh --sdk iphoneos --name sss build/sss-game/sss.c`, and install with `xcrun devicectl device install app --device UDID build/ios/iphoneos/apps/sss.app`. The signing path of `scripts/ios-build.sh` has not run in CI.

## Consequences

- SSS builds for iOS unchanged; in the simulator its playthrough and tutorial runs give the qb64pe build's milestone logs, checked on every pull request.
- Straight through, the program runs on the main thread, whose stack on a device may be smaller than a desktop's 8 MiB; this has not been measured. Host-driven mode runs the program on a thread with a 64 MiB stack, so once #303 is merged the iOS entry should run host-driven by default, and CI should run the probe and SSS host-driven too.
- The app shows the game in a portrait screen with bars above and below when the device is upright; turning it shows it larger. Locking an app to landscape is not done.
- Touch controls are not part of the native build: ADR-1071 draws them in the browser page and leaves a native layer (SDL touch events) to #72 and #73. On a device the game is played with a game controller (SDL's GameController support, numbered as ADR-1056) or a hardware keyboard. A touch is SDL's mouse, which SSS does not read.
- App icons, an asset catalog and App Store packaging are not made.

## Evidence

- Diagnostic workflow `.github/workflows/diag-ios.yml` and `scripts/diag-ios.sh` on branch `diag/ios-73` (deleted after use), runs 49882511623, 49883577328 and 49900664592.
- `scripts/ios-sdl2.sh`, `scripts/ios-build.sh`, `scripts/ios-sim.sh`, `scripts/ios-run.sh`, `scripts/ios-sim-test.sh`, `scripts/macos-ios-deps.sh`, `scripts/sss-playthrough.sh --ios`, `runtime/backends/sdl2/ios_main.c`, `runtime/tests/ios/`, `.github/workflows/ci.yml` (`ios`).
