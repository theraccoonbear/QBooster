# ADR-1065: The host libm stays; SSS's gameplay is checked identical on every target, its music renders may differ by one LSB

- **Status:** Accepted
- **Date:** 2026-12-16
- **Related:** #65 (this decision), #36, #40 (M5), #52, #53, #64, PR #253; ADR-0001 (decision 5), ADR-0002, ADR-1036, ADR-1049, ADR-1053, ADR-1064, ADR-1069, ADR-1083, ADR-1210

## Context

ADR-0001 (decision 5) planned to replace the host libm with deterministic float32 functions once qbooster matched qb64pe, and ADR-1036 left that question, and 80-bit `_FLOAT`, to #65. The generated C calls the host's C library for SIN, COS, TAN, ATN (`sinf` for a SINGLE argument, `sin` for a DOUBLE or integer one), LOG (`log`), EXP (`exp` for SINGLE, `expl` for wider), `^` (`powl`) and `_ATAN2`/`_ASIN` (`atan2f`, `atan2`, `asin`). The SSS sources at the pinned commit call SIN 136 times, COS 78, SQR 74, EXP 27, LOG 17, TAN 8 and `_ATAN2` 3, and use `^` on 76 lines, many with fractional exponents in the music code (`2 ^ (semitone / 12)`). The mixer calls `sinf`, `cosf` and `cos` per voice and sample (ADR-1210).

Each target qbooster builds for was measured against the x86-64 reference: the dev image (Ubuntu glibc 2.39, gcc 13, ADR-1083) on an x86-64 CPU with FMA. Three kinds of measurement were made:

