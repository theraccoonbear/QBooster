# ADR-1309: A large program is written as several C files that compile in parallel

- **Status:** Accepted
- **Date:** 2026-12-16
- **Related:** #309, #307, #155; ADR-0015, ADR-1049, ADR-1064, ADR-1069, ADR-1220

## Context

qbooster wrote every program as one C file. For SSS that file is 16 MB (214k lines), and its C compile was the longest step of every SSS build: on an 8-core host at origin/main qbooster translates `sss.bas` in 2.6 s and `cc -O2` of the one file takes 39 s on one core while the other cores idle.

Of the 16 MB, 12.4 MB are the `$EMBED` arrays (`qb_embed_N`, ADR-0015), which compile in 1.4 s by themselves; the time goes into the 3.7 MB of functions: about 1000 SUBs and FUNCTIONs, the largest 75 kB of C, plus `qb_main` (63 kB) and `qbrt_program` (118 kB).

C compiles translation units independently, so the functions can be compiled in parallel if they are in separate files that agree on declarations. What made one file necessary was linkage: module arrays, `$EMBED` arrays, the TYPE functions (`U_NAME_init`, `_free`, `_copy`, `_pack`, `_unpack`), `qb_main` and the module-level code's temporaries were `static`.

## Decision

`emit_program` (`compiler/src/emit.c`) writes every SUB and FUNCTION into a buffer of its own first. When they come to more than *split size* bytes of C (`qbooster --split-size BYTES`, default `EMIT_SPLIT_SIZE`, 256 KiB; 0 never splits), and the output is a file (`-o`) whose name holds no `"` or `\`, the program is split. For `-o DIR/NAME.c` (or `DIR/NAME`):

- `NAME.h`: the includes, the TYPE structs and packed sizes, and declarations of everything shared: the TYPE functions and `U_NAME_ops`, `extern` for each module variable and CONST, each used `qb_embed_N`, `qb_data`, `qb_data_size` and `qb_data_off`, and the prototype of every procedure. It has an include guard.
- `NAME.0.c`: the definitions of all of those, and the module-level code: its file-scope temporaries (still `static`), `qb_main` (still `static`) and `qbrt_program`.
- `NAME.1.c`, `NAME.2.c`, ...: the procedures in source order, a part closed when the next procedure would take it past the split size (a procedure larger than that is a part by itself).
- `NAME.c`: a comment and `#include "NAME.K.c"` for every part. Compiled by itself it is the whole program as one translation unit, so a build that names only `NAME.c` (the README's hand build, any tool outside this repository) still works.

Every part includes `NAME.h`. In a split program the symbols that were `static` and are now shared keep their generated prefixes (`qb_embed_`, `U_`, `AV_`/`AL_`); every name still comes through `compiler/src/names.h` (`RT()`, `QBOOSTER_RT_HEADER`). Nothing new is exported from a libretro core: `link.T` exports `retro_*` only.

A program at or under the split size is written exactly as before: for every conformance case (the 376 cases and the 243 `errors/`, 19 `failfast/` and 2 `pending/` ones, with and without `--watchdog`) and for SSS with `--split-size 0`, the output is byte-identical to origin/main's qbooster. SSS's `tools/imgdiff.bas` stays one file; `sss.bas` is 15 parts (`NAME.0.c` and 14 of procedures), and 56 of SSS's 67 console tests are 3 to 5.

`scripts/cc-program.sh [-j N] [--objdir DIR] OUT NAME.c CC ARG... [-- LINKARG...]` builds a translated program: the parts (read from the `#include` lines of `NAME.c`), or `NAME.c` itself when it is one file, each compiled with `CC ARG... -c`, N at a time (default `QBOOSTER_JOBS`, else the number of CPUs), then linked with `CC ARG... -o OUT OBJECTS LINKARG...`. It prints the compilers' output in part order, so "no output" still means "no warnings". The scripts that build SSS programs use it: `sss-game.sh` (so `sss-render.sh`, `sss-playthrough.sh`, `sss-bench.sh` and `sss-play.sh`), `libretro-core.sh` (objects into its work directory; the core's link arguments after them), `sss-tests.sh` (`-j 1`: N tests already run at once), `sss-audio-oracle.sh`, `sss-determinism.sh` and `sss-http-test.sh`. `scripts/conformance.sh --split` translates with `--split-size 1`, so every case with a procedure is split, one procedure a part, and builds it through `cc-program.sh -j 2`; `make test` runs it after the plain run. A case that has no procedure is still one file and is counted as "not split" instead of run twice.

