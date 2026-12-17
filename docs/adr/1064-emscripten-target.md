# ADR-1064: `make TARGET=wasm`: the runtime and programs for wasm32 under node, host-driven through JSPI or Asyncify with qbooster's exact `ASYNCIFY_ONLY` list

- **Status:** Accepted
- **Date:** 2026-12-16
- **Related:** #64 (this decision), #40 (M5), #63, #65, #66, #67; ADR-1036, ADR-1062, ADR-1083

## Context

ADR-1062 decided that browser builds come in two variants chosen at build time: a JSPI build and an Asyncify build. The Asyncify build is instrumented only where an exact `ASYNCIFY_ONLY` list written by qbooster says. #64 is the first step: Emscripten builds of the runtime and of generated programs, with every conformance case run under node.

Facts established while building it (Emscripten 7.0.5, node 26.15.0, in the dev image):

- **node runs JSPI without a flag.** Node 26.15.0 is V8 14.6. A `-sJSPI` build runs under plain `node`, which ADR-1062 had left unverified.
- **wasm32 has none of ADR-1036's three numeric host properties.** `scripts/probe-platform.c` built with emcc reports none of them:
  - `long double` is IEEE binary128 in software (`LDBL_MANT_DIG` 113), not the x87 80-bit type.
  - The C library is musl, not glibc: `_ASIN(2)` is a negative NaN there and a positive one with glibc.
  - The WebAssembly specification does not fix the sign of the NaN an invalid operation gives (core spec, "Numerics", NaN propagation: the result is a canonical or arithmetic NaN of either sign). V8 on x86-64 gives a negative NaN at run time, but clang folds `inf - inf` to a positive NaN at `-O2`. Measured with a scratch C file under emcc: the bytes are `248 255` at `-O0` and `248 127` at `-O2`.
- **Emscripten's fibers are not usable here.** `emscripten_fiber_*` is built on Asyncify and needs its legacy mode. A program that ends by unwinding with an exception, which is how `qbrt_plat_ctx_exit` works on every mechanism, leaves a fiber unfinished.
- **Binaryen inlines.** The optimiser runs before `--asyncify`, so some functions qbooster lists are gone from the module by then. Binaryen warns about each one: `Asyncify onlylist contained a non-existing function name`. An inlined function's code lives in its callers, which reach the yield through it and are listed themselves.
- **Emscripten names the `.wasm` file after the output, less its extension.** `-o T/x.host` and `-o T/x.straight` both write `T/x.wasm`, so the second link silently replaces the first's module.
- **Sleeping busy-waits.** Without pthreads, `nanosleep` ends in `emscripten_thread_sleep`, a loop on `emscripten_get_now` (`system/lib/pthread/library_pthread_stub.c`).
- **Streams on pipes look seekable.** Under `NODERAWFS`, a stream opened on a pipe (`OPEN "/dev/stdout"` with stdout piped) is marked seekable. Its first write then fails with ESPIPE.
- **`select()` suspends.** Emscripten's `select()` is `poll()`, which goes through `__syscall_poll`, an import marked `__async: 'auto'` (`src/lib/libsyscall.js`); under Asyncify and JSPI it returns a Promise even for a zero timeout. Only `poll()` with a zero timeout takes `__syscall_poll_nonblocking`, a plain import (`system/lib/libc/musl/src/select/poll.c`).

## Decision

1. **Toolchain in the image.** Emscripten 7.0.5 and node 26.15.0 are installed in the dev image's `emscripten` stage (`FROM dev`, ADR-1083 point 7), by `tools/container/install-emscripten-image.sh`.
   - Both are pinned by version and SHA-256.
   - Emscripten's system-library cache is built for the project's flags at image build time, then frozen.
   - Nothing is installed on a host: `QBOOSTER_DEV_TARGET=emscripten scripts/dev.sh CMD...`.
