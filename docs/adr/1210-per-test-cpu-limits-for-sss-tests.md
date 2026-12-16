# ADR-1210: SSS tests that the default CPU limit does not fit get a limit of their own

- **Status:** Accepted
- **Date:** 2026-12-16
- **Related:** #210, #166, #131, ADR-0003

## Context

`scripts/sss-tests.sh` gives every SSS test a 20 s CPU limit (ADR-0003). SSS's `music_test` (333 checks of the music mixer, including renders of every cue) used 19.8 to 20.1 s of CPU in local `make sss-test` runs on a busy host and failed several of them. ADR-0003 already recorded 26.5 s at load average 16 against 15.1 s on a quiet host: CPU time grows with load through SMT sharing and clock scaling.

Measured on the development host (i7-6700, 8 threads), at the pinned SSS commit:

| build | CPU time | where |
|---|---|---|
| qbooster | 11.7 s, 11.9 s (load average 3 to 4); 13.3 s, 20.0 s, 20.3 s and 20.3 s in four `make sss-test` runs on a shared host | native |
| qbooster, 16 busy processes, `sss-tests.sh -j 1 music_test` | with the 20 s limit: ended by it at 20.8, 21.0 and 21.0 s (3 of 3 failed); with 40 s: 25.5, 26.4 and 25.5 s (3 of 3 passed) | native |
| qb64pe 4.5.0 | 70.9 s | native |
| qb64pe 4.5.0 | 66.1 s | dev container |

A profile of the qbooster build (gprof, `-pg`, 15.8 s of user time) sampled 9.3 s in the executable, 71 % of it in the generated code of SSS's `MUS_MusicSample` (40.8 million calls); the other 6.5 s are in shared libraries, which gprof does not attribute: libm (the function calls `sinf`, `cosf` and `cos` per voice and sample) and libc. No runtime function stands out: a line-level profile spreads the cost over the generated statements of that function, and the libm calls must stay as they are, since the mixer's output bytes are checked against the qb64pe builds (`make sss-audio-test`). The test is slow because it renders a lot of audio, not because qbooster is slow on it: the qb64pe build of the same test needs about six times as much CPU.

## Decision

- `conformance/sss-cpu-limits.txt` lists tests with a CPU limit of their own (`NAME SECONDS`); for those tests it replaces the default for the `ulimit -t` bound, the over-the-limit check and its report, the run-again-alone rule, and the slow report (over half the test's own limit). `QBOOSTER_SSS_CPU_LIMITS` names another file (`scripts/sss-tests-test.sh` uses one); a malformed file stops the run with status 2.
- `music_test` gets 40 s: 1.5 times its highest measured CPU time under load (26.4 s here, 26.5 s in ADR-0003) and about 0.6 times the qb64pe build's CPU time, so a qbooster build still has to stay well faster than the oracle. Its slow report starts at 20 s, the old limit, so a slowdown is still reported before it fails.
- The default stays 20 s for every other test.

## Consequences

- A test is added to the file only with measurements of both builds, as here; the file is not a way to let a regression pass.
- Making `MUS_MusicSample`'s generated code faster (fewer repeated array-element address computations and error checks per statement) is transpiler work for every program, not this test's limit, and is left to #220.

## Evidence

- `scripts/sss-tests.sh`, `scripts/sss-tests-test.sh`, `conformance/sss-cpu-limits.txt`.
- qb64pe build: `scripts/sss-audio-oracle.sh --qb64pe-build` of `tests/music_test.bas` under `scripts/with-qb64pe-lock.sh`, in the dev container; both builds run from a run directory laid out as `sss-tests.sh` lays it out, with `QBRT_AUDIO_DRAIN=never`, CPU time from bash's `times`.