The wasm target (ADR-1064, #253, not yet on main when this was written) reads a program's C back to write its Asyncify list (`asyncify_write_list`). Merged with this change, it reads the text of every file `emit_program` returned (the list does not depend on the layout: for SSS and for every conformance case split with `--split-size 1` it is the same list as for the program written as one file), and `conformance.sh` runs the Asyncify link wrapper on the link only, through `cc-program.sh --wrap-link` (compiling a part with the wrapper's `-sASYNCIFY_ONLY` would print emcc's warning that a link setting is ignored).

## Consequences

- SSS's C compile uses every CPU: see Results.
- GCC no longer sees a procedure in another part when it compiles a call: it cannot inline it, and it assumes the call reads and writes every module variable and clobbers every call-clobbered register. SSS's frame times did not change beyond the noise of the host; the console test that spends the most time in one generated function, `music_test` (ADR-1210, ADR-1220), takes about 3 % more CPU time (see Results). Link-time optimisation (`-flto`) recovers that and adds little to the build, but it is not used: it would make every SSS build a different kind of build (the compiler's LTO plugin, its link-time partitioning, a wasm and a macOS linker of their own) to be proved identical on every target, for a cost that only that test shows. `-ffp-contract=off -fwrapv` and the other flags are unchanged and apply to every part and to the link.
- `make test` takes longer by the `--split` run: 58 s of wall time against the plain run's 42 s on the 8-core host at a load average of 17 (it runs the cases that have a procedure, 381 of 638, and the `errors/` cases).
- The parts of an earlier, larger output are not removed when a later output is smaller or one file; `NAME.c` names only the current parts, and `sss-game.sh` removes the old ones itself.
- A part that changes does not yet reuse the other parts' objects between builds; `sss-game.sh` still skips the whole compile when no generated file changed.

## Results

Development host: Intel i7-6700 (4 cores, 8 threads), GCC 16.2.1, the project's flags (`make print-cflags`), SSS at `sss.ref` (f360ad9). The host was shared with other builds throughout; the 1-minute load average is given with each measurement.

Build of SSS's `sss.bas` C (the same qbooster output: origin/main's one file, byte-identical to this change's `--split-size 0`, against this change's 15 parts), compile and link, the two taking turns:

| run | load | one file: wall (user) | split, `cc-program.sh -j 8`: wall (user) |
|---|---|---|---|
| 1 | 25 to 28 | 79.4 s (72.7 s) | 22.1 s (71.5 s) |
| 2 | 29 to 31 | 78.3 s (72.6 s) | 26.7 s (72.5 s) |
| 3 | 30 to 35 | 106.9 s (74.2 s) | 28.0 s (71.6 s) |

The parts cost no extra CPU time: each re-reads `qbrt.h` and the 135 kB `sss.h`, and the work is the same functions. One part compiles in about 5 s, so the build is bounded by the CPUs, not by a part. qbooster's own time is unchanged (3.1 to 3.5 s for `sss.bas` at that load, one file or split). In the dev container, `make sss-game` (translate and build `sss` and `imgdiff`) took 124 s with origin/main at load 18 and 55 s with this change at load 34.

CI's Linux runners (4 CPUs), `make sss-game`'s "built .../sss with qbooster in N s" at origin/main e1fc323 (run 49860848476): sss-game 40 s, sss-game-sdl2 34 s, host-driven-sss 54 s, portability macOS 20 s, portability Linux arm64 62 s. With this change: see the pull request.

Run time, SSS's frame-time bench scripts (`tests/bench/bench.txt`, `level1.txt`; the run of `scripts/sss-bench.sh` for the qbooster build, `--settings-dir`, `--bench`), the one-file and the split build taking turns, pinned to one CPU, user CPU seconds per run (start-up included), median:

