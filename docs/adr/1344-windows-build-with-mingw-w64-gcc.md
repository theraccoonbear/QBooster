# ADR-1344: Windows builds with MinGW-w64 gcc (MSYS2 UCRT64), checked by a gating `windows` CI job

- **Status:** Accepted
- **Date:** 2026-12-17
- **Related:** #344, #316 (M6), #343, #365; ADR-0002, ADR-1036, ADR-1065, ADR-1069, ADR-1083

## Context

qbooster, the runtime and the programs it writes built on Linux, macOS, wasm32, Android and iOS, and not on Windows. The compiler (`compiler/src/`) and the runtime's core, graphics and sound use only the C library. The host-facing parts did not compile there: the headless backend (`runtime/backends/headless/headless.c`) used `select()` on descriptor 0, `readlink("/proc/self/exe")`, `realpath`, `setenv`, `localtime_r`, `clock_gettime`, `nanosleep`, `fseeko` and `mkdir(path, mode)`; the libretro backend and its test frontend used `dlopen` and `pipe`.

The toolchain had to keep the oracle's float semantics: C99, `-ffp-contract=off`, `-fwrapv`, no x87 for `float`/`double` (ADR-0002), the host libm and the host `long double` (ADR-1065). Two candidates run on GitHub's `windows-latest` runner (x86-64) through MSYS2, whose bash, coreutils `timeout`, `flock`, `diff`, `cmp` and GNU make the scripts need unchanged:

