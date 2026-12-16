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

A program at or under the split size is written exactly as before: for every conformance case (all 638, the `errors/` and `pending/` cases too, with and without `--watchdog`) and for SSS with `--split-size 0`, the output is byte-identical to origin/main's qbooster. SSS's `tools/imgdiff.bas` stays one file; `sss.bas` is 16 parts (`NAME.0.c` and 15 of procedures).

`scripts/cc-program.sh [-j N] [--objdir DIR] OUT NAME.c CC ARG... [-- LINKARG...]` builds a translated program: the parts (read from the `#include` lines of `NAME.c`), or `NAME.c` itself when it is one file, each compiled with `CC ARG... -c`, N at a time (default `QBOOSTER_JOBS`, else the number of CPUs), then linked with `CC ARG... -o OUT OBJECTS LINKARG...`. It prints the compilers' output in part order, so "no output" still means "no warnings". The scripts that build SSS programs use it: `sss-game.sh` (so `sss-render.sh`, `sss-playthrough.sh`, `sss-bench.sh` and `sss-play.sh`), `libretro-core.sh` (objects into its work directory; the core's link arguments after them), `sss-tests.sh` (`-j 1`: N tests already run at once), `sss-audio-oracle.sh`, `sss-determinism.sh` and `sss-http-test.sh`. `scripts/conformance.sh --split` translates with `--split-size 1`, so every case with a procedure is split, one procedure a part, and builds it through `cc-program.sh -j 2`; `make test` runs it after the plain run. A case that has no procedure is still one file and is counted as "not split" instead of run twice.

The wasm target (ADR-1064, not yet on main when this was written) reads a program's C back to write its Asyncify list (`asyncify_write_list`); with a split program it must read the parts that `NAME.c` lists, and its compile of a split program must go through `cc-program.sh` with the Asyncify list on the link only.

## Consequences

- SSS's C compile uses every CPU: see Results.
- Calls between procedures in different parts are not inlined. SSS's frame times did not change measurably (see Results), so no link-time optimisation is used; `-ffp-contract=off -fwrapv` and the other flags are unchanged and apply to every part.
- `make test` takes longer by the `--split` run (about 20 s of the 8-core host's wall time at load 18; the cases that split are the ones with procedures).
- The parts of an earlier, larger output are not removed when a later output is smaller or one file; `NAME.c` names only the current parts, and `sss-game.sh` removes the old ones itself.
- A part that changes does not yet reuse the other parts' objects between builds; `sss-game.sh` still skips the whole compile when no generated file changed.

## Results

To be filled with the measurements of #309.

## Evidence

- Byte identity of unsplit output: every `conformance/**/*.bas` translated by origin/main's qbooster and this one, with and without `--watchdog`, compared with `cmp` (1242 translations, 0 differ); SSS `sss.bas` and `tools/imgdiff.bas` with `--split-size 0` likewise.
- `scripts/conformance.sh --split`: every case with a procedure, split one procedure a part, compiled apart and linked, gives the blessed output.