| sitting | load | bench: one file | bench: split | level1: one file | level1: split |
|---|---|---|---|---|---|
| 5 runs each | 23 to 27 | 3.730 | 3.712 | 3.130 | 3.146 |
| 7 runs each | 17 to 34 | 3.718 | 3.768 | 3.156 | 3.163 |

The differences (from -0.5 % to +1.3 %) change sign between sittings and are within each build's own spread (up to 4 %). SSS's own per-frame wall-clock times followed the load, not the build.

`music_test` (its binary run directly from its sss-tests directory, `QBRT_AUDIO_DRAIN=never`, pinned to one CPU, user CPU seconds), split into 4 parts by default: one file 17.12 s, split 17.59 s, the split output compiled as one unit (its `music_test.c`) 17.19 s (5 runs each, medians, load 30 to 40); in a second sitting one file 17.20 s, split 17.64 s, split with `-flto` (parts compiled with `-flto`, linked with `-flto=auto`) 17.18 s. Its output, apart from the line that reports its own render time, was the same for every build. So the cost is the boundary between translation units, not the external linkage. An LTO build of SSS's 15 parts (linked with `-flto=8`) took 33.0 s against 29.2 s without (load 39).

Identity of the split build's outputs with the one-file build's (origin/main), both built and run in the dev container:

- `make sss-render`: 26 of 26 scenes, 53 of 53 frames for both; the 53 frame PNGs and `imgdiff.txt` byte-identical.
- `make sss-playthrough`: all four runs pass and their `milestones.log` files equal the qb64pe build's records for both; `game.out` and `milestones.log` byte-identical between the builds; `sss_telemetry.csv` and `sss_settings.ini` identical but for the wall-clock timestamps and the generated player ids, which differ from run to run of either build.
- `make sss-audio-test`: the 44 files match the recorded sums for both, and are byte-identical between the builds.
- `scripts/libretro-test.sh --sss`: passes for both; the 967 PNGs it writes for SSS's scenes and the probe's 96 frames and outputs byte-identical. The per-scene counts of `retro_run` calls, placeholders and duplicates differ by one or two between the runs: they follow the host's speed (ADR-1069), and the compared frames are the same.
- `scripts/sss-playthrough.sh --libretro`: passes for both, `milestones.log` byte-identical between the builds and to the qb64pe records.
- `make sss-test`: 67 of 67 pass with the 56 split programs among them.

## Evidence

- Byte identity of unsplit output: every `conformance/**/*.bas` translated by origin/main's qbooster and this one, with and without `--watchdog`, compared with `cmp` (1280 translations; the C, the diagnostics and the exit status the same for all); SSS `sss.bas` and `tools/imgdiff.bas` with `--split-size 0` likewise.
- `scripts/conformance.sh --split`: every case with a procedure (381 tasks, 257 not split), split one procedure a part, compiled apart and linked, gives the blessed output, natively and in the dev container, straight and host-driven (`make test EXEC=host`, and with `QBRT_POLL_BUDGET_NS=0 ... WATCHDOG=1`); `make rt-test` and `make rt-test EXEC=host` pass.
- Generated symbols: the split SSS objects define only `S_`, `F_`, `V_`, `K_`, `AV_`, `U_`, `qb_embed_` names, one `SEL` temporary (external before this change too) and `qbrt_program`; the runtime archive defines only `qbrt_` names and `main`.
- wasm (#253 merged locally with this change, in the dev image's emscripten stage): `make TARGET=wasm test` (JSPI) passes, plain (629 passed, 9 skipped) and `--split` (379 passed, 250 not split); under `WASM=asyncify` `scripts/conformance.sh` passes plain (629, 9 skipped) and with `--split` (379, 250 not split). The Asyncify list of every split case and of SSS is the list of the same program written as one file, and the list of every case written as one file is the one #253's qbooster writes. `make TARGET=wasm WASM=asyncify test` stops at `scripts/host-test.sh` (7 of 14 fail) and `scripts/asyncify-check.sh` reports `qbrt_plat_console_line_ready`, `in_fill`, `select` and `emscripten_select` missing from every list: both happen the same way with #253 merged with origin/main without this change (the console-line wait of ADR-1223 is newer than #253's table of runtime yields).
