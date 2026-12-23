# ADR-1442: A native PS Vita app is the sdl2 backend over vitasdk's SDL2 linked statically, host-driven through the Switch app's shared entry, its data in the .vpk's app0: and its files in ux0:data/NAME

- **Status:** Proposed (built in CI; a person's check on a Vita is open on #442)
- **Date:** 2026-12-17
- **Related:** #442 (this decision), #430 (ADR-1430, the Vita's libretro core, whose decision 10 this carries out), #413 (ADR-1383, the Switch's native app), ADR-0002, ADR-1056, ADR-1062, ADR-1222, ADR-1414

## Context

ADR-1430 built SSS for the Vita as a libretro core inside RetroArch and left the native `.vpk` for #442, to share the Switch app's entry and program-directory handling (ADR-1383). The facts below come from vitasdk's image pinned in `tools/vita/vitasdk.ref`, run locally with podman.

- **The SDL2 port.** `sdl2_vitagl 2.32.8-2` (`pacman` metadata: licence `Zlib`). `sdl2-config --static-libs` gives `libSDL2.a -lvitaGL -lvitashark -lmathneon -lSceShaccCg_stub ... -lSceCtrl_stub -lSceTouch_stub ...`. The archive holds the GLES2 renderer and no Vita-specific renderer (strings: `GLES2_*`, `create_gxm_texture` from vitaGL), so rendering goes through vitaGL and needs `libshacccg.suprx` on the console (ADR-1430). vitaGL's objects are C++: linking needs `-lstdc++`, which `sdl2-config` does not name (the first link failed on `operator new` and `__gxx_personality_v0`). `libSDL2main.a` holds only `SDL_main_stub_symbol`, so it is not linked and the app defines `main`.
- **The Vita joystick driver** (`SDL_sysjoystick.c.obj`, disassembled with `arm-vita-eabi-objdump`; the order matches the built-in game controller mapping string for "PSVita Controller" in `libSDL2.a`): the built-in controller is device 0, up to three more are added at start when `sceCtrlGetControllerPortInfo` reports them; each has 16 buttons, 6 axes and no hat. Buttons: 0 triangle, 1 circle, 2 cross, 3 square, 4 and 5 L1 and R1, 6 down, 7 left, 8 up, 9 right, 10 select, 11 start, 12 and 13 L2 and R2, 14 and 15 the sticks pressed. Axes: 0 to 3 the sticks, 4 and 5 the analogue L2 and R2, bytes mapped through a table to -32768 to 32767. SDL reads `sceCtrlPeekBufferPositive2`; which of the bit pairs (`SCE_CTRL_L1` or `SCE_CTRL_L2`, `0x400` or `0x100`) the handheld's own L and R set was not found out here.
- **Touch.** `SDL_HINT_VITA_TOUCH_MOUSE_DEVICE` ("0": only the front touchpad makes synthetic mouse events) is in the installed `SDL_hints.h`; `VITA_PollTouch` is in the archive.
- **Files.** `libSDL2.a` holds the string `app0:/`. ADR-1430: vitasdk's newlib keeps its own current directory starting at `app0:`. `qbrt_enter_exe_dir` already keeps the slash of a device root (ADR-1383), so `argv[0]` `app0:/sss` makes `app0:/` current.
- **IEEE mode.** `backends/thread/qbrt_thread.c` already clears FPSCR's flush-to-zero and default-NaN bits on `__vita__` as the program thread's first act (ADR-1430 decision 4); the host-driven app runs the program on that thread. The linked ELF holds one `vmsr fpscr`.
- **Packaging tools** in the image: `vita-elf-create`, `vita-make-fself` (`-s` makes a safe eboot), `vita-mksfoex`, `vita-pack-vpk`.

## Decision

1. **`make TARGET=vita BACKEND=sdl2`** builds the runtime for a native app: the sdl2 backend with `$(VITASDK)/arm-vita-eabi/bin/sdl2-config`, vitasdk's GCC and ADR-1430's CPU flags, no `-fPIC`, into `build/vita-sdl2/libqbrt.a`. `TARGET=vita` alone stays the libretro build. The entry is `runtime/backends/sdl2/vita_main.c`. `print-target` is `vita-sdl2`.
2. **One shared entry.** `runtime/backends/sdl2/native_main.c` holds what the Switch and Vita mains had in common: make the start directory current, build `argv` (the app's own name, the baked arguments, the launcher's), choose host-driven (default) or `QBRT_EXEC=straight`, and start the program. `switch_main.c` is reduced to its libnx parts and calls it. The app's name and baked arguments come from one generated object (`qbrt_app_name`, `qbrt_app_args`) written by `scripts/native-app-lib.sh`, which `switch-app.sh` and `vita-app.sh` both source; the Switch's `qbrt_switch_name` and `qbrt_switch_args` are replaced by them.
3. **Directories.** `main` makes `ux0:data/NAME` and its parent and passes it as the start directory (`_STARTDIR$`: settings and saves stay on the memory card), and `app0:/NAME` as `argv[0]`, so the program's directory is `app0:/`, the read-only folder of the installed `.vpk`, which holds the data.
4. **Presentation** is the mobile one (ADR-1072 item 5): `QBRT_SDL2_MOBILE` is true for `__vita__`, so the window is full screen and the screen keeps its aspect ratio. The on-screen touch controls are off by default there (`QBRT_SDL2_TOUCH_DEFAULT`; `QBRT_TOUCH=1` turns them on). A finger on the front screen is the left mouse button through SDL's own synthetic mouse events (the hint above, set to the front touchpad only); the existing mouse path places it in the screen.
5. **Controllers** (`pads.c`) are reported as ADR-1383 reports the Switch's: "Microsoft X-Box 360 pad", vendor 045e, product 028e, 11 buttons, 8 axes, by position: cross 1 (A), circle 2 (B), square 3 (X), triangle 4 (Y), L and R 5 and 6, select 7 (Back), start 8 (Start), the sticks pressed 10 and 11, the analogue triggers axes 3 and 6, the sticks axes 1, 2, 4 and 5, the d-pad axes 7 and 8. Both pairs of shoulder buttons (SDL's 4/5 and 12/13) are L and R, and a reported button is down while either is, because the handheld's own set was not established. Controllers come from SDL's device events as on Linux. The Switch's table and this one share the code that maps buttons, the d-pad and the triggers (`mapped_layout`, `mapped_button`).
6. **`scripts/vita-app.sh`** builds one program's C (a split program's parts in parallel) and the generated object, links them with the runtime, SDL2's static libraries and `-lstdc++` with `-Wl,-q` into `NAME.elf` (any compiler or linker output fails the build), and fails unless:
   - `scripts/vita-fp-check.sh` passes on the program's objects and the runtime archive (no fused multiply-add, no NEON floating-point arithmetic, scalar double arithmetic present), and the runtime holds the FPSCR write of ADR-1430 decision 4;
   - the linked program, libraries included, holds no `vfma`, `vfms`, `vfnma` or `vfnms`. The guard of ADR-1430 is not applied to the whole ELF: it holds NEON floating-point code in SDL's audio converters, vitaGL and libmathneon (graphics and conversion, not the program's arithmetic); on the local build that is 427 instructions in functions such as `matmul4_c`, `vglSetUniformData`, `SDL_Convert_F32_to_U8_NEON` and `sincosf_neon_hfp`, none in newlib's libm.
   It then runs `vita-elf-create`, `vita-make-fself -s`, `vita-mksfoex` (title ID, title) and `vita-pack-vpk`: one `NAME.vpk` holding `eboot.bin`, `sce_sys/param.sfo`, an optional `sce_sys/icon0.png` and each `--data` directory (symlinks followed). It also refuses flags that make code position-independent.
