# qbooster

A transpiler from the QB64 (QB64-PE) dialect of BASIC to C99, plus a small C runtime that talks to the host only through a narrow platform interface.

QBooster is the project name, `qbooster` the command-line tool, and `qbrt_` the prefix of runtime symbols (QBooster runtime). The tool name is spelled in one place, `compiler/src/names.h`, for everything the transpiler writes.

## Why

The first program it targets is Super-Spaceguy-Shooter (SSS), about 26k lines of QB64-PE BASIC. The goal is to build SSS, unchanged, for targets QB64-PE does not reach: old desktop machines, mobile, the web (Emscripten), libretro and consoles. The only build dependency is a C compiler.

## Status

Milestone 1 is done: console programs (`$CONSOLE:ONLY`) with PRINT, numeric and string expressions, DIM and type suffixes, assignment, IF/ELSEIF/ELSE and FOR/NEXT.

Milestone 2 core is in. It covers:

- `'$INCLUDE`, `$IF`/`$ELSE`/`$LET`, and `_` continuation;
- SUB and FUNCTION with by-reference parameters, CONST, DIM SHARED and OPTION _EXPLICIT;
- DO/LOOP, WHILE/WEND, SELECT CASE, GOTO, GOSUB/RETURN and labels, EXIT;
- ON ERROR GOTO and RESUME;
- _BYTE, _INTEGER64, _OFFSET and the _UNSIGNED integer types with their suffixes, `_SHL`/`_SHR`;
- arrays: DIM/REDIM [SHARED] with explicit bounds and up to 8 dimensions, LBOUND/UBOUND, ERASE, array parameters, subscript checking (error 9);
- the string library and numeric functions, RND/RANDOMIZE;
- DATA/READ/RESTORE, `STRING * n` variables, and the raw sound statements (`_SNDRAW`, `_SNDRATE`, `_SNDRAWLEN`, `_SNDRAWDONE`, headless);
- sequential and binary file I/O, and the process environment.

Output matches qb64pe 4.5.0 byte for byte on the conformance suite. Six SSS console tests pass (`conformance/sss-passing.txt`). TYPEs, STATIC, INPUT, PRINT USING and REDIM _PRESERVE are not supported yet.

| Milestone | Scope |
|---|---|
| M1 | diff harness against qb64pe; the PRINT path |
| M2 | SSS's console unit tests (`tests/list.txt` in SSS) pass |
| M3 | headless graphics; SSS render scenes match its golden images |
| M4 | SDL2 backend; SSS playable; playthrough milestones match |
| M5 | the program yields at `_DISPLAY`; then Emscripten, libretro, mobile |

## Quick start in the container

With podman or docker installed, nothing else is needed:

```sh
scripts/dev.sh make test                   # builds the dev image on first use (about 190 MB of downloads), then runs the suite
scripts/dev.sh make rt-test
scripts/dev.sh scripts/bless.sh --check    # qb64pe 4.5.0 is in the image
QBOOSTER_DEV_NET=1 scripts/dev.sh scripts/fetch-sss.sh && scripts/dev.sh make sss-test
```

`scripts/dev.sh CMD...` runs any command in the image defined by `tools/container/Containerfile`: Ubuntu 24.04 pinned by digest, with the C library (libm) and compilers at exact versions (`tools/container/pinned-packages.txt`), the gcc CI uses, qb64pe, Xvfb, SDL2 and libcurl headers, git and gh. The worktree is mounted at its own path and the command runs as you, with no network unless `QBOOSTER_DEV_NET=1`, stdin from `/dev/null` unless `QBOOSTER_DEV_STDIN=keep` (for an interactive `scripts/dev.sh bash`), and a time limit (`QBOOSTER_DEV_TIMEOUT`, default 3600 s). The image is rebuilt only when its inputs change. CI's Linux jobs run in the same image. See [ADR-0015](docs/adr/0015-reproducible-container-toolchain.md) and the header of `scripts/dev.sh`.

The container is the reproducible path, not a requirement: the native commands below need only a C compiler (and qb64pe for blessing).

## Build and test

```sh
make                      # build/qbooster and build/libqbrt.a
make test                 # scripts/conformance.sh: qbooster -> C -> cc -> run -> diff
make rt-test                # scripts/rt-test.sh: runtime C drivers (runtime/tests) vs blessed output, incl. conformance/pending/
scripts/bless.sh          # regenerate conformance/expected/ from qb64pe (needs qb64pe)
scripts/bless.sh --check  # re-run qb64pe and diff against conformance/expected/ and conformance/pending/expected/ (changes nothing)
scripts/bless.sh --pending NAME  # bless conformance/pending/NAME.bas
make sss-test             # SSS console tests (M2); fetches SSS at the commit in sss.ref into build/sss
make WERROR=1             # warnings as errors (CI)
```

Translating a program by hand:

```sh
build/qbooster prog.bas -o prog.c
cc $(make -s print-cflags) -Iruntime/core prog.c build/libqbrt.a -lm -o prog
```

CI (`.github/workflows/`): `ci.yml` builds with warnings as errors, runs `make test`, `make rt-test` and the SSS tests (gated by the ratchet in `conformance/sss-passing.txt`, SSS pinned by `sss.ref`), and tracks macOS arm64 and Linux arm64 without gating. `oracle.yml` runs `scripts/bless.sh --check` with the image's qb64pe 4.5.0 weekly, on demand and when conformance files or the image change. The Linux jobs build the dev image (cached, never pushed) and run every step through `scripts/dev.sh`; the portability jobs run natively. See [ADR-0003](docs/adr/0003-sss-ratchet-and-pinned-ref.md) and [ADR-0015](docs/adr/0015-reproducible-container-toolchain.md).

## Layout

```
compiler/src/              transpiler: lexer, parser (AST), sema (types), emitter (C99)
runtime/platform.h    the platform interface (the only way out to the host)
runtime/core/         strings, number formatting, PRINT, END/SYSTEM, errors and ON ERROR, files and environment, arrays
runtime/tests/        C drivers for pending cases (make rt-test)
runtime/gfx/          headless graphics: 32-bit images, PSET/POINT/LINE, _PUTIMAGE, _PRINTSTRING, colour functions (runtime/gfx/README.md)
runtime/snd/          sound: the raw queue (_SNDRAW and friends); mixing later
runtime/math/         deterministic float32 math (planned)
runtime/backends/     headless (console, tests); sdl2 later
conformance/          small .bas programs, expected/ output from qb64pe, errors/ for qbooster diagnostics
scripts/              bless.sh, conformance.sh, rt-test.sh, sss-tests.sh, fetch-sss.sh, install-qb64pe.sh, ci-summary.sh, dev.sh, ci-image.sh
tools/container/      the dev image: Containerfile and the qb64pe install wrapper
docs/adr/             architecture decision records
```

## Semantics and determinism

Expected behaviour comes from running programs compiled by qb64pe, never from recollection of how QBasic behaves. The first goal is to match qb64pe on Linux x86-64 exactly, so SSS's existing pixel-exact golden images stay valid. Later, libm calls for transcendental functions will be replaced with deterministic float32 implementations and goldens re-blessed once. Code is compiled with `-ffp-contract=off` and never `-ffast-math`; on 32-bit x86, SSE2 rather than x87. See [docs/adr/](docs/adr/).

## Licensing

No project license has been chosen yet. `runtime/core/qbrt_numfmt.c` is a port of QB64-PE runtime code and carries its MIT notice.