- **MinGW-w64 gcc** (`mingw-w64-ucrt-x86_64-gcc`, the UCRT64 environment);
- **clang** for the same target (`mingw-w64-ucrt-x86_64-clang`, triple `x86_64-w64-windows-gnu`, MinGW-w64's headers and C runtime).

Both were measured side by side on the runner (diagnostic workflow `windows-diag.yml` on `feat/windows-344`, runs listed under Evidence). Runner: Windows Server 2025 (`MINGW64_NT-10.0-26100`), MSYS2 with gcc 16.2.0 (Rev7), clang 23.1.7, binutils 2.47, MinGW-w64 CRT, headers and winpthreads 14.0.0.r777, make 4.4.1, bash 5.3.20, coreutils 9.0, util-linux 2.42.4 (`flock`).

Findings:

- **The printf family.** UCRT's `printf` takes `long double` as `double`, while gcc and clang for MinGW-w64 make `long double` the x87 80-bit type, as on Linux x86-64. The runtime prints `_FLOAT` with `%Lf` (`runtime/core/qbrt_using.c`) and qbooster folds and prints `long double` constants. With UCRT's `printf`, clang's build failed 29 cases (`const_*`, `print_using_*`, `str_val`, `mk_nan` and the `const_redef_float_*` error cases). With MinGW-w64's own implementation (`-D__USE_MINGW_ANSI_STDIO=1`), which formats the x87 type and gives glibc's text for every finite value the cases print, those pass. gcc's format checker treats `format(printf)` as the Microsoft library's (no `%zu`) unless told the GNU formats apply (`gnu_printf`); clang's does not.
- **Conformance, gcc, with the backend ported:** 640 of 648 cases passed in the first run; 4 were skipped by `' requires:` (`math_libm` and `exp_log_libm`: `glibc-libm`; `limit_rate` and `win_limit_display`: `fine-sleep`) and 4 failed, all on the host's file naming: `cwd` and `environ` test that `_CWD$`, `_STARTDIR$` and `COMMAND$(0)` start with `/` and that `COMMAND$(0)` ends in the program's name, and `win_noconsole` and `win_noconsole_shown` write their results to `/dev/stdout`. On Windows an absolute path starts at a drive (`D:/`), there is no `/dev`, and an executable's name ends in `.exe`. The properties `x87-long-double` and `x86-default-nan` hold on Windows x86-64, and the cases that need them pass.
- **Line endings.** The C runtime opens descriptors 0, 1 and 2 in text mode, which would write CR LF for every LF a program prints and drop CR from input; the blessed output has LF only.
- **Symbolic links.** MSYS2's `ln -s` copies the target unless `MSYS=winsymlinks:nativestrict`; `scripts/lock-test.sh` (two paths to one install share one lock) needs a real link. The runner allows native links.
- **SSS console tests:** 66 of 67 passed (gcc); `audio_rate_test` compares FNV hashes of rendered audio when `_OS$` says `[LINUX]`, and MinGW-w64's libm rounds `sin`/`exp` differently from glibc's. The portability jobs do not run `make sss-test` either.

## Decision

1. **The Windows toolchain is MinGW-w64 gcc in MSYS2's UCRT64 environment.** It is the compiler family of the reference build (gcc 13 in the dev image, ADR-1083), so `-ffp-contract=off`, `-fwrapv` and `-std=c99` mean the same and constant folding is gcc's; x86-64 does `float` and `double` in SSE2, never x87. clang builds and passes too once MinGW-w64's printf is used; it is not a CI configuration.
2. **On a MinGW-w64 compiler** (`$(CC) -dumpmachine` contains `-w64-`) the Makefile adds `-D__USE_MINGW_ANSI_STDIO=1` to every compile, programs included (`make print-cflags`), and links programs with `-static` (`make print-libs`), so a program runs with no MinGW-w64 DLL beside it. `compiler/src/util.h` checks qbooster's own printf-like functions as `gnu_printf` under MinGW-w64 gcc.
3. **The headless backend runs on Windows** through `runtime/backends/headless/win32.h`, which keeps the POSIX names: the performance counter and `GetSystemTimePreciseAsFileTime` for the clocks, a high-resolution waitable timer for sleeps, `localtime_s`, `_putenv_s`, `_fullpath`, `_mkdir`, `_fseeki64`, `GetModuleFileNameA` for the executable's path, and a wait for console input that polls a pipe with `PeekNamedPipe` and treats a file or the null device as ready. Standard input, output and error are put in binary mode, so a program's bytes are those it writes on Linux. The paths the backend reports (the current directory, the executable) use `/`, which Windows accepts and the runtime splits paths on. The libretro backend uses the same header; its cores are DLLs that export only the `retro_*` functions (libretro.h marks them `dllexport`), and the test frontend loads them with `LoadLibraryA`.
4. **What a program reports stays qb64pe-on-Linux's for now** (ADR-1036): `_OS$` is `[LINUX][64BIT]`, `$IF LINUX` holds and `$IF WIN` does not, and paths use `/`. qb64pe for Windows reports `[WINDOWS][64BIT]` and `\` (see Evidence); following qb64pe on Windows there, as ADR-1343 plans for the Windows column, is #365's.
5. **A new host property `posix-paths`** (`scripts/probe-platform.c`): an absolute path starts at `/`, `/dev/stdout` names standard output and an executable's name has no suffix. Every host but Windows has it. The lines of `cwd` and `environ` that depend on it moved to `cwd_root` and `environ_posix`, and `win_noconsole` and `win_noconsole_shown` carry it; every other line still runs on Windows. ADR-1036's rule that a case may not be skipped on x86-64 now applies to Linux x86-64, the reference: Windows x86-64 has neither `glibc-libm` (MinGW-w64's libm) nor `fine-sleep` (not measured) nor `posix-paths`.
6. **A `windows` CI job** on `windows-latest` in the "All checks pass" gate, no `continue-on-error`: MSYS2 UCRT64 through `msys2/setup-msys2` (pinned by commit, packages not updated), `core.autocrlf` off before the checkout (Git for Windows converts line endings by default, which would change every `.bas`, expected file and script), `MSYS=winsymlinks:nativestrict`, then the portability jobs' suites: `make WERROR=1`, `make test`, `make rt-test`, the cases host-driven, `make libretro-test`, and `make sss-game`, `make sss-render` and `make sss-playthrough`.

## Consequences

- qbooster, the runtime and programs build on Windows x86-64 with no warnings, and every conformance case runs there except the `glibc-libm`, `fine-sleep` and `posix-paths` ones.
- SSS's gameplay is checked on Windows against the same goldens and records as on Linux (ADR-1065 decision 2); the audio oracle and SSS's console tests are not run there, as on macOS.
- The sdl2 backend is not built on Windows yet; `make BACKEND=sdl2` there needs SDL2 from MSYS2 and a decision on the window and audio checks, left for a later issue.
- New dependencies, on the Windows runner only: MSYS2's `make`, `diffutils`, `git`, `util-linux` and `mingw-w64-ucrt-x86_64-gcc`. Nothing changes for Linux or macOS builds.
- A host-dependent difference found on Windows goes into a `requires` case only when it comes from the host as above; anything else is a bug to fix.

## Evidence

- Diagnostic runs on `feat/windows-344` (workflow `windows-diag.yml`, removed before the pull request): 49957708457 (gcc and clang, first port), 49959868432 (with MinGW-w64's printf and `posix-paths`).
- `runtime/backends/headless/win32.h`, `runtime/backends/headless/headless.c`, `runtime/backends/libretro/libretro.c`, `runtime/tests/libretro/frontend.c`, `scripts/libretro-core.sh`, `scripts/probe-platform.c`, `scripts/conformance.sh`, `Makefile`, `.github/workflows/ci.yml` (`windows`).
- Conformance: `cwd`, `cwd_root`, `environ`, `environ_posix`, `win_noconsole`, `win_noconsole_shown`.
- qb64pe 4.5.0's `func__os()` (`internal/c/libqb.cpp`: `[WINDOWS]` under `QB64_WINDOWS`) and `FS_PATH_SEPARATOR` (`internal/c/libqb/src/filesystem.cpp`: `\` on Windows).