7. **CI.** The gating job `vita-native` runs, next to `vita`, SSS's C in the dev image and then `QBOOSTER_DEV_TARGET=vita scripts/dev.sh env WERROR=1 scripts/vita-app.sh --title-id QBSS00002 --name sss --title "Super Spaceguy Shooter" --data build/sss-game/root/assets --arg --no-telem build/sss-game/sss.c`, and uploads `build/vita-sdl2/sss.vpk` as the artifact `sss-vita-native`. The title ID differs from the RetroArch build's `QBSS00001` so that both can be installed.
8. **No emulator; a person's check** (below). #442 stays open until it is reported.

## Hand check on a Vita

Needs a Vita (or PS TV) that runs homebrew, with `libshacccg.suprx` extracted into `ur0:data/` (the usual way: vitaGL's README; the app needs it for its shaders, as the RetroArch build does), and VitaShell.

1. Download the `sss-vita-native` artifact from the pull request's `ci` run and unzip it: `sss.vpk`.
2. Copy it to the console (FTP or USB in VitaShell) and install it from VitaShell. Its bubble is "Super Spaceguy Shooter" (title ID `QBSS00002`).
3. Start it and report each of these as works or what happened (for a crash, the error code or a screen photo):
   - it starts with no `libshacccg` error and the title screen fills the screen with the aspect kept, music and effects play;
   - buttons: cross fires (A), circle is B, square X, triangle Y; L and R shoulder buttons; start pauses; select is Back; the left stick and the d-pad move;
   - the front touch screen acts as a mouse click in the menus; the back panel does nothing;
   - a level plays at a steady speed (the frame rate is not measured here);
   - settings survive quitting and restarting: `ux0:data/sss/sss_settings.ini` exists;
   - suspend (PS button) and resume, and quitting from the game's menu without a crash.
4. Unverified until then, with what each would look like: whether the 64 MiB program stack (ADR-1062) and the default 128 MiB newlib heap fit the application's memory (an allocation failure at start); whether newlib resolves `ux0:data/sss` and `app0:/` as written here (no start directory, no assets); which shoulder pair the handheld reports (both are mapped); whether SDL's float audio request is converted at an acceptable cost.

## Consequences

- SSS builds for the Vita twice (ADR-1430, this): as a RetroArch core and as one app that needs no RetroArch, with the pad reported as on the other targets.
- **Float.** QBooster's own arithmetic is checked as in ADR-1430. newlib's libm on the Vita is run against the conformance suite by `make TARGET=vita-linux` (ADR-1430); nothing runs this app off the device.
- The program stack, heap, audio format, the mapping of `ux0:` and `app0:` paths and the shoulder buttons are unverified (hand check).
- vitaGL and vitaShaRK are LGPL-3.0 and statically linked; the notices (`THIRD_PARTY_NOTICES.md`, `sss-vita-native`) say what was read and what was not, and relinking was not assessed. The artifact is a CI artifact, not a release; publishing it elsewhere needs its own go-ahead.
- The `.vpk` has no LiveArea artwork: the system's default bubble, until an icon is given (`--icon`, 128x128 PNG).

## Evidence

- `QBOOSTER_DEV_TARGET=vita scripts/dev.sh env WERROR=1 scripts/vita-app.sh --title-id QBSS00002 --name sss --title "Super Spaceguy Shooter" --data build/sss-game/root/assets --arg --no-telem build/sss-game/sss.c`, locally with the pinned image: printed `build/vita-sdl2/sss.vpk` (10 330 273 bytes, 72 files: `sce_sys/param.sfo`, `eboot.bin` of 9 231 146 bytes, 70 under `assets/`) in 50 s. The guard counted 0 fused, 0 NEON and, for the runtime archive, 142 scalar double arithmetic instructions; the linked ELF has no fused instruction and one `vmsr fpscr`.
- `scripts/dev.sh make BACKEND=sdl2` and the Switch app (`QBOOSTER_DEV_TARGET=switch scripts/dev.sh env WERROR=1 scripts/switch-app.sh ...`, 17 s, `sss.nro`) still build after the shared entry.
- `arm-vita-eabi-nm`, `-objdump -d` and `strings` on `libSDL2.a` and `libSDL2main.a`; `sdl2-config`, `SDL_hints.h`, `/usr/local/vitasdk/var/lib/pacman/local/*/desc`, `share/licenses/SDL2/LICENSE.txt` in the image.
