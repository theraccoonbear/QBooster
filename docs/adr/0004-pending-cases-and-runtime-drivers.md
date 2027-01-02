# ADR-0004: Pending conformance cases and temporary runtime C drivers

- **Status:** Accepted
- **Date:** 2026-12-15
- **Related:** issue #17, ADR-0001

## Context

Runtime pieces (graphics, MKI$/CV*, fixed strings, _SNDRAW) are built while the compiler cannot yet translate the `.bas` programs that pin their behaviour. Waiting for the compiler would leave the runtime untested against qb64pe; blessing expected output by hand or from another language is forbidden (CLAUDE.md, "The oracle").

## Decision

- A case qbooster cannot compile yet lives in `conformance/pending/NAME.bas`, with output blessed from qb64pe by `scripts/bless.sh --pending NAME` into `conformance/pending/expected/NAME.txt`. `make test` does not run pending cases and prints their count. `scripts/bless.sh --check` also checks them.
- Exception: `win_resize_fullscreen`, `win_resize_fullscreen_screen` and `win_resize_fullscreen_stretch` are compiled, but stay pending and have no C driver, because a case of `conformance/` must pass on the headless backend, which has no full screen. `scripts/conformance.sh NAME` runs a pending case that is named, and the sdl2 CI job names these three (ADR-1701).
- `runtime/tests/NAME.c` is a C driver that defines `qbrt_program()` and makes the `qbrt_*` calls the generated code for `NAME.bas` would make. `make rt-test` (`scripts/rt-test.sh`) builds and runs each driver and diffs its stdout against the pending expected file, or `conformance/expected/NAME.txt` once the case has graduated. A driver with no expected file is an error.
- Graduation: when qbooster compiles the case, `git mv conformance/pending/NAME.bas conformance/`, `git mv conformance/pending/expected/NAME.txt conformance/expected/`, delete `runtime/tests/NAME.c`, and make `scripts/conformance.sh NAME` pass. The blessed bytes do not change.

## Consequences

A C driver is a hand transcription of a `.bas` program and can drift from what qbooster emits, so it is scaffolding, not a replacement. The `.bas` compiled through qbooster remains the real test; drivers are deleted on graduation. Expected output stays qb64pe-made throughout.

## Evidence

`conformance/pending/rt_example.bas` with `runtime/tests/rt_example.c`; `make rt-test`.
