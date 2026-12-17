# ADR-1359: Timing cases allow for TIMER's midnight wrap

- **Status:** Accepted
- **Date:** 2026-12-16
- **Related:** #359, ADR-1036, ADR-1238

## Context

`sleep_basic` failed `make test` on the `sdl2-macos (host)` job of main's run 49936552741 (commit 0ed5966) with `SLEEP 1 0 -1` for the blessed `SLEEP 1-1 -1`: the first `SLEEP 1` measured `d >= .95` false and `d < 4` true. The case ran from about 23:59:59.8 to 00:00:04.9 UTC by the job log's timestamps (the next case's result came at 00:00:04.85), so its first measurement crossed midnight.

TIMER is the time since local midnight; qb64pe's `func_timer` (libqb `datetime.cpp`, `millis_since_midnight`) reads the system clock's time of day, and qbooster's `qbrt_plat_millis_since_midnight` does the same. Across midnight it falls from about 86400 to 0, so `TIMER(.001) - t` is about -86399 there: negative, which passes every upper bound and fails every lower one. SLEEP counts on the monotonic clock, as libqb's `sub_sleep` and `sub__delay` do (`GetTicks`), so it is not affected. The defect is in the cases, not the runtime: a qb64pe build reads the same time of day, so the cases' arithmetic wraps the same way there.

Every conformance case that timed an interval with two TIMER readings had it: `delay_basic`, `delay_errors`, `environ`, `limit_basic`, `limit_errors`, `limit_rate`, `limit_rate_short`, `limit_reseed`, `sleep_basic`, `snd_raw_realtime`, `timer_resolution`, `win_limit_display`, `win_limit_display_short` and `win_sleep_key`.

## Decision

- Each such case adds a day to a negative difference (`IF d < 0 THEN d = d + 86400`), or for an absolute difference takes the shorter way round the day. The cases were re-blessed from qb64pe 4.5.0 because their source changed; the expected output is unchanged.
- These lines do not move to a `' requires:` case (ADR-1036): the result does not depend on the host, only on the time of day the run happens to cross, which any host reaches.
- The headless backend takes `QBRT_TIME_OF_DAY_MS=N` (0 to 86399999), a test-only setting that moves its time of day (TIMER, `TIME$`, `DATE$`) so that it reads N ms past midnight when the program starts; the monotonic clock is untouched. The sdl2 backend reads the time of day from the headless backend, so it applies there too.
- `scripts/midnight-test.sh`, run by `make test`, checks the setting, checks that a bad value is refused, and runs every conformance case that reads TIMER with the time of day 150 ms before midnight at the start, so the first measurement of each timing case crosses it. Before this change it reproduced the failure on Linux (`SLEEP 1 0 -1`, host-driven and straight through).

## Consequences

- A new case that times something with TIMER and forgets the wrap fails `make test` in `scripts/midnight-test.sh` when its first measurement starts within 150 ms of the program's start. A measurement that starts later is not crossed by that run; such a case relies on review.
- `datetime` compares `DATE$` read at two moments a few statements apart; a run crossing midnight between them could still differ. The window is a few microseconds and it is not changed here.