2. **`make TARGET=wasm`** builds the runtime with emcc into `build/wasm/libqbrt-<mechanism>.a`, alongside the native `TARGET=native` (the default).
   - The flags are the project's: C99, `-Wall -Wextra`, `-ffp-contract=off`, `-fwrapv`, `-O2`.
   - The backend is headless, with no HTTP (`BACKEND` and `HTTP` other than the defaults are refused; ADR-1066 added `BACKEND=browser`, whose HTTP is fetch, ADR-1067).
   - `build/qbooster` is always native.
   - Programs link with `make -s print-libs`:
     - `NODERAWFS`: files and fds 0 to 2 are the host's, so a program's console and files behave as natively;
     - `NODE_HOST_ENV`: `ENVIRON$` reads the process environment;
     - `EXIT_RUNTIME`;
     - an 8 MiB main stack, a growable heap;
     - `runtime/backends/emscripten/pre.js`, which marks streams on pipes, sockets and character devices unseekable, as the kernel does natively.
   - `make -s print-cc` and `make -s print-target` (`native`, `wasm-jspi`, `wasm-asyncify`) let the scripts build and run for the target. Executables have no extension: node runs `NAME`, which loads `NAME.wasm`.
3. **Programs run host-driven, on one of two mechanisms chosen at build time** (`WASM=jspi`, the default, or `WASM=asyncify`). In both, `runtime/backends/emscripten/ctx.c` gives the program a stack of its own in linear memory, and the JS half switches the stack pointer and limits between host and program. `qbrt_plat_ctx_exit` throws a token that the resume catches, so a program ends from any depth without an unwind path.
   - **JSPI** (`ctx_jspi.js`):
     - `qbrt_plat_ctx_resume` and `qbrt_plat_ctx_yield` are suspending imports;
     - `main` and `qbrt_em_program` are promising exports;
     - the host and the program are two JSPI stacks;
     - the code is not instrumented.
   - **Asyncify** (`ctx_asyncify.js`):
     - The program runs nested on the host's call stack: resume calls into `qbrt_em_program`.
     - A yield unwinds only the program's frames into a 1 MiB buffer and returns to the host.
     - The next resume rewinds them.
     - Only functions on a path to the yield are instrumented: the list qbooster writes.
   - The test targets export `QBRT_EXEC=host` under `TARGET=wasm` unless `EXEC=straight` is given. These are the mechanisms #66's browser page will step; straight-through still works under node.
4. **qbooster writes the exact list.** `qbooster --asyncify-list LIST` (`compiler/src/asyncify.c`) writes, beside the C, every function that can reach the yield import:
   - the program's own functions whose direct calls reach a yielding runtime call (a fixed point over the C it wrote);
   - when the program's ON ERROR handler can yield, `qbrt_check`, which re-enters the module through `qbrt_set_error_entry`'s pointer;
   - the runtime's path from each yielding call to `qbrt_yield`, from a table in `asyncify.c`;
   - `qbrt_em_program`, `program_entry`, `qbrt_end`, `qbrt_wait_input` and `qbrt_yield`.

   `qbooster --asyncify-runtime` prints the runtime part for every yielding call. `scripts/asyncify-link.sh LIST emcc ...` links with `-sASYNCIFY_ONLY=@LIST`. It accepts Binaryen's warnings about listed names that were inlined away, and only those, recording them in `LIST.gone`. Any other output fails the link, as for every compile in the suite.
5. **The list is checked against Binaryen.** `scripts/asyncify-check.sh` links at `-O0`, so nothing is inlined, with `ASYNCIFY_ADVISE` and `ASYNCIFY_IGNORE_INDIRECT`. Binaryen then names every function that can reach the yield import through direct calls.
   - For the runtime archive (whole, every function exported), Binaryen's set must equal `qbooster --asyncify-runtime`. Exceptions: `main`, which reaches `qbrt_end` only straight through, and `qbrt_em_program`, which reaches the program through a pointer.
   - For every conformance case, with and without `--watchdog`, Binaryen's set must be contained in qbooster's list. qbooster's list may be larger: the pointer calls Binaryen ignores.
   - A runtime function that starts to yield fails this check until the table follows.
