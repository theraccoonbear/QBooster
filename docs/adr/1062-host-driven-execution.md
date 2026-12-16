# ADR-1062: Host-driven execution: the program yields through a runtime call; the stack is switched per host, the generated C is unchanged

- **Status:** Accepted
- **Date:** 2026-12-15
- **Related:** #62 (this decision), #40 (M5), #63, #64, #66, #67, #69, #72, #73, #60 (bench); ADR-0006, ADR-0008, ADR-0012, ADR-0017, ADR-1015, ADR-1129

## Context

Today the program runs straight through: `main()` (`runtime/core/qbrt_main.c`) calls `qbrt_program()`, which calls `qb_main()`, and `_DISPLAY` (`qbrt_display()` in `runtime/gfx/qbrt_image.c`) calls `qbrt_plat_present_frame()` and returns. Browsers, libretro and mobile shells own the main loop: they call the program once per frame and expect it to return. `platform.h` has announced since M1 that the program "will run as a coroutine that yields at _DISPLAY". This ADR decides how.

### What the generated C looks like (the thing to make resumable)

From `build/qbooster` on a probe with a SUB, a recursive FUNCTION, GOSUB, ON ERROR and `_DISPLAY` inside a FUNCTION:

- Module code is `static void qb_main(void)`; module variables are C globals (`V_X_S`), FOR state is file-static (`for_value1`).
- Each SUB/FUNCTION is one C function. Locals and TYPE locals are C locals (ADR-0017: "A TYPE local lives on the C stack; E3D_Mesh is about 300 KB"); STATIC locals are C statics; parameters are pointers, and a converted argument is a compound literal in the caller's frame: `F_FIB(&(int16_t){((*P_N_I) - 1)})` (ADR-0008).
- FUNCTION calls sit inside expressions: `qbrt_print(F_F(&V_I_S))`; ADR-1129 orders them with evaluation temporaries (`qbt1 = F_FIB(...), (qbt1 + F_FIB(...))`).
- Every function takes `qbm = qbrt_tmp_mark()` and frees statement temporaries after each statement (ADR-0008).
- After each statement, `if (qbrt_new_error) qbrt_check(...)`; with a handler, `qbrt_check()` calls `qb_main()` again through a function pointer (`qbrt_set_error_entry`), nested under whatever SUB was running, and RESUME NEXT returns from that nested call (ADR-0006).
- GOSUB pushes a number on one runtime stack and RETURN switches over the function's return points (ADR-0012).
- `_MEM(variable)` takes the address of a local and ties it to a scope lock made at entry and freed at exit (ADR-1015).
- END, SYSTEM and unhandled errors call `exit()` from wherever they are (`qbrt_main.c`, `qbrt_error.c`); critical allocation failures `abort()`.

QB64 has no function pointers, so which SUBs and FUNCTIONs can reach a yield is an exact static call-graph closure, except the error-handler re-entry, which can start module code under any procedure.

### Where SSS yields (pinned commit `f360ad9`, `sss.ref`)

| Site | Construct | Notes |
|---|---|---|
| `sss.bas:370-371` | `_LIMIT 60` then `_DISPLAY` at the end of the module-level `DO ... LOOP` (269-374) | the frame loop; at depth 0 |
| `src/sys/http.bas:193-199` `HTTP_Flush` | `DO WHILE ... AND (TIMER - t0 < secs): HTTP_Pump: _DELAY 0.01: LOOP` | a busy-wait; called only from `GAME_Quit` (`game.bas:257`, from `sss.bas:273` and `title.bas:100`), before `SYSTEM` |
| `src/state/options.bas:97`, `remaplogic.bas:201` | `DO WHILE KEY_Hit& <> 0 : LOOP` | drains the key buffer; ends by itself |
| `src/2d/backdropdraw.bas:196` | `DO WHILE _MOUSEINPUT : LOOP` | drains the mouse queue; ends by itself |
| `src/3d/input.bas`, `src/sys/inputscript.bas` | `_KEYDOWN`, `_KEYHIT`, `_DEVICEINPUT` | read once per frame from the frame loop |
| `sss.bas:354`, `src/audio/music.bas:870` | `_SNDRAWLEN` | audio fill and the speech lock |
| `debug.bas`, `bench.bas`, `rng.bas`, `speech.bas`, `telemetry.bas` | `TIMER` | measurements and seeds, no waiting |

No `SLEEP`, console `INPUT` or `INKEY$` in the game sources (`tools/` has them). So SSS yields at depth 0, plus once inside `HTTP_Flush` at exit.

