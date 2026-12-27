# ADR-1431: The Wii U, first the off-device check: devkitPPC's newlib run as big-endian 32-bit PowerPC Linux executables under qemu-ppc, and the bytes of numbers that programs see kept little-endian

- **Status:** Proposed
- **Date:** 2026-12-17
- **Related:** #431 (this decision), #379 (M7; ADR-1379), #382 (ADR-1382), #414 (ADR-1414), #430 (ADR-1430); ADR-0002, ADR-1015, ADR-1036, ADR-1065, ADR-1069, ADR-1083

## Context

#431 asks for SSS on the Wii U through homebrew: QBooster's libretro core linked into RetroArch's Wii U port, and a native app through wut's SDL2. The Wii U is big-endian. Every target before it is little-endian, so the runtime and the generated code had never run big-endian (ADR-1379). #431's first step is to run them so off the device, before any device build: devkitPPC's newlib as 32-bit PowerPC Linux executables under qemu-ppc, as ADR-1414 did for the Switch's newlib on aarch64.

The facts below were checked during this work. Each names its source; what was not checked says so.

- **The toolchain image.** `devkitpro/devkitppc:20261102`, index digest `sha256:04bab308c032848c1ca5a09c02b4aaa4d505efd7996aab05b9a4eb15231b2868` (#431, ADR-1379: the same on `docker.io` and `mirror.gcr.io`). `podman pull` of that digest from `mirror.gcr.io` worked here. The image config names no user. Inside it, from `dkp-pacman -Q`:
  - `devkitPPC r51-1`, `devkitppc-gcc 16.2.0-1`, `devkitppc-binutils 2.47-2`, `devkitppc-newlib 4.6.0.20260123-4`, `devkitppc-crtls 2.1.0-1`;
  - `wut 1.9.2-1`, `wut-tools 1.3.5-1`, `wiiu-sdl2 2.32.10-2`;
  - a host `cc` (Debian 12.2.0), which builds `build/qbooster`.
- **The Wii U's compiler flags.** wut's `share/wut_rules` sets `MACHDEP = -DESPRESSO -mcpu=750 -meabi -mhard-float` and links through `share/wut.specs`. `powerpc-eabi-gcc -v` shows `--with-cpu=750 --disable-multilib --with-newlib`; `-print-multi-directory` with those flags prints `.`: one `libc.a`, `libm.a` and `libsysbase.a` serve every build.
- **The C environment** (`powerpc-eabi-gcc -dM -E` with the project's flags and MACHDEP):
  - `__BYTE_ORDER__ __ORDER_BIG_ENDIAN__`, `__FLOAT_WORD_ORDER__` big-endian;
  - `__FLT_EVAL_METHOD__ 0`;
  - `__FP_FAST_FMA 1` and `__FP_FAST_FMAF 1`: the CPU has fused multiply-add;
  - `long double` is `double` (`__LDBL_MANT_DIG__ 53`, `__SIZEOF_LONG_DOUBLE__ 8`);
  - 32-bit pointers and `long`; `char` is unsigned;
  - no `__WIIU__`: SDL2's `SDL_platform.h` in `wiiu-sdl2` expects the build to define it.
- **newlib's types** (the preprocessed headers): `off_t` and `time_t` are 64-bit, `ino_t` and `dev_t` 32-bit.
- **devkitPPC's newlib calls out through libsysbase**, as devkitA64's does (ADR-1414): the same `sys/iosupport.h` (a device table and weak `__syscall_*` hooks). A program linked against `libsysbase.a libc.a libm.a` with `-nostartfiles` needs, besides the entry, only `_init`, `__init` and `__fini` (newlib's init and fini code) and libgcc's `__eabi`. `-meabi` makes `main` call `__eabi`, whose libgcc version refers to `__SDATA_START__` and other symbols that only devkitPPC's own linker scripts define.
- **It runs under qemu-ppc.** #431 left this unverified. A static executable built that way, with the entry setting r1, r13 (`_SDA_BASE_`) and r2 (`_SDA2_BASE_`) from GNU ld's default script, runs under qemu-ppc on x86-64: arguments, environment, `printf` of `sin` and `exp`, the current directory, a monotonic clock, a 100 MB `malloc` and the exit status all behave.
- **qemu-ppc.** `tonistiigi/binfmt`, which ADR-1430 took qemu-arm from, ships no 32-bit PowerPC emulator (its `qemu-v10.2.3-68` image holds `qemu-aarch64`, `-arm`, `-i386`, `-loongarch64`, `-mips64`, `-mips64el`, `-ppc64le`, `-riscv64`, `-s390x`). `multiarch/qemu-user-static` (https://github.com/multiarch/qemu-user-static) tag `x86_64-ppc-7.2.0-1` holds only `/usr/bin/qemu-ppc-static`, a static x86-64 build of QEMU 7.2.0 (Debian `1:7.2+dfsg-1~bpo11+2`). Its manifest digest `sha256:3de964afd7263fbf96ea6cfea705bb4897e91e71494f9caeaccff03c764f38a7` is the same from `docker.io` and `mirror.gcr.io` (`skopeo inspect`). The project is no longer updated (its last image is from 2023-01); QEMU 7.2's 32-bit PowerPC user mode runs every case below.
- **Linux's 32-bit PowerPC ABI**, from Linux v6.12's sources (https://github.com/torvalds/linux/blob/v6.12/arch/powerpc/kernel/syscalls/syscall.tbl, `arch/powerpc/include/uapi/asm/fcntl.h`, `asm/mman.h`, `asm/errno.h`, `include/uapi/linux/stat.h`, `include/uapi/linux/fcntl.h`):
  - `sc` takes the number in r0 and arguments in r3 to r8, and returns an error number in r3 with cr0's summary-overflow bit set (also musl's `arch/powerpc/syscall_arch.h`);
  - 64-bit arguments go in register pairs, aligned for `ftruncate64`;
  - `O_DIRECTORY` is 040000, `O_NOFOLLOW` 0100000, `O_LARGEFILE` 0200000 (not asm-generic's);
  - `MAP_NORESERVE` is 0x40 (not asm-generic's 0x4000);
  - errno numbers are asm-generic's apart from `EDEADLOCK`;
  - `statx`, `clock_gettime64`, `clock_nanosleep_time64` and `pselect6_time64` take structures that are the same on every architecture.
- **FPSCR.** Under qemu-ppc a process starts with FPSCR's low byte 0: IEEE mode (NI clear), round to nearest, no exception enabled. What FPSCR Cafe OS gives a Wii U application, and whether wut changes it, is not known (#431); libogc sets NI on the Wii (ADR-1379).
- **Fused multiply-add.** With the project's flags (`-ffp-contract=off`, ADR-0002) the runtime's objects hold no `fmadd`, `fmsub`, `fnmadd`, `fnmsub`, their single forms or a paired-single `ps_madd` family instruction (`powerpc-eabi-objdump -d`: 0 in `build/wiiu-linux/libqbrt.a`). newlib's archives hold them: 1134 in `libm.a`, 20 in `libc.a`. SSS linked this way holds 181, all in newlib's libm (`atan`, `__ieee754_exp`, `__ieee754_pow`, the `sin`, `cos` and `tan` kernels, `__ieee754_rem_pio2`), libc (`_dtoa_r`, `_strtod_l`) and libgcc's 64-bit integer conversions (`__fixunsdfdi`, `__floatdidf` and the like); none in QBooster's or SSS's code.
- **What the first big-endian run found.** `make TARGET=wiiu-linux test`, before any change below: 905 passed, 14 failed, 14 skipped. The failures:
  - the bytes of numbers in files: `binary_getput`, `get_paren`, `random_numbers`, `random_types`, `seek_modes`. GET and PUT moved a number's memory as it is, so a big-endian host wrote its bytes in the other order from qb64pe's files;
  - the bytes of numbers through `_MEM`: `mem_bytes`, `mem_fill_copy`, `mem_getput`, `mem_image`, `type_array_memget`. These cases' headers say they assume a little-endian host (ADR-1015);
  - `const_float_range`: a folded `_FLOAT` CONST beyond `double`'s range is a compile error where `long double` is `double` (ADR-1430 found the same on the Vita);
  - `cwd`: libsysbase takes `CHDIR ""` as the current directory (ADR-1414 found the same on the Switch);
  - `environ`: `_OS$` said `[32BIT]`;
  - `shell_stmt`: newlib's `system` has no shell.
- **SSS reads image bytes through `_MEM`.** `NAR_FadeImg` (`src/2d/narrator.bas`) scales each pixel's alpha with `_MEMGET` and `_MEMPUT` of the `_UNSIGNED _BYTE` at offset 3 of each 4-byte pixel (ADR-1015). Pixels are `0xAARRGGBB` words (`qbrt_img.px`), so on a big-endian host offset 3 of a pixel is its blue, not its alpha.
- **Everything else is already independent of byte order.** `MKI$`, `CVI` and the rest build their bytes arithmetically (`qbrt_mkcv.c`); a RANDOM file's string length header too (`qbrt_put_str`, `qbrt_get_str`); PNG load and save convert pixel values, not bytes (`qbrt_imagefile.c`); the headless backend's WAV output writes each sample little-endian (`put_le`); pixels reach a backend as `uint32_t` values.

## Decision

1. **`make TARGET=wiiu-linux`** builds the runtime with the headless backend, devkitPPC and the Wii U's flags (`-DESPRESSO -mcpu=750 -meabi -mhard-float` after the project's, and `-D__WIIU__` for SDL2's platform macro and the runtime's own tests) into `build/wiiu-linux/`; `build/qbooster` stays native. Programs link `runtime/backends/wiiu-linux/linux.o` and `-nostartfiles -static -lsysbase -lc -lm`: static 32-bit big-endian PowerPC Linux executables whose C library and libm are the ones a Wii U build links.
   - `linux.c` follows ADR-1414's `newlib-linux/linux.c` with Linux's 32-bit PowerPC system calls, flags and structures (Context): `statx` for every `stat`, `_llseek` and `ftruncate64` for 64-bit offsets, the `time64` calls for clocks, sleeps and `select`, `mmap2` for a 1 GiB heap reserved for libsysbase's `sbrk`.
   - Its `_start` sets r1, r13 and r2 and calls C. Empty `_init`, `__init`, `__fini` and `__eabi` take the place of the start files and of libgcc's `__eabi`.
   - It reads FPSCR first and stops with exit status 127 and a message unless the low byte is 0 (IEEE mode, round to nearest, no exception enabled).
   - There are no threads: programs run straight through, and `EXEC=host` is refused.
   - Nothing of it is linked into a Wii U build.
2. **qemu-ppc, pinned.** `tools/wiiu/qemu-ppc.ref` holds `multiarch/qemu-user-static:x86_64-ppc-7.2.0-1@sha256:3de9...38a7` and the file in the image. `scripts/fetch-qemu.sh REF` pulls the image by digest from `mirror.gcr.io`, then `docker.io` (`QBOOSTER_PULL_REGISTRIES`), each pull retried after 5, 15 and 45 s, and copies the file into `build/qemu/qemu-ppc`. Nothing is installed on the host and no binfmt_misc entry is needed.
3. **The toolchain image, pinned.** `tools/wiiu/devkitppc.ref` holds the tag and digest above. `QBOOSTER_DEV_TARGET=wiiu scripts/dev.sh CMD` pulls it by that digest and runs CMD in it unchanged, through the code that pulls the Switch's image, now shared by every pulled target (the same change ADR-1430 makes for the Vita).
4. **Tests.** `scripts/conformance.sh` under `TARGET=wiiu-linux` runs every program, the probe included, through `build/qemu/qemu-ppc` with a 30 s limit, in `build/conformance-wiiu-linux/`, and stops with a message when the probe does not run. `make TARGET=wiiu-linux test` runs the conformance suite and its `--split` run, and the script tests that do not drive a terminal, a clock or a pad. `scripts/sss-game.sh` under `TARGET=wiiu-linux` writes the game as `NAME.ppc` and `NAME` as a launcher that runs it under `build/qemu/qemu-ppc`, so `make TARGET=wiiu-linux sss-game`, `sss-render` and `sss-playthrough` run SSS's own runners unchanged.
5. **The bytes of numbers a program sees are qb64pe's, which are little-endian, on every host.** Each failure above is fixed where it arises; no case is re-blessed.
   - **Files.** GET and PUT of a number, and each number element of a TYPE in GET and PUT, go through `qbrt_le_copy`. It is a plain copy on a little-endian host and reverses each number's bytes on a big-endian one. `STRING * n` stays as it is.
   - **`_MEM`.** On a big-endian host a block whose elements are numbers 2, 4 or 8 bytes wide shows each element's little-endian bytes: byte k of the block is byte k of qb64pe's. That covers a variable, an array, an element of a TYPE's array and a 32-bit image. A text image's block (element size 2, ADR-1580) shows its memory as it is, since each cell is a character byte and then an attribute byte. `_MEMGET` and `_MEMPUT` of a number read and write it little-endian through those bytes. `_MEMFILL` lays down the pattern's little-endian bytes. `_MEMCOPY` copies the bytes as the blocks show them. A `_MEMNEW` block is bytes and holds numbers little-endian too. `_MEMGET`, `_MEMPUT` and `_MEMFILL` with a variable now pass the width of its numbers (0 for a TYPE value, 1 for `STRING * n`). On a little-endian host every path is the plain copy it was.
   - **Blocks shown as memory is.** A block over a TYPE value or from `_MEM(offset, size)` covers numbers of a layout the runtime does not know. It shows memory as it is, and values move through it natively, as before. On a big-endian host its bytes are the host's. This applies only where a program reads part of a number through such a block (#450).
   - `const_float_range`: the change ADR-1430 decision 8 makes (a CONST beyond `double`'s range written as a significand times powers of two).
   - `cwd`: the change ADR-1414 decision 4 makes (`qbrt_plat_chdir` refuses an empty path with ENOENT).
   - `_OS$` reports `[64BIT]` on `__WIIU__`, as on wasm32: qbooster translates on a 64-bit host where `$IF 64BIT` holds.
   - SHELL gives -1 on `__WIIU__`, and the probe does not report `shell` there, so `shell_stmt` is skipped: the Wii U has no shell.
6. **A case for every byte-crossing form:** `conformance/byte_order.bas`, blessed from qb64pe. It covers:
   - PUT and GET of each numeric type and of a TYPE with an array element, dumped byte by byte;
   - `_MEMPUT` and `_MEMGET` of numbers in a `_MEMNEW` block, aligned and not;
   - `_MEMFILL` with `AS` and with a variable;
   - `_MEMCOPY` from a `LONG` array to a `_MEMNEW` block and from there to an `INTEGER` array at an odd offset;
   - `_MEMIMAGE` bytes before and after byte writes, read back through `POINT`.
7. **CI job `wiiu-newlib`, gating:** `scripts/fetch-qemu.sh tools/wiiu/qemu-ppc.ref`, then in the pinned image `make TARGET=wiiu-linux WERROR=1`, `make TARGET=wiiu-linux WERROR=1 test`, and SSS's `sss-game`, `sss-render` and `sss-playthrough` under `TARGET=wiiu-linux` against the same goldens, ratchet and milestone records as the `sss-game` job. It runs on `ubuntu-24.04` (x86-64); no macOS runner.
8. **The device build: SSS's libretro core in RetroArch's Wii U port** (`make TARGET=wiiu`, `scripts/wiiu-rpx.sh`, CI job `wiiu`). Facts it rests on, from RetroArch v1.22.2 (`tools/switch/retroarch.ref`; https://github.com/libretro/RetroArch/blob/v1.22.2/Makefile.wiiu):
   - `Makefile.wiiu` links a static core `libretro_wiiu.a` (`-lretro_wiiu`) with `-mcpu=750 -meabi -mhard-float -O3`, without PIC, `-pie` with RetroArch's own linker scripts and import stubs (`wiiu/system/imports.h`, `stubs_rpl.S`), not wut's. It turns the ELF into an RPX with its own `wiiu/wut/elf2rpl` (built from source; it needs zlib's `crc32` only) and compresses it with `wiiurpxtool`. Its own CI uses libretro's `libretro-build-wiiu` image (`.github/workflows/WiiU.yml`).
   - devkitPro's `elf2rpl` (wut-tools 1.3.5) refuses RetroArch's ELF: `ERROR: Unsupported relocation type 22` (`R_PPC_RELATIVE`, from `-pie`).
   - The pinned devkitPPC image builds all of RetroArch's Wii U port unchanged (gcc 16.2.0, `HAVE_STATIC_DUMMY=1` and with SSS's core). It has a host `cc` and `g++` but neither zlib's headers nor `wiiurpxtool`.
   - RetroArch's port has no pthreads and gives newlib none of libsysbase's thread, lock, condition or sleep hooks (`__syscall_thread_create` and the rest are weak and undefined in its link). Its `clock_gettime` (`wiiu/system/missing_libc_functions.c`) answers `CLOCK_REALTIME` only. Its timer runs at 62,156,250 ticks per second (`sec_to_ticks` in `wiiu/include/wiiu/os/time.h`; wut's `OSTimerClockSpeed` is the bus clock / 4).

   Decisions:
   - `make TARGET=wiiu` builds the libretro runtime with devkitPPC and RetroArch's CPU flags, without `-fPIC` (RetroArch's objects are not PIC either), with `QBRT_WIIU_OS` for the Cafe OS calls into `build/wiiu/libqbrt.a`.
   - `runtime/backends/libretro/wiiu.c` gives newlib its hooks over the Cafe OS functions RetroArch's stubs import. Threads are `OSCreateThread` on the creating thread's core at priority 16. Locks are a word that compare-and-swap sets to the owning thread. A condition is a counter that signal and broadcast advance. Waiters sleep 100 µs (`OSSleepTicks`) between looks. `nanosleep` is `OSSleepTicks`. The runtime's monotonic clock is `OSGetSystemTime`. These hooks also make newlib's own locks (malloc's) real in RetroArch, which runs the core's program thread beside its own.
   - **FPSCR on the program thread:** every thread `wiiu.c` creates sets FPSCR to 0 (`mtfsf 0xff`) before the program runs: IEEE mode (NI clear), round to nearest, no exception enabled, whatever FPSCR Cafe OS gives a new thread.
   - `scripts/wiiu-rpx.sh` links the core as `switch-nro.sh` does. Only `retro_*` and `__syscall_*` stay global. The core must hold `fmul` and no fused multiply-add: `fmadd`, `fmsub`, `fnmadd`, `fnmsub`, their `s` and record forms, or the paired-single `ps_madd`, `ps_msub`, `ps_nmadd`, `ps_nmsub`, `ps_madds0` and `ps_madds1`. It then exports RetroArch afresh, builds its `elf2rpl` from RetroArch's own source with the image's host compilers and the `crc32` of RetroArch's bundled zlib (`deps/libz`), and links `NAME.rpx` (uncompressed) and `NAME.elf` (for the Homebrew Launcher). devkitPro's `readrpl` must read the `.rpx`. `--sd` lays out `wiiu/apps/NAME/` with both, the data directories and `NAME.args`. `fma.txt` lists the linked program's functions that hold fused multiply-adds.
   - CI job `wiiu`, gating: SSS built that way and uploaded as the artifact `sss-wiiu` (built, not run: no emulator). No macOS runner.

   What `-ffp-contract=off` leaves: none in QBooster's runtime or SSS's core. In SSS's linked `.elf` (`fma.txt`), 1213 fused multiply-adds in 173 functions:
   - RetroArch's own code, built with its own flags (menus, filters, audio);
   - newlib's libm: `__ieee754_pow`, `__ieee754_exp`, the `sin`, `cos` and `tan` kernels, `atan`, `__ieee754_rem_pio2` and their `float` forms;
   - libc's `_dtoa_r` and `_strtod_l`, and libgcc's 64-bit conversions.

   libm's results on the Wii U therefore come from newlib's code with FMA, not glibc's. The off-device harness runs the same `libm.a` under qemu-ppc (whose `fmadd` is meant to round once, as the hardware's does; not checked here against an Espresso), so `make TARGET=wiiu-linux test` and its SSS runs check those results against the blessed output and SSS's records. This is the comparison ADR-1414 made for the Switch's newlib, here under the same libm the device links (ADR-1065's records hold under it: the SSS runs above match).

   Not verified here, and part of the hand check on #431:
   - that Cafe OS loads an uncompressed RPX;
   - that RetroArch's port starts with the core and loads `sss.args` as content;
   - the speed of the program thread on Espresso;
   - the hooks' behaviour on Cafe OS (no emulator runs them);
   - the FPSCR a Cafe OS thread starts with.
9. **The native app** (wut's SDL2, `.wuhb`) is a later step on #431.

## Consequences

- ADR-1015's note that the byte-layout cases assume a little-endian host no longer limits them. They now hold big-endian too, and the case headers that say so are left as they are, since their text is part of the blessed case.
- The Wii U's newlib is checked off the device as the Switch's is (ADR-1414). Every conformance case passes under `TARGET=wiiu-linux` but those whose `requires` its newlib does not meet: the x87 and glibc-libm cases, `fine-sleep`, `x86-default-nan` and `shell`. The glibc-libm cases are skipped, so newlib's libm is compared only where other cases call it. In those calls the suite found no difference from the blessed output.
- The big-endian work that #431 counted as a risk was small. It came to two places where a number's memory crossed into a program-visible byte stream: GET and PUT, and `_MEM`.
- `TARGET=wiiu-linux` is a test harness, not a platform. `linux.c` stands in for Cafe OS only as far as the suite reaches it.
- What remains for the device:
  - wut's own devices, time and threads;
  - RetroArch's frontend and its thread;
  - the FPSCR Cafe OS gives;
  - Espresso's speed;
  - the application's memory.
- qemu-ppc 7.2.0 is older than the qemu-arm ADR-1430 uses. If a case shows an emulator fault, the pin moves to another static build, checked on both registries.
- A devkitPro image bump means a new digest in `tools/wiiu/devkitppc.ref`, checked on both registries, and the `wiiu-newlib` job passing.

## Evidence

- `runtime/backends/wiiu-linux/linux.c`; the Makefile's `TARGET=wiiu-linux` block; `scripts/conformance.sh`; `scripts/sss-game.sh`; `scripts/fetch-qemu.sh`; `tools/wiiu/`; `runtime/core/qbrt_mem.c` (`view_get` and the rest); `qbrt_le_copy` in `runtime/core/qbrt_mkcv.c`; `emit_getput` in `compiler/src/bi_file.c`; `emit_udt_bytes` in `compiler/src/emit.c`; `bytes_and_width` in `compiler/src/bi_mem.c`; `.github/workflows/ci.yml` (`wiiu-newlib`).
- `QBOOSTER_DEV_TARGET=wiiu scripts/dev.sh make TARGET=wiiu-linux WERROR=1 test JOBS=8`, local, podman, the pinned image and qemu-ppc: `919 passed, 0 failed, 15 skipped`; `--split`: `634 passed, 0 failed, 15 skipped, 285 not split`. The probe reported no platform properties.
- The same before the fixes: `905 passed, 14 failed, 14 skipped` (the failures in Context).
- `make TARGET=wiiu-linux sss-game`: `sss --version and --help print what the qb64pe build prints`. `sss-render`: `scenes passing: 26 of 26; frames matching: 53 of 53`. `sss-playthrough`: the playthrough passed in 286 s (its runner's limit is 900 s), the waiver and gated runs passed, the full tutorial run needed 443 s against its runner's 300 s limit and passed with every milestone identical to the qb64pe build's. Under `TARGET=wiiu-linux`, `scripts/sss-playthrough.sh` therefore gives the tutorial runner the playthrough runner's 900 s.
- Predefined macros: `powerpc-eabi-gcc -dM -E` in the image. Fused multiply-adds: `powerpc-eabi-objdump -d` on `libqbrt.a`, `libm.a`, `libc.a` and the linked SSS. Digests: `skopeo inspect` on both registries. Packages: `dkp-pacman -Q` in the image.
