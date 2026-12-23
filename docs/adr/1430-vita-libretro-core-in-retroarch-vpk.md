# ADR-1430: The PS Vita build: the libretro core linked into a pinned RetroArch as a .vpk with vitasdk's image pinned by digest, and the Vita's newlib run on Linux under qemu-arm

- **Status:** Proposed
- **Date:** 2026-12-17
- **Related:** #430 (this decision), #379 (M7; ADR-1379), #382 (ADR-1382, the Switch build this one follows), #383 (ADR-1383, a native Switch build), #414 (ADR-1414, devkitPro's newlib run on Linux); ADR-0002, ADR-1036, ADR-1062, ADR-1065, ADR-1069, ADR-1083

## Context

#430 asks for SSS on the PS Vita through homebrew. The route it names has two parts: QBooster's libretro core (ADR-1069) linked into RetroArch v1.22.2 as `libretro_vita.a` with `Makefile.vita`, and a native SDL2 `.vpk`. It asks for a gating CI job that keeps a `.vpk` as an artifact, a guard against fused or relaxed float arithmetic like the Switch's (ADR-1382 decision 3), the toolchain image pinned by digest and pulled with retries from a registry without Docker Hub's rate limit, and the strongest feasible check off the device. The open question it lists is whether vitasdk's newlib can run on Linux the way ADR-1414 ran devkitPro's.

The facts below were checked during this work. Each one names its source; anything not checked says so.