6. **Host properties.**
   - wasm32 has none of the three properties, so the `requires` cases are skipped: `big_unsigned_float_x87`, `const_float_exp_x87`, `const_redef_float_x87`, `cv_float`, `mk_float`, `print_using_float_x87` (x87-long-double), `exp_log_libm`, `math_libm` (glibc-libm) and `mk_nan` (x86-default-nan).
   - `PRINT _ASIN(2)` moved from `math_funcs` to `math_libm`, re-blessed from qb64pe 4.5.0. It is a libm NaN, positive with glibc and negative with musl, and only its sign differs.
   - `probe-platform.c` does not report `x86-default-nan` on wasm, because the wasm specification leaves the sign open.
   - It does report `fine-sleep` (ADR-1209) under Emscripten. emcc defines `__EMSCRIPTEN__` and `__unix__` but not `__linux__`. Without pthreads its sleep waits in a loop on the clock, and `limit_rate` passed under node with both mechanisms.
7. **`_FLOAT` on wasm32** is `long double`, which there is binary128 in software. It has 113 mantissa bits against x87's 64, and the same 15-bit exponent.
   - `_FLOAT` arithmetic and conversion are exact IEEE binary128, so wherever qb64pe's x86-64 output shows the 64-bit rounding, wasm differs. Examples: `_CV(_FLOAT, _MK$(_FLOAT, 0.1)) = 0.1##`, the digits of `_FLOAT` constants, `_MK$(_FLOAT, x)`.
   - That is ADR-1036's fourth cause, as on Linux arm64. The affected lines are in the `x87-long-double` cases.
   - Every `_FLOAT` operation is a libcall (`__addtf3` and the like), much slower than `double`.
   - Emulating the x87 format belongs to #65, as ADR-1036 says.
8. **`_OS$` is `[LINUX][64BIT]` on wasm32.** qbooster translates on its 64-bit host, so `$IF 64BIT` holds and `_OFFSET` is 64 bits in the generated C. The runtime reports the same, rather than letting the C `long` (32 bits on wasm32) decide (`environ`).
9. **Run limit.** Under `TARGET=wasm` the run limit of `conformance.sh`, `rt-test.sh`, `host-test.sh`, `headless-output-test.sh`, `headless-input-test.sh` and `pad-test.sh` defaults to 30 s instead of 10 s. Node's start and compile come on top of wasm's own speed: `gfx_pset` takes 0.9 s natively and 3.3 s under node, and exceeded 10 s with 8 cases at once. `QBOOSTER_RUN_TIMEOUT` still overrides it.
10. **Tests.** `make TARGET=wasm WASM=... test` runs:
    - `headless-output-test.sh`, `headless-input-test.sh`, `pad-test.sh` and `host-test.sh`, for the target;
    - `conformance.sh`, every case of every kind, under node.

    The script-only tests do not depend on the target and run in the native targets only: `adr-index`, `lock-test`, `merge-pr-test`, `bless-test`, `sss-tests-test`. `make TARGET=wasm rt-test` builds and runs the C drivers. CI's `wasm` job runs both mechanisms in the `emscripten` image, with warnings as errors:
    - `make test`, `make rt-test`, and `make test` again in the stress setting (`QBRT_POLL_BUDGET_NS=0`, `WATCHDOG=1`), each under node;
    - in the Asyncify leg, also `asyncify-check.sh` with and without `--watchdog`. It gates like every job.

    Since ADR-1355 these run as parallel jobs of the `wasm` matrix, one per part of `make test` (`PART=cases`, the same in the stress setting, `PART=split` in both settings, `PART=scripts` in both settings with `rt-test`) and mechanism, and one for `asyncify-check.sh`.

## Consequences

