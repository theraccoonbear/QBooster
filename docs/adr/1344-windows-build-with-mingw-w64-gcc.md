# ADR-1344: Windows builds with MinGW-w64 gcc (MSYS2 UCRT64), checked by a gating `windows` CI job

- **Status:** Accepted
- **Date:** 2026-12-17
- **Related:** #344, #316 (M6), #343, #365; ADR-0002, ADR-1036, ADR-1065, ADR-1069, ADR-1083

## Context

qbooster, the runtime and the programs it writes built on Linux, macOS, wasm32, Android and iOS, and not on Windows. The compiler (`compiler/src/`) and the runtime's core, graphics and sound use only the C library. The host-facing parts did not compile there: the headless backend (`runtime/backends/headless/headless.c`) used `select()` on descriptor 0, `readlink("/proc/self/exe")`, `realpath`, `setenv`, `localtime_r`, `clock_gettime`, `nanosleep`, `fseeko` and `mkdir(path, mode)`; the libretro backend and its test frontend used `dlopen` and `pipe`.

The toolchain has to keep the oracle's float semantics: C99, `-ffp-contract=off`, `-fwrapv`, no x87 for `float` and `double` (ADR-0002), the host libm and the host `long double` (ADR-1065). Two candidates run on GitHub's `windows-latest` runner (x86-64) under MSYS2, whose bash, coreutils `timeout`, `flock`, `diff`, `cmp` and GNU make the scripts need unchanged:

