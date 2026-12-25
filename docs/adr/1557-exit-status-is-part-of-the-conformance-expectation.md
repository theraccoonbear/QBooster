# ADR-1557: The exit status of a program is part of its conformance expectation

- **Status:** Accepted
- **Date:** 2026-12-25
- **Related:** issues #557, #559, #551; ADR-1113

## Context

`END n` and `SYSTEM n` end a program with the exit status n. `scripts/bless.sh` printed the status of a qb64pe run but did not keep it, and `scripts/conformance.sh` compared only stdout, so a program that ended with the wrong status passed. qb64pe 4.5.0 (container image) gives, for `SYSTEM` and `END` alike: the low 8 bits of the value (256 gives 0, 300 gives 44, -1 gives 255), a float rounded to the nearest integer with ties to even (2.7 gives 3, 2.5 gives 2), and a compile error for a string ("Illegal string-number conversion"). `END n` prints the same "Press enter to continue" prompt as `END`.

## Decision

- `scripts/bless.sh` records a status other than 0 in `conformance/expected/NAME.status` (the number and a newline), next to `NAME.txt`. A status of 0 leaves no file, and blessing removes a stale one. The file is written only by `bless.sh`, from the qb64pe run, like `NAME.txt`. A fatal case (`' fatal:`) has no recorded status; the runner already requires status 1 and the message there. `conformance/pending/expected/` follows the same rule.
- `bless.sh --check` compares the status of the qb64pe run with the recorded one (absent means 0) as well as the output.
- `scripts/conformance.sh` requires the program's exit status to equal the recorded one, or 0 where there is no file, for every case.
- `END` takes an optional numeric expression, as `SYSTEM` does; `qbrt_end(int code)` and `qbrt_system(int code)` both pass its low 8 bits to `qbrt_exit`. The mask is explicit because a Windows process keeps all 32 bits (`exit(-1)` ended the Windows cases run with status 127, not 255); qb64pe on Linux, the reference (ADR-1343), gives the low 8 bits.

## Consequences

- Every case now fails if its status differs from qb64pe's, not only the exit cases. A status that is not 0 and not recorded is a failure to bless again, from qb64pe, never a hand edit.
- The runners that compare a case's output elsewhere (browser, Android, iOS, wasm scripts) still compare output only; the status files are read by `conformance.sh` and `bless.sh`.

## Evidence

- `conformance/exit_system_*.bas`, `conformance/exit_end_*.bas`, `conformance/errors/exit_*_string.bas` and their `.status` files.
