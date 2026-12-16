# ADR-1319: `_LIMIT` cases start after the program's first millisecond

- **Status:** Accepted
- **Date:** 2026-12-16
- **Related:** #319, ADR-1209, ADR-1036

## Context

The oracle job `bless-check` of run 49875520960 (PR #315, which made it check every case) found qb64pe printing `loop 0 -1` for `conformance/limit_basic`, whose blessed first line is `loop-1 -1`: 11 calls of `_LIMIT 20` took less than .35 s by `TIMER` on the runner.

`sub__limit` (libqb `src/datetime.cpp`) keeps its frame clock in a static `prev` and takes `prev == 0` to mean "no call yet". It reads `GetTicks()`, which on Linux counts milliseconds of `CLOCK_MONOTONIC` from `clock_init()`, the first statement of `main` in `libqb.cpp`. A call while `GetTicks()` is 0 sets `prev` to 0, so the next call is a first call again: every `_LIMIT` in the program's first millisecond returns at once, and pacing starts only from the first call after it. `limit_basic`'s loop was the program's first statement, with nothing in its body, so all 11 calls could land in that millisecond.

Measured in the dev container (qb64pe 4.5.0, `DECLARE LIBRARY` on `GetTicks`), `GetTicks()` at the first statement of a console program was 1 to 18 ms; 1 ms in 20 of 2000 runs, never 0. The loop itself took 500 to 503 ms monotonic in every run, idle and with 24 busy processes. A faster host reaching the program's code within the first millisecond is the remaining step to `loop 0`. The job log supports that reading over a wall-clock step under `TIMER`: the runner spent 1.56 s on `limit_basic`, compile included, where other small cases took .67 to .83 s; a paced run lasts 1.8 s (0.5 s, 0.8 s and 0.5 s for its three loops), an unpaced first loop .9 s.

qbooster's port (`qbrt_limit`) marks the first call with a flag, so it paces from the first call whatever the clock reads, and its output for these cases does not depend on when the program starts.

## Decision

- A case whose first `_LIMIT` is near the program's start calls `_DELAY .05` first, so `GetTicks()` is past 0 at that call. `limit_basic` and `limit_reseed` (whose "second call waits a period" has the same weakness) do so and are re-blessed because the cases changed; their outputs are unchanged.
- No `' requires:` property: the difference comes from when qb64pe's program reaches its code, not from a property of the host that qbooster inherits.
- `limit_rate`, `limit_rate_short`, `win_limit_display` and `win_limit_display_short` are unchanged: their first `_LIMIT` is followed by `_DELAY .1`, so the loop's first frame re-seeds whether or not that call seeded the clock. `limit_errors` never makes a valid call. `sub__delay` and `sub_sleep` take their base from `GetTicks()` without a sentinel, so `delay_basic`, `delay_errors` and `sleep_basic` are not affected.

## Consequences

- The cases test `_LIMIT`'s pacing, not the first millisecond of a qb64pe program. qbooster does not reproduce the unpaced first millisecond; no case pins it.

## Evidence

- `/opt/qb64pe/internal/c/libqb/src/datetime.cpp` (`sub__limit`, `GetTicks`, `clock_init`), `/opt/qb64pe/internal/c/libqb.cpp` (`main`) in the dev image.
- Run 49875520960, job `bless-check` (log timestamps 18:47:14.525 and 18:47:16.083 around `limit_basic`).
- `conformance/limit_basic.bas`, `conformance/limit_reseed.bas`.