- **MinGW-w64 gcc** (`mingw-w64-ucrt-x86_64-gcc`, MSYS2's UCRT64 environment, triple `x86_64-w64-mingw32`);
- **clang** for the same C runtime (`mingw-w64-ucrt-x86_64-clang`, triple `x86_64-w64-windows-gnu`).

Both were run side by side on the runner by a diagnostic workflow on `feat/windows-344` (runs under Evidence). Runner: Windows Server 2025 (`MINGW64_NT-10.0-26100`); MSYS2 with gcc 16.2.0 (Rev7), clang 23.1.7, binutils 2.47, MinGW-w64 CRT, headers and winpthreads 14.0.0.r777, make 4.4.1, bash 5.3.20, coreutils 9.0, util-linux 2.42.4. A second job unpacked qb64pe 4.5.0 for Windows (`qb64pe_win-x64-4.5.0.7z`, the project's release) and ran a probe program and some cases with it, to see what qb64pe itself does there.

Findings:

- **The printf family.** UCRT's `printf` takes a `long double` as a `double`, while gcc and clang for MinGW-w64 make `long double` the x87 80-bit type, as on Linux x86-64. The runtime prints `_FLOAT` with `%Lf` (`runtime/core/qbrt_using.c`) and qbooster folds and prints `long double` constants. With UCRT's `printf` (the first clang run), 29 cases failed: `const_*`, `print_using_*`, `str_val`, `mk_nan` and the `const_redef_float_*` error cases. MinGW-w64's own implementation (`-D__USE_MINGW_ANSI_STDIO=1`) formats the x87 type, and with it they pass. gcc's format checker treats `format(printf)` as the Microsoft library's (it rejected `%zu` under `-Werror`) unless told that GNU formats apply (`gnu_printf`).
- **gcc is clean, clang is one case short.** With the backend ported, `make WERROR=1` builds with both. gcc then passes every conformance case that is not skipped (642 of 650, straight through and host-driven). clang fails `mk_nan`, which gcc and Linux pass: the case's bytes come from the generated arithmetic, so clang's code for it differs. This was not looked into further.
- **The host properties.** `x87-long-double` and `x86-default-nan` hold on Windows x86-64, and the cases that need them pass. `glibc-libm` does not: MinGW-w64's libm is not glibc's. Forced to run, `math_libm` differs in one line: `_ASIN(2)` is a negative NaN. `fine-sleep` is not claimed (not measured).
- **Paths.** `cwd` and `environ` tested that `_CWD$`, `_STARTDIR$` and `COMMAND$(0)` start with `/` and that `COMMAND$(0)` ends in the program's name. On Windows an absolute path starts at a drive (`D:/`) and an executable's name ends in `.exe`. qb64pe for Windows writes `D:\...\` there.
- **Line endings.** The C runtime opens descriptors 0, 1 and 2 in text mode, which writes CR LF for every LF a program prints and drops CR from input. The blessed output has LF only. qb64pe for Windows writes CR LF to the console. `PRINT #` writes CR LF to files on Linux and on Windows alike, in qb64pe and in qbooster.
- **What qb64pe for Windows reports**, from the probe: `_OS$` `[WINDOWS][64BIT]`, `$IF WIN` true, `\` in `_CWD$`, `_STARTDIR$` and `COMMAND$(0)`, `COMMAND$(0)` ending in `.exe`, CR LF console lines, and `-nan(ind)` / `-NAN(IND)` for a negative NaN (UCRT's text). `exp_log_libm` and the finite lines of `math_libm` print the same digits as on Linux.
- **`/dev/stdout` and `_CONSOLE ON`.** `win_noconsole` and `win_noconsole_shown` write their results to `/dev/stdout`, and so does SSS's `--version` and `--help` when `_OS$` has no `WIN`. When it has `WIN`, SSS calls `_CONSOLE ON` and `_DEST _CONSOLE` instead, which in a program without `$CONSOLE` is error 258 on Linux (qb64pe and qbooster); qb64pe for Windows makes a console there.
- **Symbolic links.** MSYS2's `ln -s` copies the target unless `MSYS=winsymlinks:nativestrict`; `scripts/lock-test.sh` checks that two paths to one install share one lock, which needs a real link. The runner allows native links.
- **CPU limits.** MSYS2 accepts `ulimit -t` and does not enforce it, so `scripts/sss-tests-test.sh`'s two CPU-limit checks failed. The wall-clock cap holds.
- **SSS's console tests** (not run by the portability jobs): 66 of 67 pass; `audio_rate_test` compares FNV hashes of rendered audio when `_OS$` says `[LINUX]`, and the hashes depend on the libm (as on macOS, which the test excludes by `[MAC`).

## Decision

1. **The Windows toolchain is MinGW-w64 gcc in MSYS2's UCRT64 environment.** It is the compiler family of the reference build (gcc in the dev image, ADR-1083), so `-std=c99`, `-ffp-contract=off` and `-fwrapv` mean the same and constant folding is gcc's; on x86-64 `float` and `double` are SSE2, never x87. It passes every case clang passes and `mk_nan`. clang is not a CI configuration.
2. **On a MinGW-w64 compiler** (`$(CC) -dumpmachine` contains `-w64-`) the Makefile adds `-D__USE_MINGW_ANSI_STDIO=1` to every compile, generated programs included (`make print-cflags`), and links programs with `-static` (`make print-libs`), so a program needs no MinGW-w64 DLL beside it. `compiler/src/util.h` checks qbooster's printf-like functions as `gnu_printf` under MinGW-w64 gcc.
3. **The headless backend runs on Windows** through `runtime/backends/headless/win32.h`, which keeps the POSIX names: the performance counter and `GetSystemTimePreciseAsFileTime` for the clocks, a high-resolution waitable timer for sleeps, `localtime_s`, `_putenv_s`, `_fullpath`, `_mkdir`, `_fseeki64`, `GetModuleFileNameA` for the executable's path, `MoveFileExA` for a `rename` that replaces an existing file as POSIX's does, and a wait for console input that polls a pipe with `PeekNamedPipe` and treats a file or the null device as ready. The libretro backend uses the same header; its cores are DLLs that export only the `retro_*` functions (libretro.h marks them `dllexport`), and the test frontend loads them with `LoadLibraryA`.
4. **A program on Windows behaves as qb64pe on Linux does, the spec (ADR-1036)**, wherever the host allows:
   - standard input, output and error are binary, so the bytes are Linux's (LF line ends);
   - `/dev/stdin`, `/dev/stdout` and `/dev/stderr` name the standard streams;
   - `_OS$` is `[LINUX][64BIT]` and `$IF LINUX` holds, as on macOS;
   - the paths the backend reports (the current directory, the executable) use `/`, which Windows accepts and the runtime splits paths on; they start at a drive.

   Following qb64pe for Windows instead (`[WINDOWS]`, `$IF WIN`, `\`, CR LF, a console from `_CONSOLE ON`), as ADR-1343 plans for the Windows column, is #365's. Doing part of it here would break programs such as SSS, which choose `_CONSOLE ON` over `/dev/stdout` from `_OS$`.
5. **A new host property `posix-paths`** (`scripts/probe-platform.c`): an absolute path starts at `/` and an executable's name has no suffix. Every host but Windows and the Vita (ADR-1430, whose paths are `drive:/path`) has it. The lines of `cwd` and `environ` that depend on it moved to `cwd_root` and `environ_posix`; every other line still runs on Windows. ADR-1036's rule that an x86-64 host runs every case now applies to Linux x86-64, the reference: Windows x86-64 lacks `glibc-libm`, `fine-sleep`, `posix-paths`, `posix-files` (its paths start at a drive, ADR-1430's property) and `shell`: `system()` there runs a command through cmd.exe, not a POSIX shell, and returns its exit code, which `SHELL` reports as both the status and the exit status. The `shell` cases (ADR-1343) are skipped there; following qb64pe for Windows' `SHELL` is #365's.
6. **`scripts/sss-tests-test.sh` skips its two CPU-limit checks**, saying so, where a busy loop under `ulimit -t 1` is not stopped.
7. **A `windows` CI job** on `windows-latest`, in two parts (the cases, and SSS) as ADR-1307 splits the portability jobs, in the "All checks pass" gate, no `continue-on-error`: MSYS2 UCRT64 through `msys2/setup-msys2` (pinned by commit; packages as the runner's MSYS2 has them, not updated), `core.autocrlf` off before the checkout (Git for Windows converts line endings by default, which would change every `.bas`, expected file and script), `MSYS=winsymlinks:nativestrict`, then the portability jobs' suites: `make WERROR=1`, `make test`, `make rt-test`, the cases host-driven, `make libretro-test`, and `make sss-game`, `make sss-render` and `make sss-playthrough`.

## Consequences

- qbooster, the runtime and programs build on Windows x86-64 with no warnings, and every conformance case runs there except the `glibc-libm`, `fine-sleep` and `posix-paths` ones.
- SSS's gameplay is checked on Windows against the same goldens and records as on Linux (ADR-1065 decision 2). The audio oracle and SSS's console tests do not run there, as on macOS.
- The sdl2 backend is not built on Windows; `make BACKEND=sdl2` there needs SDL2 from MSYS2 and a plan for the window and audio checks.
- New dependencies, on the Windows runner only: MSYS2's `make`, `diffutils`, `git`, `util-linux` and `mingw-w64-ucrt-x86_64-gcc`. Linux and macOS builds are unchanged.
- `docs/platforms.md` (ADR-1343) says Windows behaves as its Headless column, qb64pe on Linux, as in decision 4; a Windows column of its own comes with #365, since qb64pe for Windows differs in `_OS$`, `$IF WIN`, `\` separators, CR LF console lines, `.exe` in `COMMAND$(0)`, NaN text and `_CONSOLE ON` (#365).

## Evidence

- Diagnostic workflow `windows-diag.yml` on `feat/windows-344` (removed before the pull request): runs 49957708457 (gcc and clang, first port), 49959868432 (MinGW-w64's printf; 642 of 650 cases with gcc, `mk_nan` failing with clang), 49961536826 and 49962428720 (qb64pe 4.5.0 for Windows: probe, `cwd`, `cwd_root`, `environ`, `math_libm`, `exp_log_libm`, `mk_nan`; qbooster's `math_libm` forced on Windows).
- `runtime/backends/headless/win32.h`, `runtime/backends/headless/headless.c`, `runtime/backends/libretro/libretro.c`, `runtime/tests/libretro/frontend.c`, `scripts/libretro-core.sh`, `scripts/libretro-test.sh`, `scripts/probe-platform.c`, `scripts/conformance.sh`, `scripts/sss-tests-test.sh`, `Makefile`, `.github/workflows/ci.yml` (`windows`).
- Conformance: `cwd`, `cwd_root`, `environ`, `environ_posix`, `win_noconsole`, `win_noconsole_shown`.
- qb64pe 4.5.0's `func__os()` (`internal/c/libqb.cpp`: `[WINDOWS]` under `QB64_WINDOWS`) and `FS_PATH_SEPARATOR` (`internal/c/libqb/src/filesystem.cpp`: `\` on Windows).