### Constructs that can reach a yield

qbooster implements today: `_DISPLAY`, `_DELAY`, `INKEY$`, `_KEYHIT`, `_KEYDOWN`, `TIMER`, `_SNDRAWLEN`, the END prompt. Not implemented yet (checked with `build/qbooster` on one-line probes): `_LIMIT` ("SUB '_LIMIT' is not defined"), `SLEEP` ("unsupported statement"), console `INPUT`/`LINE INPUT` ("not supported yet"), `_MOUSEINPUT`.

A loop that waits must read something that changes from outside: time, input, audio, the network, a file. Each of those reads is a runtime call. A loop that reads none of them is computation and ends by itself, or never ends in qb64pe either.

## Options

Each option is assessed against the generated C above. Measurements: throwaway C under `build/proto/` (not committed), compiled with `-std=c99 -Wall -Wextra -ffp-contract=off -fno-fast-math -fwrapv -O2`, GCC 16.2.1, on the i7-6700 reference machine, pinned with `taskset`, 21 runs, median. The runtime stand-ins (`proto_pset`, `proto_present`) are in a separate translation unit, as `libqbrt.a` is to generated code.

### (a) qbooster emits resumable code (a state machine per yield-reachable procedure)

Every SUB/FUNCTION in the yield closure becomes `int F(frame *f)`: locals, parameters, compound-literal arguments, evaluation temporaries and `qbm` move into a frame; the body starts with `switch (f->pc)` that jumps to the label after the call that yielded; a call to a yielding procedure becomes `if (F(child)) { f->pc = N; return YIELD; } rN:`. Frames come from a LIFO frame stack (recursion works); `qb_main` keeps its globals and needs only the resume switch.

- **Portability:** the best: plain C99, every target, one mechanism.
- **Generated-code cost** (measured, `build/proto/sm.c`): a recursive FUNCTION in the closure (`fib(32)`, every call transformed): 15.1 ms straight, 25.3 ms resumable (+67 %). A SUB in the closure whose hot loop calls the runtime per pixel (320x240, 600 frames): 146.0 / 143.0 / 148.1 ms straight / locals in the frame / locals cached in C locals between yields: no difference beyond noise. Procedures outside the closure are unchanged. For SSS the closure is the module code plus `GAME_Quit` and `HTTP_Flush`, so SSS itself would hardly pay; a program that calls `_DISPLAY` from inside a recursive renderer would.
- **Recursion:** frames on the frame stack. They must never move: `_MEM(local)` (ADR-1015) and by-reference parameters (ADR-0008) hold addresses into them.
- **Expressions:** a yield-reachable FUNCTION called inside an expression (`PRINT f$(i)` where `f$` calls `_DISPLAY`) forces the expression to be split at that call, its earlier operands and string temporaries saved in the frame, in ADR-1129's order. This is the largest part of the change and the riskiest for conformance.
- **GOSUB:** already one runtime stack and a switch (ADR-0012); compatible.
- **ON ERROR:** `qbrt_check()` re-enters `qb_main()` under any procedure (ADR-0006). If handler code can yield, every procedure that can raise an error, which is every procedure, joins the closure. Otherwise the handler must be proven yield-free, and the handler region of module code is not delimited (GOTO may leave it).
- **END/SYSTEM/errors:** `exit()` deep inside is wrong for libretro and the browser; every procedure that can reach END or an unhandled error would need an unwind path.
- **Poll points:** every procedure that reads `TIMER`, `INKEY$`, `_KEYHIT`, etc. joins the closure, which widens it from "the procedures that display" to "most of the input and timing code".
- **Debuggability:** worse: locals become `f->x`, control flow goes through the resume switch.
- **Size:** large: call-graph closure, frame layout, expression splitting, a resume switch per function, unwind paths for END and errors, and an error-handler policy. Estimated well beyond #63's 3 story points.

### (b) Stackful: the program runs on its own stack, switched per host

The generated C is unchanged. A runtime call `qbrt_yield()` switches from the program's stack to the host's and back.

