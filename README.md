<p align="center"><img src="docs/images/qbooster-logo-512.jpg" alt="QBooster logo" width="256"></p>

[![ci status on main](https://github.com/theraccoonbear/QBooster/actions/workflows/ci.yml/badge.svg?branch=main)](https://github.com/theraccoonbear/QBooster/actions/workflows/ci.yml?query=branch%3Amain) [![nightly status on main](https://github.com/theraccoonbear/QBooster/actions/workflows/nightly.yml/badge.svg?branch=main)](https://github.com/theraccoonbear/QBooster/actions/workflows/nightly.yml?query=branch%3Amain) [![oracle status on main](https://github.com/theraccoonbear/QBooster/actions/workflows/oracle.yml/badge.svg?branch=main)](https://github.com/theraccoonbear/QBooster/actions/workflows/oracle.yml?query=branch%3Amain) [![sanitize status on main](https://github.com/theraccoonbear/QBooster/actions/workflows/sanitize.yml/badge.svg?branch=main)](https://github.com/theraccoonbear/QBooster/actions/workflows/sanitize.yml?query=branch%3Amain) [![sss-determinism status on main](https://github.com/theraccoonbear/QBooster/actions/workflows/sss-determinism.yml/badge.svg?branch=main)](https://github.com/theraccoonbear/QBooster/actions/workflows/sss-determinism.yml?query=branch%3Amain)

**Play SSS in your browser:** https://theraccoonbear.github.io/QBooster/apps/sss/ (main's build of the newest SSS commit whose own CI is green, taken with each merge here and once a day, as GitHub's schedule allows; the gallery's card names the commit: [ADR-1773](docs/adr/1773-the-published-sss-follows-master.md); featured on the gallery at https://theraccoonbear.github.io/QBooster/; each open pull request's preview of the whole site is at `https://theraccoonbear.github.io/QBooster/pr-N/`, linked from the pull request; links made before the gallery, the root with `?args=`, `?wasm=` and the like, still reach SSS: [ADR-1550](docs/adr/1550-browser-gallery-site-layout-and-apps-manifest.md))

**Also on the gallery: Deepcable**, a game written for this project (`apps/deepcable/deepcable.bas`): a survey drone lays cable through cave chambers, collecting ore and avoiding rock and its own cable. Arrow keys or WASD steer, P pauses, M toggles sound, ESC leaves. Built natively with `build/qbooster apps/deepcable/deepcable.bas` (`--seed N` fixes the random numbers); it is also an oracle program whose scripted runs are compared with its qb64pe build ([ADR-1639](docs/adr/1639-deepcable-an-original-game-as-oracle-program-and-gallery-app.md)).

**Third-party games on the gallery: qTrek** (Johann Philipp Strathausen, [strathausen/qtrek.bas](https://github.com/strathausen/qtrek.bas)) **and Mars Rescue** (Kronoman, [alvarogonzalezferrer/Mars-Rescue](https://github.com/alvarogonzalezferrer/Mars-Rescue)), both MIT-licensed: built by qbooster from the commits pinned in `oracle-programs.ref`, with no change to their sources; each page carries the licence text and a credits page ([ADR-1654](docs/adr/1654-qtrek-and-mars-rescue-in-the-browser-gallery.md)).

**And REVOLUTION** (`apps/revolution/REVOLUTI.BAS`), a quiz about the American Revolutionary War with marching Redcoats, `PLAY` music and an INVASION screen, written about 1995 by Don Smith and published under the MIT licence (`apps/revolution/LICENSE`) with two lines added in 2026 that let the march take its time. It is also an oracle program: each step of its animations is compared with its qb64pe build ([ADR-1899](docs/adr/1899-revolution-as-oracle-program-and-gallery-app.md)).

A transpiler from the QB64 (QB64-PE) dialect of BASIC to C99, plus a small C runtime that talks to the host only through a narrow platform interface.

QBooster is the project name, `qbooster` the command-line tool, and `qbrt_` the prefix of runtime symbols (QBooster runtime). The tool name is spelled in one place, `compiler/src/names.h`, for everything the transpiler writes.

## Download

SSS built with qbooster, no GitHub login needed:

- **Browser:** https://theraccoonbear.github.io/QBooster/ (nothing to install).
- **Everything else:** the [`nightly` release](https://github.com/theraccoonbear/QBooster/releases/tag/nightly), the latest fully green build of `main`, replaced by each green run that ran every job, about once a day ([ADR-1506](docs/adr/1506-nightly-public-release-of-the-single-file-downloads.md)). It is not a versioned release. `SHA256SUMS` lists the checksums. A platform is missing from it when the latest run did not build it.

| Platform | Asset | Caveat |
|---|---|---|
| macOS (Apple silicon) | `sss-macos-arm64.zip` | Not notarised: right-click `sss`, **Open**. |
| Linux x86-64, Steam Deck | `sss-linux-x86_64.tar.gz` | Unpack and run `./sss`. |
| Windows | `sss-windows-x86_64.zip` | Not signed; SmartScreen warns. |
| Android | `sss-android.apk` | Signed with a debug key; allow installs from unknown sources. |
| iOS | `sss-ios-unsigned.ipa` | Unsigned: needs sideloading. |
| Nintendo Switch | `sss-switch-native.nro`, or `sss-switch.tar.gz` (in RetroArch) | Needs homebrew. |
| PS Vita | `sss-vita-native.vpk`, or `sss-vita.tar.gz` (in RetroArch) | Needs homebrew. |
| Wii U | `sss-wiiu.tar.gz` (in RetroArch) | Needs homebrew. |

The builds are GPL-3.0 combined works (SSS is GPL-3.0). The release notes name the commits of the source; [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md) lists what else is linked. The builds contain the telemetry address and shared key SSS embeds, which anyone can read.

## Try it

SSS built with qbooster, from CI. Apart from the browser page and the `nightly` release above, every build is a workflow artifact: open [Actions](https://github.com/theraccoonbear/QBooster/actions/workflows/ci.yml), pick a run (a green daily run on `main` for the latest merged code; most push runs leave out these builds, [ADR-1802](docs/adr/1802-a-push-to-main-reuses-the-pull-requests-tests.md)), and download the artifact from the run's **Artifacts** list at the bottom of its summary page. Downloading artifacts needs a GitHub login, and artifacts expire after the repository's retention period, so an older run may have none left. GitHub wraps each artifact in a zip of its own. None of the builds is signed with a developer identity or notarised. Each desktop download is meant to be one executable file, with SDL2 linked in and only the operating system's own libraries needed ([ADR-1462](docs/adr/1462-desktop-builds-of-sss.md)); the Linux and Steam Deck download has HTTP and HTTPS (telemetry and leaderboard) from sockets and a vendored Mbed TLS, with the system's root certificates read at run time and no other library ([ADR-1505](docs/adr/1505-linux-https-with-vendored-mbed-tls.md)); the macOS and Windows downloads have no HTTP yet (no online telemetry or leaderboard). The browser page has HTTP through `fetch` and starts SSS with no arguments, so it shows the first-run data notice and callsign prompt and sends telemetry and scores as the desktop qb64pe build does, once the telemetry server answers with CORS headers ([ADR-1067](docs/adr/1067-browser-storage-and-http.md)); a request that fails leaves the game playable.

| Platform | Where | First launch |
|---|---|---|
| Browser | https://theraccoonbear.github.io/QBooster/ | Nothing to install. |
| macOS (Apple silicon, macOS 11 or later) | artifact `sss-macos`: `sss-macos-arm64.zip` holding the executable `sss` | Unzip to get `sss`. Right-click (Control-click) it → **Open** → **Open**; it starts in a Terminal window. If the dialog has no **Open** button (newer macOS versions), open **System Settings → Privacy & Security**, scroll to the message about `sss` and click **Open Anyway**. Or, in Terminal, `xattr -d com.apple.quarantine sss` and then `./sss`. Settings are kept in `~/.config/sss`. |
| Linux x86-64 and Steam Deck | artifact `sss-linux-x86_64`: `sss-linux-x86_64.tar.gz` holding the executable `sss` ([ADR-1380](docs/adr/1380-steam-deck-tarball-built-in-the-steam-runtime-sdk.md)) | Any x86-64 distribution with glibc 2.29 or later. `tar xzf sss-linux-x86_64.tar.gz`, then `./sss`. On a Steam Deck, add `sss` to Steam as a non-Steam game. Settings are kept in `$XDG_CONFIG_HOME/sss` or `~/.config/sss`. |
| Windows (x86-64) | artifact `sss-windows-x86_64`: `sss-windows-x86_64.zip` holding the executable `sss.exe` | Unzip to get `sss.exe` and run it; Windows SmartScreen may ask to confirm an unsigned program once (More info → Run anyway). It is a console program: it opens a console window beside the game. It imports only Windows' own DLLs (the Universal CRT forwarders `api-ms-win-crt-*`, which Windows 10 has and older versions get from Microsoft's Universal CRT update, and KERNEL32, USER32 and the like), with SDL2, libgcc and winpthreads linked in. CI checks it from an empty directory with a dummy window; what a person sees and hears on a desktop is not checked. ([ADR-1462](docs/adr/1462-desktop-builds-of-sss.md)) |
| Android | artifact `sss-apk`: `sss.apk` | Signed with a debug key. Copy it to the device and open it; Android asks to allow installs from that app (the browser or file manager) once. ([ADR-1072](docs/adr/1072-android-build.md)) |
| iOS | artifact `sss-ios-unsigned-ipa`: `sss-unsigned.ipa` | Unsigned: a sideloading tool signs it with an Apple ID and installs it. ([ADR-1073](docs/adr/1073-ios-app-through-the-sdl2-backend.md)) |
| Nintendo Switch (homebrew), native | artifact `sss-switch-native`: `sss.nro` | Needs a Switch that runs homebrew. Copy `sss.nro` to the SD card's `/switch/` and start it from the homebrew menu. ([ADR-1383](docs/adr/1383-switch-native-sdl2-homebrew-app.md)) |
| Nintendo Switch (homebrew), in RetroArch | artifact `sss-switch`: the SD card's files | Needs a Switch that runs homebrew. Copy the artifact's contents to the root of the SD card (`/switch/sss.nro` and `/switch/sss/`), then start SSS from the homebrew menu in title takeover mode (hold R while starting any installed game), not from the Album. ([ADR-1382](docs/adr/1382-switch-libretro-core-in-retroarch-nro.md)) |
| PS Vita (homebrew) | artifact `sss-vita`: the files for `ux0:` | Needs a Vita that runs homebrew, with `libshacccg.suprx` in place. Install `sss.vpk` with VitaShell, copy `data/sss/` to `ux0:data/sss/`, then load `ux0:data/sss/sss.args` from RetroArch's Load Content. ([ADR-1430](docs/adr/1430-vita-libretro-core-in-retroarch-vpk.md)) |

## Why

The first program it targets is Super-Spaceguy-Shooter (SSS), about 26k lines of QB64-PE BASIC. The goal is to build SSS, unchanged, for targets QB64-PE does not reach: old desktop machines, mobile, the web (Emscripten), libretro and consoles. The only build dependency is a C compiler.

## Status

Milestone 1 is done: console programs (`$CONSOLE:ONLY`) with PRINT, numeric and string expressions, DIM and type suffixes, assignment, IF/ELSEIF/ELSE and FOR/NEXT.

Milestone 2 core is in. It covers:

- `'$INCLUDE`, `$IF`/`$ELSE`/`$LET`, and `_` continuation;
- SUB and FUNCTION with by-reference parameters, CONST, DIM SHARED, the SHARED statement and OPTION _EXPLICIT;
- DO/LOOP, WHILE/WEND, SELECT CASE, GOTO, GOSUB/RETURN and labels, EXIT, _CONTINUE;
- ON ERROR GOTO and RESUME;
- _BYTE, _INTEGER64, _OFFSET and the _UNSIGNED integer types with their suffixes, `_SHL`/`_SHR`;
- arrays: DIM/REDIM [SHARED] (REDIM _PRESERVE, implicit arrays, OPTION BASE, `$DYNAMIC`/`$STATIC`) with up to 8 dimensions, LBOUND/UBOUND, ERASE, array parameters, subscript checking (error 9);
- TYPE ... END TYPE with numeric, STRING, `STRING * n`, nested TYPE and constant-bound array elements; TYPE variables, arrays and parameters; whole-value assignment;
- _MEM: `_MEM(variable)`, `_MEM(array)`, `_MEM(array element)`, `_MEM(offset, bytes)`, `_MEMNEW`, `_MEMIMAGE`, `_MEMGET`, `_MEMPUT`, `_MEMFILL`, `_MEMCOPY`, `_MEMFREE`, `_MEMEXISTS`, with qb64pe's locks and errors 300 to 313 (not for TYPEs, `_FLOAT` or arrays of `STRING * n`: ADR-1015);
- STATIC variables and arrays, and SUB/FUNCTION ... STATIC;
- the string library and numeric functions, RND/RANDOMIZE;
- DATA/READ/RESTORE (into numeric and string variables, array elements and TYPE elements), `STRING * n` variables, arrays and TYPE elements, and the raw sound statements (`_SNDRAW`, `_SNDRATE`, `_SNDRAWLEN`, `_SNDRAWDONE`, headless);
- PRINT USING and PRINT #n, USING;
- sequential, binary and random-access file I/O (GET, PUT, SEEK, LOC; not FIELD, LOCK or ACCESS: ADR-1232), and the process environment.

Output matches qb64pe 4.5.0 byte for byte on the conformance suite. Sixty-seven SSS console tests pass (`conformance/sss-passing.txt`). INPUT and LINE INPUT work in console programs and on the screen, and INPUT$ reads files and the keyboard.

| Milestone | Scope |
|---|---|
| M1 | diff harness against qb64pe; the PRINT path |
| M2 | SSS's console unit tests (`tests/list.txt` in SSS) pass |
| M3 | headless graphics; SSS render scenes match its golden images |
| M4 | SDL2 backend; SSS playable; playthrough milestones match |
| M5 | the program yields at `_DISPLAY`; then Emscripten, libretro, mobile |

## Quick start in the container

With podman or docker installed, nothing else is needed:

```sh
scripts/dev.sh make test                   # builds the dev image on first use (about 190 MB of downloads), then runs the suite
scripts/dev.sh make rt-test
scripts/dev.sh scripts/bless.sh --check    # qb64pe 4.5.0 is in the image
QBOOSTER_DEV_NET=1 scripts/dev.sh scripts/fetch-sss.sh && scripts/dev.sh make sss-test
```

`scripts/dev.sh CMD...` runs any command in the image defined by `tools/container/Containerfile`: Ubuntu 24.04 pinned by digest, with the C library (libm) and compilers at exact versions (`tools/container/pinned-packages.txt`), the gcc CI uses, qb64pe, Xvfb, SDL2 and libcurl headers, git and gh. The worktree is mounted at its own path and the command runs as you, with no network unless `QBOOSTER_DEV_NET=1`, stdin from `/dev/null` unless `QBOOSTER_DEV_STDIN=keep` (for an interactive `scripts/dev.sh bash`), and a time limit (`QBOOSTER_DEV_TIMEOUT`, default 3600 s). The image is rebuilt only when its inputs change. CI's Linux jobs run in the same image. See [ADR-1083](docs/adr/1083-reproducible-container-toolchain.md) and the header of `scripts/dev.sh`.

The container is the reproducible path, not a requirement: the native commands below need only a C compiler (and qb64pe for blessing). The exception is blessing or checking a window case (`' window`, a program that opens a screen): its qb64pe build runs under `xvfb-run`, which the image has, so `scripts/bless.sh` refuses it elsewhere and names the `scripts/dev.sh` command to use ([ADR-1041](docs/adr/1041-window-cases-under-xvfb.md)). `make test` runs window cases natively, with no X server.

## Build and test

```sh
make                      # build/qbooster and build/libqbrt.a
make test                 # scripts/conformance.sh: qbooster -> C -> cc -> run -> diff
make rt-test                # scripts/rt-test.sh: runtime C drivers (runtime/tests) vs blessed output, incl. conformance/pending/
scripts/bless.sh          # regenerate conformance/expected/ (output, and .status where the exit status is not 0) from qb64pe (needs qb64pe)
scripts/bless.sh --check  # re-run qb64pe and diff against conformance/expected/ and conformance/pending/expected/ (changes nothing)
scripts/bless.sh --pending NAME  # bless conformance/pending/NAME.bas
make sss-test             # SSS console tests (M2); fetches SSS at the commit in sss.ref into build/sss
scripts/fetch-qb64pe-tests.sh && scripts/dev.sh make qb64pe-test   # QB64-PE 4.5.0's tests/compile_tests vs qb64pe's output
                          # (ratchet: conformance/qb64pe-tests-passing.txt; ADR-1374); the first run makes qb64pe's
                          # output in build/qb64pe-tests/expected, about 7 minutes at 8 compiles at once
make sss-audio-test       # SSS's musrender and voicerender: WAVs vs the qb64pe builds' sums (M4)
scripts/dev.sh scripts/sss-audio-oracle.sh --bless   # re-record those sums from the qb64pe builds
make oracle-test          # the oracle programs of oracle-programs.ref (INI-Manager, qtrek, Mars-Rescue; the last two as instrumented copies compared frame by frame, ADR-1629) Deepcable (apps/deepcable, ADR-1639) and Hoverlob (apps/artillery, ADR-1638), games built unmodified with scripted runs compared frame by frame, and REVOLUTION (apps/revolution, ADR-1899), an instrumented copy, vs their qb64pe builds (ratchet: conformance/oracle-passing.txt)
scripts/dev.sh scripts/oracle-programs.sh --bless   # re-record their transcripts from the qb64pe builds
make sss-determinism      # SSS's playthrough flat out vs --realtime with the qbooster build (M4; about 4 minutes)
make sss-game             # SSS's game and imgdiff built with qbooster (build/sss-game/); --version/--help vs the qb64pe build
make sss-render           # SSS's render scenes vs its goldens, by SSS's tests/render/run.sh (M3; ratchet: conformance/sss-render-passing.txt)
make sss-playthrough      # SSS's playthrough and tutorial runs; milestone logs vs the qb64pe build's (M4)
scripts/dev.sh make sss-bench   # SSS's frame-time bench: qbooster build vs the qb64pe builds (M4; a measurement; ADR-1060)
scripts/dev.sh scripts/sss-game-oracle.sh --bless    # re-record conformance/sss-game/ from the qb64pe build under Xvfb
make WERROR=1             # warnings as errors (CI)
make HTTP=curl            # also build/libqbrt-curl.a: HTTP through libcurl (needs its headers; ADR-1059); the default on macOS, with the SDK's libcurl (ADR-1509)
make HTTP=winhttp         # Windows (MinGW-w64): build/libqbrt-winhttp.a, HTTP through WinHTTP; the default there (ADR-1509)
make HTTP=none            # programs without HTTP (the default for every TARGET but native); HTTP=mbedtls (HTTP and HTTPS over the vendored Mbed TLS) is the default on native Linux (ADR-1505) and in the Android APK (scripts/android-build.sh --http mbedtls, ADR-1520) and the iOS app (the chain judged by Security.framework, ADR-1521)
scripts/dev.sh scripts/sss-http-test.sh  # SSS's http_queue_test against its mock server, and the curl_qb64 probes (plain and HTTPS) vs qb64pe; argument curl for the libcurl backend
scripts/dev.sh scripts/http-backend-test.sh  # the HTTP backends against each other: libcurl's and Mbed TLS's must print the same for every case
```

Translating a program by hand:

```sh
build/qbooster prog.bas -o prog.c
cc $(make -s print-cflags) -Iruntime/core prog.c $(make -s print-libs) -o prog
```

A program whose SUBs and FUNCTIONs come to more than 256 KiB of C (SSS is about 3.5 MB) is split ([ADR-1309](docs/adr/1309-split-programs.md)): `prog.c` then includes `prog.0.c`, `prog.1.c`, ... and each of those, with `prog.h`, is also a translation unit of its own. The command above still builds it, as one unit; `scripts/cc-program.sh` compiles the parts in parallel and links them (`qbooster --split-size BYTES` sets the part size, 0 writes one file):

```sh
scripts/cc-program.sh prog prog.c cc $(make -s print-cflags) -Iruntime/core -- $(make -s print-libs)
```

`make -s print-libs` is `build/libqbrt-mbedtls.a -lpthread -lm` on native Linux (POSIX threads for host-driven mode, below, and for HTTP): the runtime with HTTP and HTTPS over sockets and the vendored Mbed TLS (`third_party/mbedtls`), so SSS's `curl_qb64` works as in qb64pe's build with no library beyond the C library's. It reads the system's root certificates at run time (`SSL_CERT_FILE` and `SSL_CERT_DIR` first, then the paths Go reads on Linux), speaks HTTP/1.1 and ignores proxy variables; a program that makes no HTTP call links none of it ([ADR-1505](docs/adr/1505-linux-https-with-vendored-mbed-tls.md)). On macOS and Windows HTTP is on by default too, through the OS's own libcurl (`/usr/lib/libcurl.4.dylib`) or WinHTTP ([ADR-1509](docs/adr/1509-http-on-by-default-where-the-os-has-a-backend.md)). Elsewhere, and with `make HTTP=none`, it is `build/libqbrt.a -lpthread -lm`, the runtime has no HTTP, and `curl_qb64` reports no network, so telemetry and the leaderboard stay off. With `make HTTP=curl` it is `build/libqbrt-curl.a`, libcurl, `-lpthread` and `-lm`, and `curl_qb64` behaves as in qb64pe's build ([ADR-1059](docs/adr/1059-http-through-platform-and-optional-libcurl.md)). With `BACKEND=sdl2` it adds `-lSDL2`.

`qbooster --qbasic-sound` is for old programs that pace their animations by `SOUND` beside music in the background: after `PLAY "MB"`, `SOUND` and `PLAY` hold the program up while the queue is full, as measured with a DOS build. Without the flag they return at once, as in qb64pe; the sound is the same either way ([ADR-1914](docs/adr/1914-qbasic-sound-a-queue-of-limited-size-on-request.md)).

Host-driven execution ([ADR-1062](docs/adr/1062-host-driven-execution.md)): a program runs straight through by default. With `QBRT_EXEC=host` in its environment it runs on a program thread of its own (64 MiB stack) that a host loop steps: the program yields to the host at `_DISPLAY`, at its waits (`_DELAY`, `_LIMIT`, `SLEEP`, the END prompt) and, once the poll budget (`QBRT_POLL_BUDGET_NS`, default one 60 Hz frame; 0 yields at every one) has passed since its last yield, when it reads `TIMER`, keys, devices, the mouse, `_EXIT`, `_SNDRAWLEN` or HTTP. Output and exit status are the same in both modes; the generated C is the same too. `qbooster --watchdog` adds a budget check on every loop back-edge (DO, WHILE, FOR, backward GOTO), so a loop that reads nothing still yields; without it the C has none. The host entry that libretro, the browser and mobile will use is in `runtime/platform.h` section 9. With the sdl2 backend, host-driven, every SDL call (the window, its events and presentation, the audio device, controllers) is made on the host thread, as macOS and the mobile platforms require, and the program sees the same as straight through ([ADR-1222](docs/adr/1222-sdl2-work-on-the-host-thread.md)).

```sh
make test EXEC=host                       # every case host-driven (make rt-test, sss-test, sss-render... too)
QBRT_POLL_BUDGET_NS=0 make test EXEC=host WATCHDOG=1   # yield at every poll point, with back-edge checks
scripts/host-test.sh [--sanitize thread]  # the handshake: the steps a host sees, for each kind of yield and end
```

With a window (the SDL2 backend; SDL2's development files are in the dev image, [ADR-1054](docs/adr/1054-sdl2-backend-as-a-window-over-the-headless-backend.md)):

```sh
make BACKEND=sdl2                                        # build/libqbrt.a with the sdl2 backend; links -lSDL2
SDL_VIDEODRIVER=dummy SDL_AUDIODRIVER=dummy make BACKEND=sdl2 test   # the suite with no display, as CI runs it
scripts/dev.sh scripts/sdl2-audio-test.sh                # what SDL's disk audio driver played vs the WAV capture
```

The window opens at the first frame, scales as qb64pe's does (`$RESIZE:STRETCH`, `_FULLSCREEN`), reports its user's resizes to `_RESIZE`, and closing it ends the program unless it polls `_EXIT`. `_KEYDOWN`, `_KEYHIT`, `INKEY$` and the mouse functions read SDL key and mouse events, with the codes and messages qb64pe gives on Linux, the keypad and Alt+Enter included ([ADR-1055](docs/adr/1055-keyboard-from-platform-key-events.md)); game controllers come from SDL's joystick API, numbered as qb64pe numbers them on Linux (ADR-1056); the mouse also reaches `_DEVICEINPUT` as device 2. `_SNDRAW` plays on SDL's default audio device, at its rate (ADR-1057); `QBRT_AUDIO_DRAIN=never` keeps the silent, accumulating queue the tests use, and `QBRT_AUDIO_LOG=1` writes the queue length range once a second to stderr. `QBRT_WINDOW_ENLARGE=0` opens a `$RESIZE:STRETCH` window at the screen's own size, as qb64pe does, not at a multiple of it. `QBRT_WINDOW_REQUIRED=1` and `QBRT_AUDIO_REQUIRED=1` turn a window or audio device that cannot open into an error instead of a run without one.

Playing SSS in a window, on a host that has SDL2's runtime library (`libSDL2-2.0.so.0`) and a display but not its development files:

```sh
make sss-play                       # build SSS's game with BACKEND=sdl2 in the dev container, then run it here
scripts/sss-play.sh ARGS...         # the same, with SSS's own arguments instead of the default --no-telem
scripts/sss-play.sh --check         # build, check ldd, and run 180 frames under SDL's dummy drivers; no window
```

As a libretro core ([ADR-1069](docs/adr/1069-libretro-core-over-the-headless-backend.md)): one program per core, built host-driven on the libretro backend (the headless backend with a core over it; `libretro.h` is vendored, nothing else is needed):

```sh
scripts/libretro-core.sh prog.bas          # build/libretro/cores/prog_libretro.so (runtime: make BACKEND=libretro BUILD=build/libretro)
make sss-game && scripts/libretro-core.sh --name sss build/sss-game/sss.c   # SSS: build/libretro/cores/sss_libretro.so
retroarch -L build/libretro/cores/sss_libretro.so build/sss/sss.bas        # content: any file in the program's directory
make libretro-test                         # a core in the test frontend against the headless backend
scripts/libretro-test.sh --sss             # and SSS's render scenes through the core (CI's libretro job)
scripts/sss-playthrough.sh --libretro      # SSS's playthrough and tutorial runs through the core (CI's libretro job)
```

`retro_run` steps the program to its next `_DISPLAY` and shows that frame (XRGB8888, the screen's size; a SCREEN change changes the geometry), plays 800 of the queued 48000 Hz audio frames, and takes the RetroPad as an Xbox 360 pad (A, B, X, Y = RetroPad B, A, Y, X; d-pad on axes 7 and 8, as SSS expects), keys from the keyboard callback and the pointer and mouse buttons as the mouse. A content file ending in `.args` holds the program's arguments, one per line; `_STARTDIR$` is the frontend's save directory plus `/NAME/`. END, SYSTEM or an error closes the content.

On the Nintendo Switch ([ADR-1382](docs/adr/1382-switch-libretro-core-in-retroarch-nro.md)): the same core, built with devkitA64 in devkitPro's `devkitpro/devkita64` image (pinned by digest in `tools/switch/devkita64.ref`, used unchanged) as a static library and linked into RetroArch v1.22.2 (pinned in `tools/switch/retroarch.ref`) as a homebrew `.nro`. No emulator runs it; a person checks it on a Switch that runs homebrew:

```sh
make sss-game && scripts/fetch-retroarch.sh   # SSS's C in build/sss-game/sss.c; RetroArch in build/retroarch
QBOOSTER_DEV_TARGET=switch scripts/dev.sh scripts/switch-nro.sh --name sss --title "Super Spaceguy Shooter" \
    --sd --data build/sss-game/root/assets --arg --no-telem build/sss-game/sss.c
# build/switch/sss.nro; build/switch/sss/sd/ holds switch/sss.nro and switch/sss/ (assets/, sss.args) for the SD card
```

As a native Switch homebrew app ([ADR-1383](docs/adr/1383-switch-native-sdl2-homebrew-app.md)): the sdl2 backend over devkitPro's `switch-sdl2` in the same image (`make TARGET=switch BACKEND=sdl2`), host-driven, full screen with the screen's aspect kept; each attached controller (Joy-Con pair, single sideways Joy-Con, handheld, Pro Controller) is reported as an Xbox 360 pad by button position (B, A, Y, X = buttons 1 to 4, Minus and Plus 7 and 8, ZL and ZR the triggers, the d-pad axes 7 and 8); in handheld mode the touch controls appear once the screen is touched. Data files go into the `.nro`'s RomFS (the program's directory); `_STARTDIR$`, where the program keeps its files, is `sdmc:/switch/NAME/` on the SD card:

```sh
make sss-game                                 # SSS's C in build/sss-game/sss.c
QBOOSTER_DEV_TARGET=switch scripts/dev.sh scripts/switch-app.sh --name sss --title "Super Spaceguy Shooter" \
    --version "$(cat build/sss/VERSION)" --romfs build/sss-game/root/assets --arg --no-telem build/sss-game/sss.c
# build/switch-sdl2/sss.nro: copy it to the SD card's /switch/ and start it from the homebrew menu
```

Both `.nro` files link devkitPro's newlib, whose libm differs from glibc's in the last bit of some results. `make TARGET=switch-linux` builds the runtime and programs with the same compiler, flags and newlib as static aarch64 Linux executables, which run on an aarch64 Linux host or under qemu-aarch64 through binfmt_misc, so the conformance cases and SSS's game run against the Switch's libm and printf off the device ([ADR-1414](docs/adr/1414-switch-newlib-checked-off-the-device.md)):

```sh
QBOOSTER_DEV_TARGET=switch scripts/dev.sh make TARGET=switch-linux test
QBOOSTER_DEV_TARGET=switch scripts/dev.sh make TARGET=switch-linux sss-game sss-render sss-playthrough
```

On the PS Vita ([ADR-1430](docs/adr/1430-vita-libretro-core-in-retroarch-vpk.md)): the same core, built with vitasdk's GCC in its `vitasdk/vitasdk` image (pinned by digest in `tools/vita/vitasdk.ref`, used unchanged) as a static library and linked into the same RetroArch as a `.vpk`. No emulator runs it; a person checks it on a Vita that runs homebrew. Off the device, `make TARGET=vita-linux test` runs every conformance case built with vitasdk's compiler, flags and newlib as a static 32-bit ARM Linux executable under qemu-arm:

```sh
make sss-game && scripts/fetch-retroarch.sh
QBOOSTER_DEV_TARGET=vita scripts/dev.sh scripts/vita-vpk.sh --title-id QBSS00001 --name sss \
    --title "Super Spaceguy Shooter" --ux0 --data build/sss-game/root/assets --arg --no-telem build/sss-game/sss.c
# build/vita/sss.vpk; build/vita/sss/ux0/ holds sss.vpk and data/sss/ (assets/, sss.args)
scripts/fetch-qemu.sh   # build/qemu/qemu-arm, from the image pinned in tools/vita/qemu.ref
QBOOSTER_DEV_TARGET=vita scripts/dev.sh make TARGET=vita-linux test
```

As a native Vita app ([ADR-1442](docs/adr/1442-vita-native-sdl2-vpk.md)): the sdl2 backend over vitasdk's SDL2 2.32.8 linked statically (`make TARGET=vita BACKEND=sdl2`, no `-fPIC`), host-driven through the entry the Switch app shares (`runtime/backends/sdl2/native_main.c`), as one `.vpk` with the data in the app's `app0:/`, the files in `ux0:data/NAME/`, the Vita's pad reported as an Xbox 360 pad and the front touch screen as the mouse. `scripts/vita-app.sh` runs the float guard of ADR-1430 on the program and the runtime and refuses a fused multiply-add anywhere in the linked program. Like the RetroArch build it needs `libshacccg.suprx` on the console (vitaGL's shader compiler), and no emulator runs it; the hand check is on #442:

```sh
make sss-game
QBOOSTER_DEV_TARGET=vita scripts/dev.sh scripts/vita-app.sh --title-id QBSS00002 --name sss \
    --title "Super Spaceguy Shooter" --data build/sss-game/root/assets --arg --no-telem build/sss-game/sss.c
# build/vita-sdl2/sss.vpk: one installable file (install it with VitaShell)
```

For the Wii U ([ADR-1431](docs/adr/1431-wiiu-big-endian-newlib-under-qemu-ppc.md)), first the check off the device: `make TARGET=wiiu-linux` builds the runtime with devkitPPC, the Wii U's flags and its newlib in devkitPro's `devkitpro/devkitppc` image (pinned in `tools/wiiu/devkitppc.ref`), and programs as static big-endian 32-bit PowerPC Linux executables that run under the qemu-ppc pinned in `tools/wiiu/qemu-ppc.ref`. The bytes of numbers that a program sees through files and `_MEM` are qb64pe's little-endian ones on every host.

```sh
scripts/fetch-qemu.sh tools/wiiu/qemu-ppc.ref                        # build/qemu/qemu-ppc
QBOOSTER_DEV_TARGET=wiiu scripts/dev.sh make TARGET=wiiu-linux test   # every case big-endian under qemu-ppc
QBOOSTER_DEV_TARGET=wiiu scripts/dev.sh make TARGET=wiiu-linux sss-render   # SSS's game the same way (also sss-playthrough)
```

On the Wii U itself: the libretro core, built with devkitPPC in the same image (`make TARGET=wiiu`) and linked into RetroArch v1.22.2's Wii U port (pinned in `tools/switch/retroarch.ref`) as a homebrew `.rpx`, and as an `.elf` for the Homebrew Launcher. No emulator runs it; a person checks it on a Wii U that runs homebrew (#431):

```sh
make sss-game && scripts/fetch-retroarch.sh
QBOOSTER_DEV_TARGET=wiiu scripts/dev.sh scripts/wiiu-rpx.sh --name sss --sd \
    --data build/sss-game/root/assets --arg --no-telem build/sss-game/sss.c
# build/wiiu/sss.rpx and sss.elf; build/wiiu/sss/sd/wiiu/apps/sss/ holds both, assets/ and sss.args for the SD card
```

`scripts/sss-play.sh` builds through `scripts/sss-game.sh` into `build/sss-play/` (leaving the harnesses' `build/sss-game/` alone) and runs the game from `build/sss-play/root`, the tree of links to the SSS checkout from which its files load. Close the window to quit.

WebAssembly (Emscripten, [ADR-1064](docs/adr/1064-emscripten-target.md)): `make TARGET=wasm` builds the runtime with `emcc` for wasm32 and the programs run under node, console through stdout and stdin, files on the host's filesystem (`NODERAWFS`), graphics headless. Emscripten 7.0.5 and node 26.15.0 are in the `emscripten` stage of the dev image, never on the host. The build is host-driven (`QBRT_EXEC=host` is the default there) with one of two mechanisms, chosen at build time: `WASM=jspi` (the default; JavaScript Promise Integration) or `WASM=asyncify`, where qbooster writes the exact `ASYNCIFY_ONLY` list (`qbooster --asyncify-list FILE`) and `scripts/asyncify-link.sh` links with it.

```sh
QBOOSTER_DEV_TARGET=emscripten scripts/dev.sh make TARGET=wasm test               # JSPI build, every case under node
QBOOSTER_DEV_TARGET=emscripten scripts/dev.sh make TARGET=wasm WASM=asyncify test # Asyncify build
QBOOSTER_DEV_TARGET=emscripten scripts/dev.sh scripts/asyncify-check.sh           # qbooster's lists against Binaryen's analysis
QBOOSTER_DEV_TARGET=emscripten scripts/dev.sh make TARGET=wasm sss-render         # SSS's game built with emcc: render scenes under node
QBOOSTER_DEV_TARGET=emscripten scripts/dev.sh make TARGET=wasm sss-playthrough    # and its scripted runs (ADR-1065)
```

In a web page ([ADR-1066](docs/adr/1066-browser-page.md)): `make TARGET=wasm BACKEND=browser` builds the runtime for a page, and `scripts/web-build.sh FILE.bas OUT` makes a directory of static files (relative URLs only, no server headers needed) holding both builds; the page loads the JSPI build where the browser has `WebAssembly.Suspending` and the Asyncify build elsewhere (`?wasm=asyncify` forces it). The program starts on the first click or key, draws on a canvas scaled to the page (by a whole number; two buttons, which Shift+F6 reaches, make it fill the window or the screen, [ADR-1959](docs/adr/1959-display-size-of-web-pages.md)), tells a program with `$RESIZE:ON` the size that the page has room for ([ADR-1701](docs/adr/1701-resize-events-and-the-browser-grid.md)), takes keys by their physical position (`KeyboardEvent.code`, giving the codes of a US pc105 keyboard as the other backends do), the mouse, gamepads (a standard-mapped pad numbered as the native build numbers an Xbox 360 pad, [ADR-1498](docs/adr/1498-browser-gamepads-native-numbering-and-state.md)), and plays through Web Audio. Files under the program's `$HOME` (`/home/web_user`, where SSS keeps its settings), beside the program when the build packages nothing there, and under each `web-build.sh --persist DIR` are kept across visits in the browser's IndexedDB, and `curl_qb64` makes its requests with `fetch`, which reaches another origin only where its server allows CORS ([ADR-1067](docs/adr/1067-browser-storage-and-http.md)). While the page is hidden (tab switched, app left, page closing) the empty file `/tmp/qbrt_hidden` exists in the program's file system and the program keeps running on timers; a program that polls `_FILEEXISTS("/tmp/qbrt_hidden")` can save its data then, and the same code runs under stock qb64pe, where the file never exists ([ADR-1511](docs/adr/1511-browser-page-hidden-sentinel-file.md)). On a phone or a tablet a program is typed to through the device's own keyboard, with a bar of the keys it lacks (Esc, Ctrl, the arrows, F1 to F12; [ADR-1779](docs/adr/1779-phone-keyboard-in-the-browser-page.md)); a page built with `--touch '"pad"'` has touch controls beside the game instead (a stick, A, B, X, Y, Back, Start), one more gamepad, the Xbox 360 pad SSS knows ([ADR-1071](docs/adr/1071-touch-controls-as-a-virtual-xpad.md)), or keys of its own ([ADR-1668](docs/adr/1668-touch-keys-for-keyboard-only-gallery-games.md)). A touch on the screen is the left mouse button; `?touch=1` or `?touch=0` forces the controls on or off. SSS in the browser (another repository's CI builds the page for any SSS commit with the reusable workflow `.github/workflows/sss-web.yml`, pinned to a QBooster commit SHA: [ADR-1518](docs/adr/1518-reusable-workflow-sss-browser-page.md)):

```sh
make sss-web     # builds build/web in the emscripten stage, then serves it on http://127.0.0.1:8066/
QBOOSTER_DEV_TARGET=emscripten scripts/dev.sh make TARGET=wasm web-test   # input cases, kept files, HTTP and SSS in headless Chrome
QBOOSTER_DEV_TARGET=emscripten scripts/dev.sh make TARGET=wasm web-kit        # build/web-kit, for compiling in a page
QBOOSTER_DEV_TARGET=emscripten scripts/dev.sh make TARGET=wasm web-kit-test   # the kit against what emcc makes
scripts/web-run.sh   # a page that compiles and runs BASIC by itself: builds build/web-run-pages/page, serves it on http://127.0.0.1:8067/
QBOOSTER_DEV_TARGET=emscripten scripts/dev.sh make TARGET=wasm web-run-test   # that page in headless Chrome, after scripts/fetch-web-clang.sh
scripts/fetch-web-llvm.sh   # our own Clang and LLD for these pages, from the published IDE; scripts/web-llvm.sh builds them, in CI only
scripts/web-ide.sh   # the QB64-PE IDE as a page whose Run builds in the browser: builds build/web-ide, serves it on http://127.0.0.1:8068/
QBOOSTER_DEV_TARGET=emscripten scripts/dev.sh make TARGET=wasm web-ide-test   # that page in headless Chrome, after scripts/fetch-web-llvm.sh
QBOOSTER_DEV_TARGET=emscripten scripts/dev.sh scripts/web-firefox-test.sh --page build/web-apps/ide   # some of it in Firefox, after scripts/fetch-firefox.sh, fetch-firefox-libs.sh and web-ide-publish.sh
```

The kit is the part of compiling QBooster's C inside a page that is built ahead of time: the libraries, headers, JavaScript and link arguments that a Clang and LLD in the page need ([ADR-1728](docs/adr/1728-clang-in-the-page-toolchain-and-kit.md)). `scripts/web-run.sh` puts it in a page with an interim Clang, fetched by checksum, or with `--compiler own` with our own build, which is that of the IDE's page: type a program, press Run, and it is compiled in the browser and runs in a sandboxed frame. It needs a browser with JSPI. `INPUT` works there on a program's screen and in a `$CONSOLE:ONLY` program, where the line is typed behind the program's text. A procedure of thousands of lines, or as much code outside procedures, is compiled a second time, because browsers allow a function 50,000 locals; with the interim Clang that can take longer than the page's limit of 120 seconds, and shorter procedures avoid it ([ADR-1731](docs/adr/1731-compiling-and-running-basic-in-the-page.md)). The page is for local use; our own Clang and the kit are published only as a part of the browser IDE.

`scripts/web-ide.sh` compiles the IDE of the pinned QB64-PE install with QBooster into such a page: open it in Chrome or Edge, click, type a program, press F5 ([ADR-1711](docs/adr/1711-browser-ide-shell-backend-and-build-time-insertions.md)). The Pages site has it at [apps/ide/](https://theraccoonbear.github.io/QBooster/apps/ide/), under the conditions of [ADR-1767](docs/adr/1767-the-browser-ide-on-github-pages.md): with its notices, without the help files, and nowhere else. `build/web-ide` also has QB64-PE's source, the C made from it and logs, **which may not be committed, uploaded or published**. Copy, cut and paste in the editor use the system's clipboard ([ADR-1709](docs/adr/1709-clipboard.md)). Open and Save are the IDE's own dialogs, on files in the browser: a page answers the system's file dialogs as cancelled (ADR-1710). Two buttons beside the IDE open a file of the device and download the program on the screen ([ADR-1916](docs/adr/1916-files-of-the-device-in-the-browser-ide.md)). After a reload or a crash of the page the IDE offers the text that was not saved ([ADR-1762](docs/adr/1762-unsaved-text-of-the-browser-ide.md)); `$DEBUG` does not work.

wasm32 has none of the numeric host properties of ADR-1036 (its `long double` is a 128-bit software type, its libm is musl, and the sign of an invalid operation's NaN is not specified), so those `requires` cases are skipped there.

Android ([ADR-1072](docs/adr/1072-android-build.md)): `scripts/android-build.sh` builds an APK of one program for arm64-v8a and x86_64 with the sdl2 backend, host-driven under SDL2's `SDLActivity`, in the dev image's `android` stage (pinned NDK r29, build-tools 37.0.0, android-36 and SDL2 2.32.10; no Gradle). The app is landscape and full screen, with on-screen touch controls (a stick, A, B, X, Y, Back and Start, reported as an Xbox 360 pad as in the browser build; ADR-1071) beside the game; a gamepad or keyboard works too:

```sh
QBOOSTER_DEV_TARGET=android scripts/dev.sh scripts/android-build.sh prog.bas     # build/android/prog.apk
QBOOSTER_DEV_TARGET=android scripts/dev.sh scripts/android-build.sh --name sss build/sss-game/sss.c   # SSS, after make sss-game
adb install -r build/android/sss.apk                                               # on a device with USB debugging
QBOOSTER_DEV_TARGET=android-emu QBOOSTER_DEV_KVM=1 scripts/dev.sh scripts/android-emu-test.sh --sss   # cases, touch controls and SSS's playthrough in the emulator
```

Linux x86-64 and Steam Deck ([ADR-1380](docs/adr/1380-steam-deck-tarball-built-in-the-steam-runtime-sdk.md), [ADR-1462](docs/adr/1462-desktop-builds-of-sss.md)): one executable for x86_64 Linux and SteamOS, built entirely in Valve's Steam Runtime 3 (sniper) SDK image (pinned by digest, `QBOOSTER_DEV_TARGET=steamrt`), with SDL2 2.32.10 from its release source linked statically; it needs only glibc 2.29 or newer. Added to Steam as a non-Steam game, it runs in Game Mode full screen at the Deck's 1280x800, with the controls through Steam Input as an Xbox 360 pad:

```sh
scripts/fetch-sss.sh && scripts/steamdeck-sdl2.sh --fetch            # on the host, with network
QBOOSTER_DEV_TARGET=steamrt scripts/dev.sh scripts/steamdeck-sdl2.sh  # build/steamdeck/sdl2 (static)
DECK="env BACKEND=sdl2 SDL2_CONFIG=$PWD/build/steamdeck/sdl2/bin/sdl2-config"
QBOOSTER_DEV_TARGET=steamrt scripts/dev.sh $DECK make sss-game
QBOOSTER_DEV_TARGET=steamrt scripts/dev.sh scripts/steamdeck-pack.sh --name sss build/sss-game/sss
#   build/steamdeck/dist/sss, and build/steamdeck/sss-linux-x86_64.tar.gz holding only it
```

iOS ([ADR-1073](docs/adr/1073-ios-app-through-the-sdl2-backend.md); macOS with Xcode): the sdl2 backend in an app, host-driven, with SDL2 2.32.10 built from its pinned release and the touch controls of ADR-1071. The app's `Documents` folder is the program's start directory (`_STARTDIR$`), and the bundle is its current directory.

```sh
make && make sss-game                                   # build/qbooster, and SSS's C in build/sss-game/sss.c
scripts/ios-build.sh --name sss build/sss-game/sss.c    # build/ios/iphonesimulator/apps/sss.app (SDL2 by scripts/ios-sdl2.sh)
QBOOSTER_IOS_DEVICE=$(scripts/ios-sim.sh boot | tail -n 1) scripts/sss-playthrough.sh --ios   # SSS's runs in the simulator
scripts/ios-build.sh --sdk iphoneos --name sss build/sss-game/sss.c   # device build; signed with QBOOSTER_IOS_IDENTITY and QBOOSTER_IOS_PROFILE
scripts/ios-build.sh --sdk iphoneos --name sss --ipa sss.ipa build/sss-game/sss.c   # also an unsigned .ipa, for a sideloading tool
```

A device install needs either a paid Apple developer account (certificate and provisioning profile) or a free Apple ID through a sideloading tool such as iloader, which signs the unsigned .ipa that CI uploads as `sss-ios-unsigned-ipa`; ADR-1073 gives both routes.

CI (`.github/workflows/`): a push to `main` leaves out the jobs that have passed with the same files on the pull request, and a daily run repeats every job when `main` has changed ([ADR-1802](docs/adr/1802-a-push-to-main-reuses-the-pull-requests-tests.md)). A draft pull request gets a short run by its changed paths, one that is ready for review gets every job, and only a run with every job counts for a merge ([ADR-1870](docs/adr/1870-short-runs-for-drafts-every-job-before-a-merge.md)). `ci.yml` builds with warnings as errors, runs `make test`, `make rt-test`, the SSS tests (gated by the ratchet in `conformance/sss-passing.txt`, SSS pinned by `sss.ref`), in a `qb64pe-tests` job QB64-PE 4.5.0's own `tests/compile_tests` (fetched at the commit and checksum in `qb64pe-tests.ref`, nothing of them committed; qb64pe's output kept in the Actions cache; gated by `conformance/qb64pe-tests-passing.txt`; [ADR-1374](docs/adr/1374-qb64pe-compile-tests-as-a-ratchet.md)) and the SSS audio oracle (`make sss-audio-test`: the WAVs of SSS's `musrender` and `voicerender` built with qbooster against SHA-256 sums recorded from the qb64pe builds in `conformance/sss-audio/expected.txt`), in an `oracle-programs` job the oracle programs besides SSS (`make oracle-test`: INI-Manager, pinned by `oracle-programs.ref`, built with qbooster against the transcripts of its qb64pe build, gated by `conformance/oracle-passing.txt`; [ADR-1345](docs/adr/1345-further-oracle-programs.md)), builds `make HTTP=curl` and `make HTTP=mbedtls` and runs `scripts/sss-http-test.sh` for the Mbed TLS backend (the default on Linux) and for the libcurl one, then `scripts/http-backend-test.sh` (SSS's `http_queue_test` against its mock server on 127.0.0.1, the plain and HTTPS `curl_qb64` probes against qb64pe's output, and every case of the two backends against each other; Linux x86-64 only; ADR-1059, ADR-1465, ADR-1505), builds with `BACKEND=sdl2` and runs `make test`, `make rt-test` and the SSS tests under SDL's dummy drivers, `scripts/sdl2-audio-test.sh` under its disk audio driver (ADR-1057) and the conformance cases under Xvfb (ADR-1054), then key and mouse cases typed into the SDL2 window with XTest (ADR-1055), in a parallel `sss-game` job SSS's game built with qbooster (`make sss-game`, `make sss-render` gated by `conformance/sss-render-passing.txt`, `make sss-playthrough`; [ADR-1049](docs/adr/1049-sss-game-render-and-playthrough-harnesses.md)), in a `libretro` job the libretro backend (`scripts/libretro-test.sh --sss`: the probe and SSS's render scenes as cores in the test frontend against the headless build; `scripts/sss-playthrough.sh --libretro`: SSS's playthrough and tutorial runs through the core against the qb64pe build's milestone records; ADR-1069), and runs every case, `make libretro-test`, the three SSS game targets and the SSS audio oracle on Linux arm64 (ADR-1065), in a `windows` job (cases, script tests and SSS in three parts) the same suites as the portability jobs on Windows x86-64 with MinGW-w64 gcc in MSYS2 ([ADR-1344](docs/adr/1344-windows-build-with-mingw-w64-gcc.md)), the SSS part also SSS as one `sss.exe` with SDL2 built from source and linked statically (`scripts/windows-sss.sh`), checked by `scripts/single-binary-check.sh --os windows` and uploaded as the artifact `sss-windows-x86_64` ([ADR-1462](docs/adr/1462-desktop-builds-of-sss.md)), in an `sdl2-macos` job (straight through and host-driven) the sdl2 backend on macOS with SDL2 from Homebrew: `make test`, `make rt-test` and the SSS game targets under SDL's dummy drivers and the window cases with Cocoa windows ([ADR-1304](docs/adr/1304-sdl2-backend-on-macos.md)), the straight one also SSS as one executable with SDL2 built from source and linked statically (`scripts/macos-sss.sh`), checked by `scripts/single-binary-check.sh` (one file, only the system's libraries, runs from an empty directory) and uploaded as the artifact `sss-macos` ([ADR-1462](docs/adr/1462-desktop-builds-of-sss.md)), in a `macos` job the headless build's `make test` and `make libretro-test` on macOS, in an `ios` job (on a pull request only when it changes a path `scripts/ci-ios-paths.sh` lists, always on `train/*`; ADR-1307 addendum) the iOS build: SDL2 for the simulator and device SDKs, the launch probe and SSS's playthrough and tutorial runs as an app in the iOS Simulator against the qb64pe build's milestone records, and SSS's device build as an unsigned .ipa artifact (`sss-ios-unsigned-ipa`) for a sideloading tool to sign (ADR-1073), in an `android` job SSS built as an APK (`scripts/android-build.sh`) and, in the Android emulator with KVM, conformance cases against their blessed output, the touch controls through adb taps and SSS's playthrough against the qb64pe milestone log (`scripts/android-emu-test.sh --sss`, [ADR-1072](docs/adr/1072-android-build.md)), in a `switch` job SSS's libretro core built with devkitA64 in devkitPro's image pinned by digest and linked into the pinned RetroArch as `sss.nro`, uploaded with its SD card files as the artifact `sss-switch` (built, not run: no emulator; [ADR-1382](docs/adr/1382-switch-libretro-core-in-retroarch-nro.md)), and the same C built as a native homebrew app through the sdl2 backend (`scripts/switch-app.sh`), uploaded as the artifact `sss-switch-native` (built, not run; [ADR-1383](docs/adr/1383-switch-native-sdl2-homebrew-app.md)), in a `switch-newlib` job on an arm64 runner `make TARGET=switch-linux test` and SSS's game targets against the Switch's newlib libm and printf, natively in the same image's arm64 variant, whose newlib archives `tools/switch/newlib.sha256` pins for both jobs ([ADR-1414](docs/adr/1414-switch-newlib-checked-off-the-device.md)), in a `steamdeck` job, in the Steam Runtime SDK image, the sdl2 build's `make test`, SSS's render scenes and the Linux and Steam Deck download, one executable with SDL2 linked statically, checked by `scripts/single-binary-check.sh --os linux` (artifact `sss-linux-x86_64`, ADR-1462), which then runs SSS's scripted runs with a 10 s SIGSTOP in the middle against the qb64pe milestone logs and start in Arch Linux's bare base image (ADR-1380), in a `vita` job SSS's libretro core built with vitasdk in its image pinned by digest and linked into the pinned RetroArch as `sss.vpk`, uploaded with its ux0: files as the artifact `sss-vita`, in a `vita-native` job the same C built as a native Vita app through the sdl2 backend (`scripts/vita-app.sh`), uploaded as the artifact `sss-vita-native` (built, not run; [ADR-1442](docs/adr/1442-vita-native-sdl2-vpk.md)), in a `vita-newlib` job every conformance case built with vitasdk's compiler and newlib and run as a 32-bit ARM Linux executable under qemu-arm ([ADR-1430](docs/adr/1430-vita-libretro-core-in-retroarch-vpk.md)), in a `wiiu-newlib` job (the render scenes in a part of their own; [ADR-1803](docs/adr/1803-the-three-slowest-ci-jobs-in-two-parts.md)) every case and SSS's three game targets built with devkitPPC and the Wii U's newlib and run big-endian under qemu-ppc (`make TARGET=wiiu-linux`; [ADR-1431](docs/adr/1431-wiiu-big-endian-newlib-under-qemu-ppc.md)), in a `wiiu` job SSS's libretro core built with devkitPPC, checked for fused multiply-adds and linked into the pinned RetroArch's Wii U port as `sss.rpx` and `sss.elf`, uploaded with its SD card files as the artifact `sss-wiiu` (built, not run), and in a `wasm` job builds `make TARGET=wasm` with JSPI and with Asyncify in the image's `emscripten` stage and runs `make test`, `make rt-test` and the stress setting (zero poll budget, `WATCHDOG=1`) under node for each (the Asyncify leg also runs `scripts/asyncify-check.sh`; ADR-1064), as parallel jobs, one per part of `make test` (`PART=scripts|cases|split`) and mechanism ([ADR-1355](docs/adr/1355-wasm-ci-jobs-split-by-part-of-make-test.md)), in a `wasm-sss` job, for each mechanism, SSS's game built with emcc: `make sss-game`, `make sss-render` and `make sss-playthrough` under node against the `sss-game` job's records (ADR-1065), and in a `web` job builds `BACKEND=browser` with both mechanisms, runs `make TARGET=wasm web-test` (input cases, files kept across reloads, HTTP against SSS's mock and SSS in the image's headless Chrome; ADR-1067) and uploads SSS's page `build/web` as the workflow artifact `web`; a `web-kit` job builds the kit for compiling in a page and checks it against emcc (`make TARGET=wasm web-kit-test`; ADR-1728); a `web-ide` job builds the QB64-PE IDE of the image as a page and runs programs in it in headless Chrome, keeping nothing of it (`make TARGET=wasm web-ide-test`; ADR-1711); a `site` job assembles the gallery (`apps/apps.json`, `scripts/web-site.sh`, checked by `scripts/apps-check.sh --site`) with the reusable workflow's SSS page at `apps/sss/` and the one shared `runtime/page.js`, runs it in headless Chrome (`scripts/web-site-test.sh`: the gallery, an old-style SSS link's redirect, SSS from `apps/sss/`) and uploads it as the artifact `site`, which the `pages` job pushes to the `gh-pages` branch for GitHub Pages (`scripts/pages-deploy.sh`): `main`'s at the root, a pull request's from this repository at `pr-N/` with its address posted on the pull request, removed by `pages-cleanup.yml` when it closes (ADR-1066, [ADR-1550](docs/adr/1550-browser-gallery-site-layout-and-apps-manifest.md)); every job but the two pages jobs gates (ADR-1036). `oracle.yml` runs `scripts/bless.sh --check` with the image's qb64pe 4.5.0: on a pull request that changes conformance files or the image, the cases whose inputs changed; weekly and on demand, every case (ADR-1113); it also re-renders the audio oracle with the qb64pe builds and checks the recorded sums (`scripts/sss-audio-oracle.sh --check`), and re-runs the qb64pe build of SSS's game under Xvfb against `conformance/sss-game/` (`scripts/sss-game-oracle.sh --check`), and the qb64pe builds of the oracle programs against their transcripts (`scripts/oracle-programs.sh --check`). `sanitize.yml` runs SSS's playthrough and render scenes host-driven with everything built under AddressSanitizer and UBSan: nightly, on demand, and on a pull request that changes host-driven execution; it is not part of the gate ([ADR-1062](docs/adr/1062-host-driven-execution.md)). `sss-determinism.yml` runs SSS's `tests/playthrough/determinism.sh` against the qbooster build of the game (`make sss-determinism`): nightly, on demand, and on a pull request that changes the pacing code or the check; it is not part of the `ci.yml` gate. `sss-behind.yml` is red when the published SSS has not followed its `master` for more than two days (daily and on demand, `scripts/sss-behind.sh`, [ADR-1773](docs/adr/1773-the-published-sss-follows-master.md)); it is not part of the gate either. `sss-bench.yml` runs the frame-time bench (`make sss-bench`) on demand only and uploads its tables: shared runners are not the reference machine and their timings vary with their neighbours, so it is a measurement, never a gate ([ADR-1060](docs/adr/1060-sss-frame-time-bench.md)). The Linux jobs build the dev image (cached, never pushed) and run every step through `scripts/dev.sh`; the portability jobs run natively. Suites that take more than a minute or two run in jobs of their own side by side (the host-driven `make test` variants, the SDL2 cases and the SDL2 SSS tests, the host-driven SSS tests and game, the libretro render scenes and playthrough, the arm cases and SSS game), and in the SSS jobs the C compiles reuse the objects of identical earlier compiles from a cache keyed on the preprocessed source, the command line and the dev image (`scripts/cc-cached.sh`; every test still runs; [ADR-1307](docs/adr/1307-parallel-ci-jobs-and-a-content-addressed-compile-cache.md)). Every job that needs SSS gets it through `.github/actions/sss`: `build/sss` from the cache keyed by `sss.ref`, or on a miss `scripts/fetch-sss.sh` with the job's token and retries; the oracle programs come the same way through `.github/actions/oracle-programs` and `scripts/fetch-oracle.sh`. See [ADR-0003](docs/adr/0003-sss-ratchet-and-pinned-ref.md) and [ADR-1083](docs/adr/1083-reproducible-container-toolchain.md).

### Build-time variables for an app

An app can embed or read a generated file (SSS's `assets/.env`, with its telemetry and leaderboard address and key) whose lines come from environment variables at build time ([ADR-1486](docs/adr/1486-build-time-app-variables-from-secrets.md)). `tools/apps/APP/build-vars` declares them:

```
[assets/.env]        # a file, relative to the app root
DB_URL=SSS_DB_URL    # the line DB_URL=<value of $SSS_DB_URL>
DB_KEY=SSS_DB_KEY
```

`scripts/app-build-vars.sh [--platform] MANIFEST APPROOT` writes the files (mode 600, never outside the app root, never printing a value); unset or empty variables give an empty file, the same as a build without any. To add an app's variables: add its manifest, call the script from the app's build script, list the variables in the `env:` of the CI steps that build what is published, and set the secrets. `scripts/dev.sh` passes the names in `tools/apps/*/build-vars` into the container.

Every SSS build also embeds four non-secret lines in the same file, so telemetry reports the real platform and toolchain (`_OS$` is unchanged, [ADR-1343](docs/adr/1343-platform-limited-features-follow-qb64pe-on-linux.md)): `BUILD_OS` (windows, linux, macos, ios, android, web, switch, vita, wiiu), `BUILD_ARCH` (x86_64, arm64, x86, armv7, ppc, wasm32), `BUILD_TARGET` (the artifact: sss-macos, sss-linux-x86_64, sss-apk, sss-ios, web-jspi, web-asyncify, sss-switch, sss-switch-native, sss-vita, sss-wiiu, libretro, or `host`) and `BUILD_CC` (`qbooster-` and 12 characters of the checkout's commit, `-dirty` when a tracked file differs). They go into every build, pull requests and local builds included. `QBOOSTER_BUILD_TARGET` names the artifact (default `host`, with the machine's OS and architecture); `scripts/build-platform.sh` resolves the four values and `scripts/app-build-vars.sh --platform` writes them. An artifact whose values differ is translated on its own: `scripts/sss-game.sh --translate-only` with its own `SSS_GAME_OUT`, `scripts/web-build.sh --build-vars` for the two web modes, `scripts/android-build.sh --abi-c` for the two ABIs.

SSS's secrets are `SSS_DB_URL` and `SSS_DB_KEY`. A person sets them, with `gh secret set SSS_DB_URL -R theraccoonbear/QBooster` (and the same for `SSS_DB_KEY`), or under Settings, Secrets and variables, Actions. `ci.yml` gives them to the steps that build the published artifacts and the web page only on pushes to `main` and manual runs; pull request builds and Pages previews have empty values. A value is readable from the shipped program, and a native build makes no request unless an HTTP backend is linked: Linux builds have one (`HTTP=mbedtls`, the default, ADR-1505); the other native targets have none yet (`HTTP=none`, #465).

## Layout

```
compiler/src/              transpiler: lexer, parser (AST), sema (types), emitter (C99)
runtime/platform.h    the platform interface (the only way out to the host)
runtime/core/         strings, number formatting, PRINT, END/SYSTEM, errors and ON ERROR, files and environment, arrays, input devices and keys
runtime/tests/        C drivers for pending cases (make rt-test)
runtime/gfx/          headless graphics: 32-bit images, PSET/POINT/LINE/CIRCLE/PAINT/DRAW, _PUTIMAGE, _PRINTSTRING, colour functions, _LOADIMAGE/_SAVEIMAGE of PNG, SCREEN/_DISPLAY and the window statements (runtime/gfx/README.md)
runtime/snd/          sound: the raw queue (_SNDRAW and friends); SOUND, PLAY, PLAY(n), _WAVE and BEEP on four voices mixed with the raw queue (qbrt_psg.c, qbrt_snd.c, ADR-1339)
runtime/lib/          DECLARE LIBRARY shims (ADR-1048); curl_qb64 over the platform's HTTP calls (ADR-1059); the functions of an unnamed block (ADR-1592)
runtime/math/         empty: the host libm stays (ADR-1065)
runtime/backends/     headless (console, tests; frames to PNG and audio to WAV on request, ADR-1047); sdl2 (a window over headless, make BACKEND=sdl2, ADR-1054; audio on an SDL device, ADR-1057; an iOS app's entry for make TARGET=ios, ADR-1073; a native Switch app's entry for make TARGET=switch BACKEND=sdl2, ADR-1383); libretro (a core over headless, make BACKEND=libretro, ADR-1069); newlib-linux/ (devkitA64's newlib over Linux's system calls for make TARGET=switch-linux, ADR-1414); emscripten/ (the JSPI and Asyncify contexts for make TARGET=wasm, ADR-1064); browser (a web page over headless, make TARGET=wasm BACKEND=browser, ADR-1066); http/: mbedtls (sockets and the vendored third_party/mbedtls, the default on native Linux; ADR-1505), none (the default elsewhere) or libcurl (make HTTP=curl), fetch in the browser backend (ADR-1067)
conformance/          small .bas programs, expected/ output from qb64pe, errors/ for qbooster diagnostics, failfast/ for forms the runtime reports as not implemented
third_party/mbedtls/  Mbed TLS 3.6.8, vendored for the Linux HTTP backend: its headers, the sources the configuration links, qbrt_mbedtls_config.h, LICENSE; scripts/vendor-mbedtls.sh writes it from the checksummed tarball (ADR-1505)
tools/http-backend/   http_backend_test.c: the HTTP backends of platform.h driven against an in-process HTTP/1.1 server, libcurl's and Mbed TLS's output compared by scripts/http-backend-test.sh (ADR-1505)
scripts/              bless.sh, conformance.sh, headless-output-test.sh, headless-input-test.sh, midnight-test.sh, rt-test.sh, sss-tests.sh, sss-audio-oracle.sh, sss-http-test.sh, sdl2-audio-test.sh, sss-game.sh, sss-play.sh, sss-render.sh, sss-playthrough.sh, sss-bench.sh, sss-game-oracle.sh, libretro-core.sh, libretro-test.sh, libretro-sss.sh, switch-nro.sh, switch-app.sh, vita-vpk.sh, vita-app.sh, native-app-lib.sh, vita-fp-check.sh, wiiu-rpx.sh, fetch-qemu.sh, fetch-retroarch.sh, fetch-sss.sh, fetch-qb64pe-tests.sh, qb64pe-tests.sh, qb64pe-tests-oracle.sh, qb64pe-tests-lib.sh, oracle-programs.sh, fetch-oracle.sh, install-qb64pe.sh, ci-summary.sh, dev.sh, ci-image.sh, asyncify-link.sh, asyncify-check.sh, cc-cached.sh, ci-cc-cache.sh
apps/                 apps.json, the Pages gallery's manifest, the gallery page, and the in-repo apps: artillery/ (Hoverlob, an original two-player artillery game: an oracle program and a gallery app, ADR-1638), deepcable/ (ADR-1639) and revolution/ (REVOLUTION, a quiz of about 1995 by Don Smith, ADR-1899)
tools/apps/           per-app build-time variables: APP/build-vars, applied by scripts/app-build-vars.sh; scripts/build-platform.sh resolves the platform lines (ADR-1486)
tools/container/      the dev image: Containerfile, the qb64pe install wrapper and the Emscripten stage's install script
tools/switch/         the Switch build's pins: devkitPro's devkitA64 image by digest, RetroArch's commit (ADR-1382), the newlib archives' hashes (ADR-1414)
tools/vita/           the Vita build's pins: vitasdk's image and the qemu-arm image, by digest (ADR-1430)
tools/wiiu/           the Wii U harness's pins: devkitPro's devkitPPC image and qemu-ppc's image, by digest (ADR-1431)
docs/adr/             architecture decision records
docs/coverage.md      every qb64pe keyword against qbooster (generated by scripts/coverage.sh)
docs/platforms.md     what differs between targets (desktop, headless, browser, libretro, mobile)
```

## Coverage

[docs/coverage.md](docs/coverage.md) classifies every keyword of qb64pe 4.5.0 (its IDE keyword table) as supported, untested, missing, wrong, platform-limited or excluded, with the conformance case or qbooster's message behind each row. `_GL` (OpenGL) and native library bindings (`DECLARE LIBRARY` other than the runtime's shims, `DECLARE DYNAMIC`, `CUSTOMTYPE` and `STATIC LIBRARY`) are excluded, and qbooster rejects them with a diagnostic ([ADR-1317](docs/adr/1317-exclude-opengl-and-native-library-bindings.md)). Regenerate the table with `make && scripts/coverage.sh` (it needs the qb64pe install's `source/` directory, found through `QB64PE` or `qb64pe` on PATH); `scripts/coverage.sh --check`, which CI runs, reports a stale file, and `scripts/coverage.sh --full` prints the table with the number of cases of each keyword and the totals.

[docs/platforms.md](docs/platforms.md) lists what each target does where they differ: the platform-limited keywords (processes, the window and desktop, clipboard, dialogs, the console window, printers, networking) and the other differences (console input, files, HTTP, full screen). Every target but Windows follows qb64pe on Linux; a target that cannot do something gives the result qb64pe gives on a host without it, and no target adds an API of its own ([ADR-1343](docs/adr/1343-platform-limited-features-follow-qb64pe-on-linux.md)).

## Further reading

[How QBooster was built](docs/process-writeup.md): a first-person account of the process.

## Semantics and determinism

Expected behaviour comes from running programs compiled by qb64pe, never from recollection of how QBasic behaves. The first goal is to match qb64pe on Linux x86-64 exactly, so SSS's existing pixel-exact golden images stay valid. Transcendental functions use the host libm, as qb64pe does; SSS's gameplay (render scenes, playthrough milestones and frame numbers, telemetry) was measured identical on x86-64 and arm64 Linux, macOS arm64 and wasm32, and CI checks it on the Linux and macOS hosts and under node, while its music renders differ by one LSB in a few samples on macOS and wasm32 ([ADR-1065](docs/adr/1065-host-libm-stays-sss-gameplay-identical-on-every-target.md)). Code is compiled with `-ffp-contract=off` and never `-ffast-math`; on 32-bit x86, SSE2 rather than x87. See [docs/adr/](docs/adr/).

## Licence

QBooster is licensed under the MIT licence ([LICENSE](LICENSE)). Programs built with it belong to their authors; the runtime linked into them (`libqbrt.a`) is MIT-licensed with the notices in [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md).

Builds that bundle other software carry that software's licences: RetroArch (GPL-3.0) and SSS (GPL-3.0) in the libretro-based console artifacts (the Switch `.nro`, and the Vita `.vpk` and Wii U artifacts when they exist), and SDL2 (zlib) in the sdl2 backend. QB64-PE's libqb (MIT), stb_image and stb_image_write (MIT or public domain) and libretro.h (MIT) are ported or vendored in the repository, and the PNG test fixtures in `conformance/assets/sss/` come from SSS under their own licences. All of it is listed in [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md).