- Expected output is unchanged: every case that runs on wasm32 gives qb64pe's x86-64 bytes under node with both mechanisms. A difference is a bug or a declared host property, never a re-bless.
- The Asyncify build costs one list per program. qbooster writes it, and the check keeps the runtime table honest. A runtime change that makes a function yield must update the table in `compiler/src/asyncify.c`.
- A list that misses a function fails silently. Merging main's mouse and `INKEY$` input, which routed the key, mouse and device reads through `qbrt_input_pump`, left that path out of the table. `runtime/tests/host/order` then ended at its `_KEYHIT` with status 0 instead of continuing. `asyncify-check.sh` named every missing function, which is why it runs in CI. The same happened with `SLEEP`'s key check (`qbrt_sleep_break`, which also polls input). At poll budget 0, `win_sleep_key` printed ` 0` for "SLEEP 1 across a release" and exited 0. Built with the full list, it matched; built with the same list less `qbrt_sleep_break`, it failed again.
- The console-line check of ADR-1223 called `select()` on descriptor 0 from inside the program's context. Under Asyncify the first check began Emscripten's own unwind through frames the list does not instrument: seven of the host handshake cases (`end` and the `input_*` cases) printed `step poll` and stopped with `Aborted(invalid state: 1)`, and `asyncify-check.sh` reported `select`, `emscripten_select`, `in_fill` and `qbrt_plat_console_line_ready`. Under `__EMSCRIPTEN__` the headless backend checks with `__syscall_poll_nonblocking` instead and does not keep the check's wait: under node a synchronous wait could only busy-wait, so a program waiting for a line at a terminal under the desktop host loop spins as its other waits do. Nothing that suspends may be called from the program's context; that is not a table entry to add, since Emscripten's unwind would not stop at the program's frames.
- Waits busy-wait under node (Emscripten's `nanosleep` without pthreads). The desktop host loop, compiled for wasm, waits that way. The browser host of #66 will wait through `requestAnimationFrame` and timers instead (done: ADR-1066).
- SSS's game is not playable on wasm here: it needs the window, input and audio of #66 and #67. ADR-1066 builds it for a web page. Its headless render scenes and scripted runs are checked under node in CI's `wasm-sss` job (#299, ADR-1065).
- `TARGET=wasm` has no HTTP and no sdl2 backend; those are #67 and #66 (done for the page: HTTP through fetch, ADR-1067).

## Evidence

- Dev image `localhost/qbooster-dev:<tag>-emscripten`: `emcc --version` reports `7.0.5 (8a4769663e53a3b44b1da03809cb079b45e032a4)` (the emsdk release build 0c579737e35d4ae5609d3984dbda51ac113f7dff), `node --version` reports `v26.15.0`.
- `QBOOSTER_DEV_TARGET=emscripten scripts/dev.sh make TARGET=wasm WASM=jspi test JOBS=8` and the same with `WASM=asyncify`:
  - `headless-output-test`, `headless-input-test`, `pad-test` and `host-test` (8 of 8) pass;
  - conformance: 627 passed, 0 failed, 9 skipped (the `requires` cases above);
  - `rt-test`: 1 passed;
  - in the stress setting (`QBRT_POLL_BUDGET_NS=0`, `WATCHDOG=1`) the same.
- Before the fixes above, the build without a context mechanism ran straight through with 431 passed, 5 failed and 6 skipped:
  - `environ`: `COMMAND$(0)` ended in `.js`, and `_OS$` said `[32BIT]`;
  - `math_funcs`: `_ASIN(2)` printed `-nan`;
  - `win_noconsole` and `win_noconsole_shown`: ESPIPE on `/dev/stdout`;
  - `mk_nan`, then not yet skipped.

  Under Asyncify `gfx_pset` once exceeded the 10 s limit with 8 cases at once; alone it took 4.7 s under Asyncify and 4.6 s under JSPI.
- Sizes, speeds and the cost of a hand-over: ADR-1062, implementation note (#64).
- `scripts/asyncify-check.sh` and `--watchdog`: runtime set equal (32 functions); 322 of 322 cases covered in each mode.
- `scripts/probe-platform.c` under emcc: `fine-sleep` only; `wasm32`.
- WebAssembly core specification, "Numerics" (webassembly.github.io/spec/core/exec/numerics.html, fetched 2026-12-15); Emscripten `system/lib/pthread/library_pthread_stub.c` (`emscripten_thread_sleep`) and `system/lib/libc/musl/src/time/clock_nanosleep.c` in the pinned release.