- **POSIX `ucontext`:** works on glibc Linux; measured 2.0 µs per resume-and-yield round trip (`build/proto/sw.c`; glibc's `swapcontext` also saves and restores the signal mask). Not available on Android: bionic's symbol map (`libc/libc.map.txt` on `main`, fetched 2026-12-15) exports `setjmp`, `_setjmp`, `sigsetjmp` and `pthread_create` but none of `getcontext`, `makecontext`, `setcontext`, `swapcontext`. On Apple platforms deprecated as unsupported: Apple's `libplatform/include/ucontext.h` declares each as `__API_DEPRECATED("No longer supported", macos(10.5, 10.6))` and has `#error The deprecated ucontext routines require _XOPEN_SOURCE to be defined`. Removed from POSIX: man7 `makecontext(3)`: "Removed in POSIX.1-2008, citing portability issues, and recommending that applications be rewritten to use POSIX threads instead." AddressSanitizer needs the switch annotated: GCC's `sanitizer/common_interface_defs.h` says "Before switching to a different stack, you must call `__sanitizer_start_switch_fiber()`" and, on the new stack, `__sanitizer_finish_switch_fiber()`.
- **Windows fibers:** available on Windows (not verified this session; no Windows target is planned in M5).
- **Emscripten Asyncify** (emscripten.org "Asyncify", fetched 2026-12-15): "Asyncify adds overhead, both code size and slowness, because it instruments code to allow unwinding and rewinding." "That overhead is usually not extreme, something like 50% or so." The overhead can be confined: "ASYNCIFY_ONLY is a list of the only functions that can unwind the stack." qbooster can write that list exactly (the static closure above plus the runtime functions on the path to the yield import and the error re-entry through `qbrt_set_error_entry`'s function pointer, which Asyncify must otherwise treat as an unknown indirect call). Emscripten fibers are built on it: "Fibers are implemented with Asynchronous Code, so you must link your program with ASYNCIFY if you intend to use them." Not measured: emsdk is not installed on the development host (#64).
- **Emscripten JSPI** (same page): "Uses the VM's support for JavaScript Promise Integration (JSPI) for interacting with async JavaScript. The code size will remain the same." and "with JSPI, the async imports and exports must be explicitly set using JSPI_IMPORTS and JSPI_EXPORTS settings." Cost (v8.dev "JavaScript Promise Integration", published 2024-07-01): "the mechanisms used when suspending and resuming WebAssembly modules are essentially constant time" and, in its demo, "the actual cost of a JSPI'd function is approximately 1μs". Support (web-features explorer, `wasm-jspi`, fetched 2026-12-15): "Newly Available (since 2026-09-14)"; Chrome 137 and Edge 137 (2025-05), Firefox 153 (2026-07-21), Safari 27 and Safari on iOS 27 (2026-09-14).
- **libretro's libco:** `libretro-common/libco/` has per-architecture switchers (`amd64.c`, `aarch64.c`, `armeabi.c`, `x86.c`, `ppc.c`, ...) and `ucontext.c`, `sjlj.c`, `fiber.c` fallbacks (directory listing fetched 2026-12-15). It would be vendored code with assembly in a backend; it is not adopted (see "Questions settled at acceptance").
- **Generated-code cost:** none outside Asyncify (where the list confines it).
- **Recursion, GOSUB, ON ERROR, STATIC, temporaries, `_MEM`:** unchanged, because nothing in the generated code changes; all their state is either on the program's stack or in runtime globals, and the host does not touch it between yields.
- **Stack size:** the program's stack is allocated by the runtime and must be large (TYPE locals of 300 KB live on it, ADR-0017).
- **Debuggability:** gdb sees ordinary frames on a stack it does not start from; ASan needs the annotations above.
- **Size:** small in the runtime per mechanism; the mechanisms differ per host.

### (c) Threads: the program on its own thread, strict alternation with the host

The generated C is unchanged. The host thread resumes the program thread and waits; the program thread runs to its next yield, hands control back and waits. Exactly one of the two runs at a time, so runtime state needs no locks; the mutex hand-over orders memory.

- **Cost** (measured, `build/proto/sw.c`, mutex and two condition variables): 9.8 to 11.7 µs per resume-and-yield round trip; at 60 frames per second that is under 0.1 % of a 16.7 ms frame. Generated-code cost: none.
- **Portability:** POSIX threads on Linux, macOS, iOS and Android (bionic exports `pthread_create`); Win32 threads on Windows. Not the browser: Emscripten "Pthreads" (fetched 2026-12-15): browsers gate SharedArrayBuffer "behind Cross Origin Opener Policy (COOP) and Cross Origin Embedder Policy (COEP) headers. Pthreads code will not work in deployed environment unless these headers are correctly set", and "The Web API for atomics does not allow blocking on the main thread".
- **libretro** (docs.libretro.com "Developing cores", fetched 2026-12-15): "The libretro API does not make guarantees about thread safety." "If a core is multi-threaded then the core developer is responsible for thread safety when making libretro API calls." "It is discouraged to do libretro API calls outside of `retro_run()` i.e. outside of the main thread." and `retro_run` "will perform its inner functionality for one video frame". With strict alternation the program thread only stages frames, samples and input state; `retro_run` on the frontend's thread makes every libretro call.
- **Mobile and macOS UI:** the same rule: the program thread never calls the window system; the host thread presents the staged frame.
- **Recursion, GOSUB, ON ERROR, STATIC, temporaries, `_MEM`:** unchanged, as in (b).
- **Stack size:** set with `pthread_attr_setstacksize` (the prototype uses 64 MiB without trouble on Linux); default sizes of secondary threads on Apple platforms and Android are smaller (unverified this session), so the size is always set explicitly.
- **Debuggability:** the best of the switching options: ordinary threads, which gdb, ASan, UBSan and ThreadSanitizer all understand without annotations.
- **Busy loops:** the host thread can also stop waiting after a deadline and keep its own loop alive while a long computation runs (an option, not the default, because it gives up strict alternation for input state).
- **Size:** small: one handshake module and the host loop.

### (d) Other options considered

- **Restrict where yields may appear** (only module-level `_DISPLAY`, as SSS does), making (a) a resume switch in `qb_main` only. Cheap, but changes which programs work; SSS's own `HTTP_Flush` already yields inside a SUB. Rejected as a general model; it remains a cheap special case of (a).
- **Run straight through where the host allows it:** SDL on desktop needs no inversion. On iOS the SDL README says "Game Center integration might require that you break up your main loop in order to yield control back to the system" and describes `SDL_iPhoneSetAnimationCallback` with "you have to return from main() to let the Cocoa event loop run" (wiki.libsdl.org `SDL2/README-ios`, fetched 2026-12-15), so a plain loop is at least not the documented iOS shape; whether SDL runs `SDL_main` on its own thread on Android was not established from the fetched `SDL2/README-android` (unverified). Not relied on.
- **A separate process** with frames over a pipe: no browser, no libretro, no iOS. Rejected.
- **Emscripten `emscripten_set_main_loop` with `simulate_infinite_loop`:** inverts only the outermost loop and needs the same Asyncify/JSPI to suspend inside it. Not a separate option.

## Decision

1. **The generated C does not change.** The runtime gains one internal call, `qbrt_yield(kind)`, made at the yield points below. Which stack is switched, and how, is chosen per host behind `platform.h`. Option (a) is not adopted; it stays the fallback for a host that has neither threads nor stack switching.
2. **Execution mechanisms, per host:**
   - desktop host-driven mode (headless and SDL2, #63), mobile (#72, #73) and libretro (#69): (c), a program thread with a strict handshake (exactly one of the program thread and the host thread runs at a time);
   - browser and node (#64, #66, #67): two builds of the same program, selected at build time: a JSPI build and an Asyncify build. The Asyncify build is instrumented only where qbooster says: qbooster writes the exact `ASYNCIFY_ONLY` list (the yield closure of the program's procedures, the runtime functions on the path to the yield import, and the error re-entry through `qbrt_set_error_entry`). The JSPI build is the default. Browsers released before JSPI support (Baseline only since 2026-09-14) are supported through the Asyncify build: the HTML page feature-detects JSPI and loads the JSPI build when it is present and the Asyncify build otherwise. The check is V8's documented one for the current JSPI API, `WebAssembly.Suspending != undefined` (v8.dev "WebAssembly JSPI has a new API": "the `newAPI` function returns true if the new JSPI API is enabled");
   - straight-through mode (the default on desktop, and what CI tests today): no mechanism; `qbrt_yield` does what the runtime does now (present, sleep) and returns.
   `ucontext` is not used: it is absent from bionic, unsupported on Apple platforms, removed from POSIX, and needs sanitizer annotations; threads cost 10 µs more per frame and need none of that.
   libco is not vendored: libretro uses the thread mechanism. This is revisited only if a libretro target that has no threads is actually taken on.
3. **Yield points** (`qbrt_yield` kinds):
   - *frame*: `_DISPLAY` presents (as today) and then yields, also under `$SCREENHIDE`, where it presents nothing;
   - *wait*: `_DELAY`, `SLEEP`, `_LIMIT`, console `INPUT`/`LINE INPUT` and the END prompt yield without a frame until their condition holds (time reached, key or line available). `_LIMIT` yields only while the program is ahead of its rate, so `_LIMIT 60: _DISPLAY` on a 60 Hz host costs one host frame, not two;
   - *poll*: `INKEY$`, `_KEYHIT`, `_KEYDOWN`, `_DEVICEINPUT`, `_MOUSEINPUT`, the device functions, `TIMER`, `_SNDRAWLEN` and the HTTP poll yield only when the time since the last yield exceeds a budget. The budget defaults to one host frame; the host can override it through the host entry (item 4), for example a smaller budget for a responsive shell or zero for the yield-at-every-poll stress setting. With automatic display on (no `_DISPLAY` yet), a poll yield presents the display page, as qb64pe's automatic display does. Measured cost of the check: one `clock_gettime` read, 16 to 20 ns.
   A program with a busy-wait loop and no `_DISPLAY` therefore still returns to the host about once per host frame, because the loop must read time, input or audio to end. SSS's drain loops (`DO WHILE KEY_Hit& <> 0 : LOOP`, `DO WHILE _MOUSEINPUT : LOOP`) do not yield at all unless they run past the budget, and `HTTP_Flush` yields at its `_DELAY`.
   A loop that reads nothing external is not interrupted: with the cooperative mechanisms (JSPI, Asyncify) it blocks the host for as long as it runs. For those loops a watchdog is specified and implemented, off by default and enabled on request (a qbooster option, named in #63): the emitter puts a budget-counter decrement on every loop back-edge (DO, WHILE, FOR, and backward GOTO), and when the counter runs out the runtime checks the poll budget and makes a poll yield. Without the option the emitted C has no back-edge check. Cost (measured: no measurable cost in a tight float loop, 45.5 vs 45.0 ms; 5 to 10 % in a loop that calls the runtime per pixel: 33.9 vs 37.4 ms and 36.1 vs 37.8 ms in two runs, `build/proto/be.c`).
4. **`platform.h` change:** a host entry for host-driven backends: start the program, set the poll budget, `step` (run until the next yield, report frame, wait with its deadline, or finished with the exit code), and stop; and the mechanism's side of `qbrt_yield`. END, SYSTEM and unhandled errors in host-driven mode end the program by reporting "finished" to the host instead of calling `exit()`; the program's context is never resumed. `abort()` on critical errors stays.
5. **Program-visible behaviour does not change.** Between yields the host only presents staged frames, plays staged audio and stages input; it calls no `qbrt_*` program function. Every conformance case, the SSS ratchet, the audio oracle, the render harness and the playthrough must give the same bytes in both modes.

## Consequences

- Hot code pays nothing in any mode: the generated C is the C measured by the bench today. The per-frame cost is one hand-over (about 10 µs with threads, about 1 µs with JSPI by V8's account, unmeasured here).
- Four mechanisms (none, thread, JSPI, Asyncify) instead of one. Desktop host-driven mode exercises the thread mechanism that libretro and mobile ship; the two browser builds are tested under node in #64 (whether the pinned node version runs JSPI without a flag is unverified; the Emscripten page shows `node --experimental-wasm-stack-switching`). A state-machine transform would have tested one mechanism everywhere, at the costs listed under (a).
- The program thread's stack size is set by the runtime (proposed 64 MiB, reserved, not committed), as is the wasm stack for JSPI (Emscripten's default stack size unverified).
- Host-driven mode is a test-matrix dimension: CI runs `make test`, `make rt-test`, `make sss-test`, the render harness (#49) and the playthrough (#52) in both modes, plus ASan, UBSan and TSan runs in host-driven mode (#63).
- Input arrives at yields in host-driven mode. A program that reads input in a loop without `_DISPLAY` still sees it at the poll budget; a program that never yields and never reads input never needed it.
- JSPI's browser support became Baseline on 2026-09-14, so older browsers get the Asyncify build. Every web release ships both builds and the page picks one; the Asyncify build is larger and slower where it is instrumented (Emscripten's estimate: "something like 50% or so"), confined by the `ASYNCIFY_ONLY` list. Its actual size and speed against the JSPI build are measured in #64 (unmeasured here: emsdk is not installed on the development host).
- The back-edge watchdog is a qbooster option that is off by default, so the default emitted C, and its performance, are unchanged; with it on, a loop that calls the runtime per iteration costs 5 to 10 % more (measured above).

### Incremental plan

1. **#63 (desktop, 3 SP):** add `qbrt_yield` at the implemented yield points (`_DISPLAY`, `_DELAY`, the END prompt; poll at `INKEY$`, `_KEYHIT`, `_KEYDOWN`, `TIMER`, `_SNDRAWLEN`); the `platform.h` host entry; the thread mechanism in a backend-side file (POSIX threads, outside `runtime/core`, `gfx`, `snd`, `math`); "finished" instead of `exit()` in host-driven mode; the poll budget (default one host frame, set by the host); the opt-in back-edge watchdog in the emitter, with a run of `make test` with it on. Selected by a flag (build or environment variable, decided in #63); straight-through stays the default. A stress setting with a zero poll budget (yield at every poll point) finds runtime state that does not survive a yield. Proof: `make test`, `make rt-test`, `make sss-test`, the audio oracle, render harness and playthrough byte-identical in both modes; sanitizer runs clean. #60's bench in both modes on the reference machine records the frame-time impact.
2. **#64 (Emscripten):** straight-through under node first, as scoped; then both host-driven builds, chosen at build time: the JSPI mechanism, and the Asyncify mechanism with the `ASYNCIFY_ONLY` list qbooster writes for the program (a qbooster output alongside the C). `make test` runs under node with each build; code size and speed of the two are measured and recorded.
3. **#66 (browser, canvas and input):** the page feature-detects JSPI (`WebAssembly.Suspending`) and loads the JSPI build, or the Asyncify build when JSPI is missing; `requestAnimationFrame` steps the program in either. Checked by a person in a current browser with each build (the Asyncify build forced, for example through a page parameter).
4. **#67 (browser audio, storage, HTTP):** the backend code is shared by both builds; the audio, storage and `fetch` paths are checked with each.
5. **#69 (libretro):** `retro_run` steps the program to its next frame yield (waits included) and makes every libretro call itself from staged data, on the thread mechanism; no libco.
6. **#72, #73 (mobile):** the thread mechanism under the platform's own loop.
7. New yield constructs (`_LIMIT`, `SLEEP`, console `INPUT`, `_MOUSEINPUT`) take their yield kind when they are implemented, each with its conformance cases.

### Questions settled at acceptance

- Desktop host-driven mode: a program thread with a strict handshake, not `ucontext` (which is about 8 µs per frame faster on Linux but unusable on Android and Apple platforms).
- libretro: threads only; no vendored libco until a libretro target without threads is taken on.
- Back-edge watchdog: specified and implemented, off by default, enabled on request.
- Poll budget: one host frame by default; the host can override it.
- Browser: both a JSPI build and an Asyncify build (with qbooster's exact `ASYNCIFY_ONLY` list), selected at build time; JSPI is the default and the page falls back to the Asyncify build when it does not detect JSPI, so browsers released before JSPI support keep working.

## Evidence

- Generated code: `build/qbooster` on a probe with a SUB, a recursive FUNCTION, GOSUB, ON ERROR and `_DISPLAY` in a FUNCTION; `runtime/core/qbrt_main.c`, `qbrt_error.c` (`qbrt_check`, `exit(1)`), `runtime/gfx/qbrt_image.c` (`qbrt_display`), `runtime/core/qbrt_numfn.c` (`qbrt_delay`), `runtime/core/qbrt_input.c`.
- SSS sites: `git grep` at `f360ad901d9e48bf7ce9fff970c8e4d804f63f9a` for `_DISPLAY`, `_LIMIT`, `_DELAY`, `SLEEP`, `INPUT`, `INKEY$`, `_KEYHIT`, `_KEYDOWN`, `_DEVICEINPUT`, `_MOUSEINPUT`, `_SNDRAWLEN`, `TIMER`, outside `tests/`.
- Measurements (throwaway, `build/proto/`, i7-6700, GCC 16.2.1, project flags, `-O2`): `sm.c` + `rt.c` (state machine), `sw.c` (`ucontext` and thread round trips, `clock_gettime`), `be.c` (back-edge check).
- Documentation, fetched 2026-12-15: emscripten.org `docs/porting/asyncify.html`, `docs/porting/pthreads.html`, `docs/api_reference/fiber.h.html`; v8.dev `blog/jspi`, `blog/jspi-newapi`; web-platform-dx.github.io `web-features-explorer/features/wasm-jspi`; android.googlesource.com `platform/bionic/+/refs/heads/main/libc/libc.map.txt`; github.com/apple-oss-distributions `libplatform/include/ucontext.h`; man7.org `makecontext(3)`; docs.libretro.com `development/cores/developing-cores/`; github.com/libretro `libretro-common/libco`; wiki.libsdl.org `SDL2/README-ios`, `SDL2/README-android`; GCC 16 `sanitizer/common_interface_defs.h`.