- **The toolchain image.** vitasdk publishes `vitasdk/vitasdk` (https://hub.docker.com/r/vitasdk/vitasdk). `latest` has the index digest `sha256:0b197841e8aa7d74bac5dbd44a4812cf6a58cd6191d272a9038cb02f1488b6d4`. `skopeo inspect --raw` returned the same bytes from `docker.io` and `mirror.gcr.io`; `mirror.gcr.io` lists only the `latest` tag. The index has amd64 and arm64 manifests. Inside the image:
  - Ubuntu 24.04.5;
  - `arm-vita-eabi-gcc` 15.2.0 and binutils 2.46.1, with `VITASDK=/usr/local/vitasdk`;
  - a host `cc` 13.3.0, which builds `build/qbooster` for `TARGET=vita-linux`;
  - SDL2 2.32.8, whose `sdl2.pc` links vitaGL, vitashark and mathneon;
  - 489 stub libraries.

  The image config names `USER root`.
- **Floating point.** `arm-vita-eabi-gcc -dM -E` with the project's flags and `-march=armv7-a -mfpu=neon -mfloat-abi=hard` gives:
  - `__FLT_EVAL_METHOD__ 0`;
  - neither `__FP_FAST_FMA` nor `__ARM_FEATURE_FMA`;
  - `long double` the same as `double` (`__LDBL_MANT_DIG__ 53`, `__SIZEOF_LONG_DOUBLE__ 8`);
  - `__ARM_FP 12`, `__ARM_NEON 1` and the VFP calling convention (`__ARM_PCS_VFP`);
  - signed `char`.

  The Vita's CPU is a Cortex-A9 with VFPv3 and NEON. On ARMv7, NEON's float arithmetic flushes subnormals to zero whatever FPSCR says, while scalar VFP arithmetic follows FPSCR's flush-to-zero and default-NaN bits. This is recalled from Arm's Architecture Reference Manual and was not checked again for this ADR. The guard below is built on it.
- **RetroArch changes the float mode.** RetroArch v1.22.2 (https://github.com/libretro/RetroArch/blob/v1.22.2/libretro-common/features/features_cpu.c, `arm_enable_runfast_mode`) runs on the Vita because it is `__ARM_NEON__` and `__arm__` and not Linux. It sets FPSCR to `(FPSCR & 0x04086060) | 0x03000000`, which turns on flush-to-zero (bit 24) and default NaN (bit 25) and selects round to nearest. `cpu_features_get` calls it. The linked RetroArch ELF has one `vmsr fpscr`, and it is in `cpu_features_get`. Code that runs on that thread after the call computes with subnormals flushed to zero. What FPSCR a new Vita thread starts with was not found in any source and has not been checked on a device.
- **RetroArch's Vita build** (https://github.com/libretro/RetroArch/blob/v1.22.2/Makefile.vita):
  - It links `libretro_vita.a` from the top of the tree and writes `retroarch_vita.vpk`, which holds `sce_sys/param.sfo` and `eboot.bin`. `VITA_TITLE_ID` and `VITA_TITLE_NAME` can be set on the command line.
  - Its default video driver is vita2d. That build fails under GCC 15 with `incompatible-pointer-types` in `vita2d_gfx.c`.
  - RetroArch's own CI (https://github.com/libretro/RetroArch/blob/v1.22.2/.github/workflows/PSVita.yml) builds with `HAVE_VITAGLES=1 HAVE_STATIC_DUMMY=1` in `git.libretro.com:5050/libretro-infrastructure/libretro-build-vita`. With `HAVE_VITAGLES=1` and GCC 15, `gfx/drivers_context/vita_ctx.c:127` fails with an `int-conversion` error. GCC 14 made that diagnostic an error.
  - `CFLAGS="-std=gnu17 -fpermissive"` in the environment builds it; `Makefile.vita` appends to `CFLAGS`.
  - The VITAGLES context calls `pibInit(PIB_SHACCCG|...)` (`vita_ctx.c` at the tag). vitaGL's README (https://github.com/Rinnegatamante/vitaGL) says a homebrew made with it needs `libshacccg.suprx` "extracted and decrypted on your console". That Piglet's `PIB_SHACCCG` has the same need is inferred from the flag's name and has not been checked on a device.
- **The Vita's loader takes no GOT.** `vita-elf-create` stops with `Invalid relocation type 25!` (`R_ARM_BASE_PREL`, which `-fPIC` code uses for its GOT). The Vita's runtime is therefore built without `-fPIC`, unlike every other libretro build (ADR-1069).
- **vitasdk's newlib** (https://github.com/vitasdk/newlib, branch `vita`, commit `ae1fd167f9d08119b27186d7f8ec37a05ed54671`, `newlib/libc/sys/vita/`):
  - `crt0.c`'s `_start(args, argp)` runs `_init_vita_newlib` (heap, reent, malloc, io), then the init array, then `exit(main())`. `crt0.o` is not in `libc.a`.
  - `sbrk.c` takes a 128 MiB heap from `sceKernelAllocMemBlock`.
  - `threading.c` keeps each thread's reent in TLS slot `0x89` (`sceKernelGetTLSAddr`).
  - `io.c` opens `tty0:` for descriptors 0, 1 and 2.
  - Errors from the system are `0x80010000 | errno`.
  - `fs.c` keeps its own current directory, starting at `app0:`, and resolves every path into `drive:/path`.
  - `syscalls.c`'s `_rename_r` first removes a file or empty directory in the target's place, which POSIX's `rename` does not do. `_open_r` opens a directory as a directory, even for writing.
  - `select` watches only sockets. Time comes from `sceRtc*` and `sceKernelGetProcessTimeWide`.
  - There is no `readlink`. `<limits.h>` is GCC's own, so `PATH_MAX` comes from `<sys/syslimits.h>` (1024).
- **Can it run on Linux?** ADR-1414 linked devkitPro's newlib with a small layer over Linux system calls. Here the same approach works:
  - What the runtime, libc and libm import is a finite set: about 90 functions from `sceIo*`, `sceKernel*`, `sceRtc*`, `sceNet*`, `sceClib*` and `pthread_*`, which `arm-vita-eabi-nm -u` lists for a statically linked program.
  - Each of them maps onto one or two Linux system calls, or onto nothing for a single-threaded program.
  - The default vitasdk link script places a static ELF at `0x81000000`. qemu-arm runs that ELF on x86-64.
  - The host here had no `qemu-arm` and no arm binfmt. `tonistiigi/binfmt` (https://github.com/tonistiigi/binfmt) ships static x86-64 qemu user-mode emulators. Its tag `qemu-v10.2.3-68` has the index digest `sha256:400a4873b838d1b89194d982c45e5fb3cda4593fbfd7e08a02e76b03b21166f0`, which `skopeo inspect --raw` returned identically from `docker.io` and `mirror.gcr.io`. Its `/usr/bin/qemu-arm` is QEMU 10.2.3, a static-pie x86-64 binary that runs inside vitasdk's image.
- **Not available.** No PS Vita emulator was found that runs a `.vpk` headless in CI; #379's research found none either. Whether GitHub's `ubuntu-24.04-arm` runners execute AArch32 code natively has not been checked, so this ADR does not depend on it.

## Decision

1. **Toolchain image, pinned by digest and used unchanged.**
   - `tools/vita/vitasdk.ref` holds `vitasdk/vitasdk:latest@sha256:0b19...b6d4`.
   - `QBOOSTER_DEV_TARGET=vita scripts/dev.sh CMD` pulls it by that digest, from `mirror.gcr.io` first and then `docker.io`. `QBOOSTER_PULL_REGISTRIES` overrides the list. Each pull is retried after 5, 15 and 45 s, as for the Switch (ADR-1382 decision 1), through the same code, which is now shared by every pulled target.
   - The image's `USER root` would otherwise apply, so a pulled image runs as the caller's uid and gid (`--user`).
   - Bumping the image means a new digest in that file, checked on both registries, and both Vita jobs passing.
2. **The runtime: `make TARGET=vita`.**
   - libretro backend only, built with `arm-vita-eabi-gcc` into `build/vita`.
   - RetroArch's CPU flags: `-march=armv7-a -mfpu=neon -mfloat-abi=hard`, plus `-mword-relocations -DVITA`.
   - The project's flags are unchanged (ADR-0002).
   - No `-fPIC` (see Context).
   - The two places that need `PATH_MAX` fall back to `<sys/syslimits.h>`, and the headless backend skips `readlink` on `__vita__`.
3. **The float guard.** `scripts/vita-fp-check.sh OBJDUMP FILE...` reads the core's disassembly. It fails on any of these:
   - a fused multiply-add (`vfma`, `vfms`, `vfnma`, `vfnms`), from the core's code, the generated C or the runtime;
   - any NEON float arithmetic or conversion, because NEON always flushes subnormals. The one exception is `vcvt.f32.s32` and `vcvt.f32.u32` without a fixed-point operand: GCC's SLP vectoriser emits them in `qbrt_putimage`. An integer-to-single conversion rounds to nearest in NEON as it does in VFP, and its result is never subnormal, so it is exact.
   - no scalar double arithmetic at all, which would mean the check is vacuous.

   `scripts/vita-vpk.sh` also fails unless the core contains a `vmsr fpscr`. That instruction comes from the next decision.
4. **The program thread computes in IEEE mode.** On `__vita__`, `backends/thread/qbrt_thread.c` clears FPSCR's flush-to-zero and default-NaN bits and selects round to nearest as the program thread's first act. That thread is the one on which all of QBooster's arithmetic runs (ADR-1062). RetroArch's frontend thread keeps the mode RetroArch sets, and the core computes nothing there.
5. **The core and the `.vpk`: `scripts/vita-vpk.sh`.**
   - The script follows `scripts/switch-nro.sh` (ADR-1382 decisions 3 to 5).
   - The program's C and the core's name are compiled with the project's flags, and any compiler output fails the build.
   - Everything is partially linked into one object with only `retro_*` global, then checked by the float guard, archived as `libretro_vita.a` and copied into a `git archive` export of RetroArch at `tools/switch/retroarch.ref`, the same pin as the Switch.
   - RetroArch is built with `make -f Makefile.vita HAVE_VITAGLES=1 VITA_TITLE_ID=... VITA_TITLE_NAME=...`, with `CFLAGS="-std=gnu17 -fpermissive"` in the environment.
   - `HAVE_VITAGLES=1` is what RetroArch's CI builds. vita2d does not compile with GCC 15.
   - `-fpermissive` applies to RetroArch's code only, never to the core. It turns GCC 14's new pointer and integer conversion errors back into warnings.
   - `--title-id` is required (four capital letters and five digits).
   - `--ux0` lays out `build/vita/NAME/ux0/`: `NAME.vpk`, and `data/NAME/` holding each data directory and `NAME.args` (ADR-1069's content file).
6. **The Vita's newlib on Linux: `make TARGET=vita-linux`.**
   - Programs are compiled with vitasdk's GCC, the Vita's flags and its `libc.a` and `libm.a`, and linked statically with `runtime/backends/vita-linux/linux.c` and the headless backend. The result is a 32-bit ARM Linux executable.
   - `linux.c` is newlib's start-up (`_start` from Linux's initial stack, then `_init_vita_*`, the init array and `exit(main())`) and the Vita functions newlib calls, implemented over Linux system calls:
     - files, directories and `stat` through `sceIo*`;
     - the heap through `sceKernelAllocMemBlock`, implemented with `mmap2`;
     - time through `sceRtc*` and `sceKernelGetProcessTimeWide`;
     - `nanosleep`.
   - The program is single-threaded. Mutexes do nothing, and `pthread_create`, sockets and message pipes are refused, so the build runs straight through only.
   - Four steps are not the Vita's:
     - `start_c` clears FPSCR as decision 4 does;
     - the drive is dropped from newlib's `drive:/path`;
     - the global reent is made the main thread's, because code built against vitasdk's headers reaches `stdout` through `_impure_ptr` while newlib's stdio sets up only `__getreent()`'s;
     - stdout and stderr are flushed at exit.
   - Console input on descriptor 0 goes through `read` and `select` overrides, because newlib's `read(0)` refuses descriptor 0 and its `select` watches only sockets.
   - `scripts/fetch-qemu.sh` copies `qemu-arm` out of the image pinned in `tools/vita/qemu.ref` into `build/qemu/`. It uses the same registries and retries as decision 1, and installs nothing on the host.
   - `scripts/conformance.sh` runs every program through `build/qemu/qemu-arm` with a 30 s limit. The probe is linked like the programs, reports the arch as `armv7-vita-newlib`, and stops the run with a message when no 32-bit ARM executable can run.
   - `make TARGET=vita-linux test` runs the conformance suite and the script tests that do not drive a terminal, a clock or a pad.
7. **A host property for POSIX file semantics: `posix-files`** (ADR-1036). `scripts/probe-platform.c` reports it except on `__vita__`. The lines of `cwd`, `environ`, `name_stmt`, `rmdir_errors` and `writefile` whose results come from the C library's path and file semantics move into a new case, `files_posix`, with `' requires: posix-files`:
   - paths that start with `/`;
   - `CHDIR "/"`;
   - `NAME` of a file onto a directory, and of a directory onto a file;
   - `RMDIR "."`;
   - `_WRITEFILE` to a directory.

   The five cases are re-blessed because their text changed. On every target but the Vita's newlib, `files_posix` covers what they covered before.
8. **Runtime and compiler fixes found by the suite:**
   - `_OS$` reports `[64BIT]` on `__vita__` as on wasm32, because qbooster translates on a 64-bit host where `$IF 64BIT` holds.
   - SHELL gives -1 on `__vita__` as in a libretro core (ADR-1343): the Vita has no shell. The probe does not report `shell` there, so `shell_stmt` is skipped.
   - A folded `_FLOAT` CONST beyond `double`'s range is written as its significand times powers of two that each fit a `double`. The value is the same where `long double` is wider, and a target where it is `double` gets INF or 0 with no compiler warning (`const_float_range`).
9. **CI.**
   - Job `vita`: in the dev image, `make WERROR=1`, SSS and `scripts/sss-game.sh sss.bas`; then RetroArch from the cache keyed by its ref and `scripts/fetch-retroarch.sh`; then `QBOOSTER_DEV_TARGET=vita scripts/dev.sh env WERROR=1 scripts/vita-vpk.sh --title-id QBSS00001 --name sss --title "Super Spaceguy Shooter" --ux0 --data build/sss-game/root/assets --arg --no-telem build/sss-game/sss.c`. It uploads `build/vita/sss/ux0/` as the artifact `sss-vita`.
   - Job `vita-newlib`: `scripts/fetch-qemu.sh`, then `QBOOSTER_DEV_TARGET=vita scripts/dev.sh make TARGET=vita-linux WERROR=1 test`.
   - Both jobs are in the gate's `needs`. Neither runs on macOS.
10. **The native SDL2 `.vpk` is a follow-up.** It needed the Vita's pad and touch mapping, an entry point and the `app0:` directory handling that #413 (ADR-1383) added for the Switch's native build. It is #442, built as ADR-1442 decides (`make TARGET=vita BACKEND=sdl2`, `scripts/vita-app.sh`).

## Hand check on a Vita

The steps are posted on #430: install with VitaShell; copy `data/sss/` to `ux0:data/sss/`; make sure `libshacccg.suprx` is in place; load `ux0:data/sss/sss.args` from RetroArch's Load Content; then check the title screen's speed, sound, the buttons, touch, a level played to its end, settings kept after a restart, suspend and resume, and quitting without a crash. #430 stays open until a person reports them.

## Consequences

- **ADR-1065 on this target.** The Vita's libm, libc formatting, integer and float code paths now run off the device: every conformance case passes under `TARGET=vita-linux`, apart from the cases whose `requires` the Vita's newlib does not meet.
  - Those are the x87 and glibc-libm cases, `fine-sleep`, `shell`, `x86-default-nan` and `posix-files`.
  - The glibc-libm cases are skipped, so newlib's libm is compared only where other cases call it, and in those calls the suite found no difference from the blessed output.
  - SSS's playthrough is not yet run under `TARGET=vita-linux`. Its runners execute the game directly, so it needs binfmt or a launcher prefix, and that is #443.
  - What remains for the device:
    - the libretro frontend and its thread;
    - FPSCR's state on the program thread (decision 4 sets it, but only a device shows that nothing else changes it);
    - the Vita's own file system and `ux0:` paths;
    - timing.
- `TARGET=vita-linux` is a test harness, not a platform. `linux.c` stands in for the Vita's kernel only as far as the suite reaches it, and it is never linked into a `.vpk`.
- **Licences.** The `.vpk` links RetroArch (GPL-3.0) and vitasdk's libraries with SSS (GPL-3.0) and QBooster's runtime; this repository is MIT-licensed (`LICENSE`, #451; the notices are in `THIRD_PARTY_NOTICES.md`). The artifact is a CI artifact, not a release; publishing a `.vpk` elsewhere is a release and needs its own go-ahead.
- `vitasdk/vitasdk` publishes only `latest`. The digest fixes the content as long as the registry keeps the manifest; if it does not, the pin moves to a newer digest, and both jobs must pass again.

## Evidence

- `QBOOSTER_DEV_TARGET=vita scripts/dev.sh env WERROR=1 scripts/vita-vpk.sh --title-id QBSS00001 --name sss --title "Super Spaceguy Shooter" --ux0 --data build/sss-game/root/assets --arg --no-telem build/sss-game/sss.c`, run locally with podman and the pinned image, printed `build/vita/sss.vpk`:
  - the `.vpk` is 7 942 305 bytes: `sce_sys/param.sfo` (TITLE "Super Spaceguy Shooter", TITLE_ID `QBSS00001`) and `eboot.bin`;
  - the float guard counted 0 fused, 0 NEON and 1677 scalar double instructions;
  - the linked ELF holds `retro_run` and `retro_get_system_info` as `T`, 395 local `qbrt_` symbols, and no fused instruction.
- `QBOOSTER_DEV_TARGET=vita scripts/dev.sh make TARGET=vita-linux WERROR=1 test` ran on this branch before `main` was merged in. It printed `873 passed, 0 failed, 13 skipped`, and `592 passed, 0 failed, 13 skipped` for `--split`. The probe reported no platform properties. The 13 skips are the cases listed in Consequences.
- Predefined macros: `arm-vita-eabi-gcc -dM -E` in the image. RetroArch's `vmsr fpscr`: `arm-vita-eabi-objdump -d` on the linked ELF. Digests: `skopeo inspect --raw` on both registries.