- **libm sweep.** A C program built with the project flags calls each function above on 40 000 arguments made from integer bits, so every host computes the same arguments, and prints the result bits. 25 series, 1 000 000 results.
- **Conformance.** Every case, with the `requires` cases forced to run.
- **SSS.** Every render scene (53 frames, hashed), the four playthrough and tutorial runs (`milestones.log` with frame numbers, `game.out`, and `sss_telemetry.csv` without its time, session and player id columns, as SSS's own `determinism.sh` compares it), and the 44 audio renders of `sss-audio-test` (music cues, sequences, speech).

Results (libm: results differing from the reference out of 1 000 000, and the largest difference in units in the last place):

| Target | libm sweep | Conformance (forced `requires`) | SSS render, playthrough, telemetry | SSS audio renders |
|---|---|---|---|---|
| x86-64 Linux, dev image, CI runner (AMD) and dev box (Intel i7-6700) | reference; the two CPUs give identical bits | all pass | reference | match the qb64pe sums |
| x86-64 Linux, Ubuntu 24.04 runner, native gcc | 0 | all pass | identical | 44 of 44 identical |
| x86-64 glibc with its FMA code paths off (`GLIBC_TUNABLES=glibc.cpu.hwcaps=-AVX2,-FMA`, a CPU without FMA) | 170, all 1 ulp, in the double functions only: `sin` 36, `cos` 54, `exp` 50, `asin` 19, `atan` 6, `atan2` 4, `log` 1 | all pass | identical | 44 of 44 identical |
| Linux arm64 (glibc 2.39, gcc 13) | 463, 1 ulp: `tanf` 385, `atan2f` 19, `atanf` 16, `powl` rounded to DOUBLE 33, `expl` 10 | fails only `x87-long-double` and `x86-default-nan` cases | identical | 44 of 44 identical |
| macOS arm64 (Apple libm, Apple clang 21) | 56 368: every function but `powl` rounded to SINGLE; 1 ulp except `tan` (2) and `2 ^ (k / 1200)` (6, see below) | fails only `requires` cases, `math_libm` included | identical | 10 music files differ: 1 to 4 samples of 720 000, each by 1 LSB |
| macOS x86-64 (`macos-15-intel`, Apple libm, Apple clang 17; not a CI host) | 48 504: every function but `powl` rounded to SINGLE; up to 3 ulps (`tan`) | fails the forced `requires` cases `math_libm`, `mk_nan` and `limit_rate`, and three ordinary cases: see below | identical | 17 music files differ (sums only; not measured per sample) |
| wasm32 under node (Emscripten 7.0.5, musl; PR #253, JSPI build) | 46 868: every function but `log` of a DOUBLE and `powl` rounded to SINGLE; 1 ulp except `2 ^ (k / 1200)` (6) | fails only `requires` cases | identical | 17 music files differ: 1 to 6 samples, each by 1 LSB; speech identical |

Findings:

- **SSS's gameplay does not observe any of these differences.** On every target every frame hash, milestone (with its frame number), `game.out` and telemetry line is the x86-64 build's. The gameplay state goes through SIN, COS, SQR and `^`, but not in a way that a last-bit difference reaches.
- **The music renders do.** The difference is at most six samples in a 15-second render, each one step of a 16-bit sample. Speech is identical everywhere. The targets where music differs (Apple libm, musl) are the ones whose `sinf` and `cosf` differ from glibc's; on arm64 and on x86-64 without FMA those two agree with the reference and the music matches. This points at the mixer's `sinf`/`cosf`. It was not isolated call by call.
- **The reference itself depends on the CPU.** glibc on x86-64 picks FMA versions of `sin`, `cos`, `exp`, `log`, `atan`, `asin` and `atan2` at load time (its ifunc selection). On a CPU without FMA, qb64pe's own build gives different last bits for 170 of the 1 000 000 sweep results. No conformance case and no SSS output observes this: everything matched with the FMA paths turned off.
- **The `long double` paths differ through the argument, not only through libm.** `2 ^ (k / 1200)` with `k` an integer computes the exponent in `long double`: 64 bits on x87, 113 on wasm32 and Linux arm64, 53 on macOS arm64. Where `long double` is `double`, and on wasm32, whose musl `powl` calls `pow`, the exponent is rounded to 53 bits first, and the result can move by several ulps. Rounding `powl`'s result to DOUBLE also double-rounds differently from 64 and from 113 bits (Linux arm64: 33 results).
- **Conformance needs nothing new on the CI hosts.** On Linux (x86-64 and arm64), macOS arm64 and wasm32 the only failures are the cases already marked `x87-long-double`, `x86-default-nan` or `glibc-libm` (ADR-1036, ADR-1064). The libm last bits are pinned by `math_libm` and `exp_log_libm`, both `glibc-libm`.
- **macOS x86-64 shows three ordinary cases that depend on Apple's libm.** Apple's x86-64 libm is not its arm64 one, and three ordinary cases differ there:
  - `int_funcs`: `SIN(-i%)`, a `_FLOAT` (`sinl`), prints `.6569865987187892` against `...891`;
  - `gfx_rgb_unsigned`: `SIN(_RGB32(0, 0, 1))`, a large argument, prints `-.6942590832413422` against `...421`;
  - `math_funcs`: `_ASIN(2)` is a negative NaN. PR #253 moves that line into `math_libm` for musl.

  macOS x86-64 is not a CI host. If it becomes one, the first two lines move into `glibc-libm` cases, as ADR-1036 requires.

Replacing libm would not by itself give exact x86-64 results. "Deterministic functions must keep x86-64 results equal to qb64pe's" (#65) means equal to glibc's FMA code paths: for `sin` and `cos`, a port of glibc's own implementation; for `powl` and `expl`, the x87 80-bit results in software. Correctly rounded functions (CORE-MATH and the like) would differ from glibc wherever glibc is not correctly rounded. Either way, SSS's goldens are qb64pe's, so changed results would need an SSS change to re-bless them, and nothing SSS checks differs today.

## Decision

1. **The host libm stays.** qbooster keeps calling the C library's functions, as qb64pe's C++ does. `runtime/math/` stays empty. Emulating the x87 `long double` stays out of scope; `_FLOAT` and the `long double` intermediates keep the host's `long double`.
2. **SSS's gameplay must be identical on every target.** "Gameplay" means the render scenes, the playthrough and tutorial milestones with their frame numbers, `game.out` and the telemetry events. It is checked where it is today: the `sss-game` jobs on x86-64 Linux and the `portability` jobs on Linux arm64 and macOS arm64 (ADR-1049), and under node in the `wasm-sss` jobs, JSPI and Asyncify (#299; see the implementation note), and against the Switch's newlib in the `switch-newlib` job (ADR-1414). A difference there is a bug to fix, never a re-bless. If it comes from a last libm bit, the fix goes into SSS (which should not depend on last bits; Super-Spaceguy-Shooter#529) or into a deterministic replacement for that one function, decided then with the measurement that showed it.
3. **Music renders may differ by a step of one LSB in a few samples** on hosts whose `sinf`/`cosf` are not glibc's (Apple libm, musl). This is accepted: it is inaudible, and audio feeds no game state. `make sss-audio-test` compares bytes, so it runs on x86-64 Linux (the `sss-tests` job, ADR-1053) and, since it matches there, on Linux arm64 in the `portability` job, which amends ADR-1053's "x86-64 Linux only". It does not run on macOS or wasm32.
4. **No new host property.** The libm last bits stay under `glibc-libm`, which is the C library, not the CPU. glibc's FMA paths need no property of their own, because no case observes them. A case that came to depend on them would be split out under a new property with a line in `scripts/probe-platform.c`, as ADR-1036 requires.

## Consequences

- SSS plays the same on desktop (x86-64 and arm64 Linux, macOS arm64 and x86-64), in the browser (wasm32) and in a libretro core, as measured at the pinned SSS commit. A libretro core links the libm of the host it is built for (ADR-1069), so it is one of the measured desktop cases.
- A future SSS change can make gameplay depend on a last bit. The portability and wasm checks catch that, and the fix is decided then, per decision 2.
- The x86-64 reference is a CPU with FMA, as are the CI runners and the dev machines. qb64pe's own output on a CPU without FMA differs in some double-precision last bits; that is a property of glibc, not of qbooster, and no checked output shows it.
- ADR-0001's plan to replace libm with deterministic float32 functions (decision 5) is not carried out. This ADR replaces that part of decision 5 and ADR-0002's note on the `long double` paths. ADR-1036's expectation that `glibc-libm` cases move back into ordinary cases no longer applies: they stay `requires` cases.
- SSS's game runs headless under node with the Emscripten build of PR #253: render scenes, playthrough, tutorial and audio renders all ran. CI checks the gameplay there (implementation note below).

## Implementation note (#299): the gameplay checked under node in CI

- `scripts/sss-game.sh` compiles with `make -s print-cc`, so `make TARGET=wasm WASM=jspi|asyncify sss-game` builds `sss` and `imgdiff` with emcc. The output is JavaScript starting with `#!/usr/bin/env node`, mode executable, with `NAME.wasm` beside it, so SSS's runners and `scripts/sss-cli.sh` run it as they run a native binary. Under Asyncify qbooster writes `NAME.only` beside the generated C, which is compared with the last build's as the C is, and `scripts/cc-program.sh` links through `scripts/asyncify-link.sh` with it (`--wrap-link`).
- CI's `wasm-sss` job (one leg per mechanism, in the `emscripten` image) runs `make sss-game`, `make sss-render` and `make sss-playthrough` for the target, against the same goldens, ratchet and milestone records as the `sss-game` job; the runners check their own telemetry. Programs run host-driven, as every `TARGET=wasm` test target does (ADR-1064). It is a job of its own beside `wasm`, as `host-driven-sss` is beside `host-driven`, so it does not lengthen the `wasm` job. `make sss-audio-test` stays off wasm32 (decision 3).
- Results, dev image `emscripten` stage on an i7-6700 (8 threads), SSS at `sss.ref` (f360ad9): with both mechanisms `--version` and `--help` match `cli.txt`, imgdiff agrees on 17 of 17 pairs, 26 of 26 scenes pass (53 of 53 frames), and all four scripted runs pass with `milestones.log` byte-identical to the qb64pe records (playthrough 44 lines, tutorial 51, waiver 10, gated 16; the playthrough back at the title by frame 12625, the tutorial finished at frame 12097).
- Time, same machine (the native build in the dev image runs the tutorial alone in 38 s):

  | | build of `sss` | 26 scenes, 4 at once | four runs side by side |
  |---|---|---|---|
  | JSPI | 47 s | 86 s | 265 s (tutorial; playthrough 135 s) |
  | Asyncify | 294 s (mostly Binaryen's instrumentation) | 401 s | 179 s (playthrough 85 s) |

  Asyncify runs the long scripted runs faster than JSPI, but the render scenes, which start the game once per scene, more slowly; the causes were not profiled. `sss.wasm` is 5.5 MB under Asyncify.

## Evidence

- Diagnostic workflow run 49840563025 (Linux x86-64 in the dev image and native, Linux arm64, macOS arm64, macOS x86-64) and run 49842014235 (the audio renders as files), on the throwaway branch `diag/float-determinism-65`. Its scripts: `scripts/diag/libm-sweep.c` (the sweep, and `--cmp` for the counts above), `scripts/diag/measure.sh`, `scripts/diag/wavdiff.c`, and `scripts/conformance.sh` patched there to force every `requires` case.
- Local, in the dev image on an i7-6700: the same sweep, bit-identical to the CI runner's. With `GLIBC_TUNABLES=glibc.cpu.hwcaps=-AVX2,-FMA`: the 170 differences, then `scripts/conformance.sh` (636 passed), `make sss-render`, `make sss-playthrough` and `make sss-audio-test` all identical to the reference.
- wasm32, in the dev image's `emscripten` stage at `feat/emscripten-64` (PR #253): the sweep under node; `scripts/conformance.sh` under node with `requires` forced (509 passed; `math_libm`, `mk_float`, `mk_nan`, `print_using_float_x87` failed); SSS and imgdiff built with emcc and the runtime's JSPI library, run by `scripts/sss-render.sh --no-build` and `scripts/sss-playthrough.sh --no-build` (all frames, milestones, `game.out` and telemetry identical), and the audio renders (17 of 44 music files differ, measured per sample).
- Generated C: `compiler/src/bi_math.c` (`sinf`/`sin`, `qbrt_log`, `qbrt_exp_single`/`qbrt_exp_float`), `runtime/core/qbrt.h` (`qbrt_pow2`: `powl`).
- Conformance: `math_libm`, `exp_log_libm` (`glibc-libm`), `mk_nan` (`x86-default-nan`), `mk_float`, `cv_float`, `const_float_exp_x87`, `const_redef_float_x87`, `big_unsigned_float_x87`, `print_using_float_x87` (`x87-long-double`).
