# ADR-1209: `_LIMIT`'s tight rate bound needs a host whose sleep is fine-grained (`fine-sleep`)

- **Status:** Accepted
- **Date:** 2026-12-16
- **Related:** #209, #277, #189, #58, ADR-1036

## Context

`conformance/limit_rate` (300 frames of `_LIMIT 60`; qb64pe 4.5.0 takes 4.984 s; the case accepts 4.9 to 8 s) failed on the `macos-latest` portability job with `timed out after 10s` (run 49731603865, attempt 1) and passed on the re-run.

A diagnostic run on that runner (run 49738271910, three jobs, 5 CPUs each) timed the case's loop and `nanosleep` of 9 ms, the longest sleep `_LIMIT` asks for (`qbrt_limit`, a port of `sub__limit`):

| condition | 9 ms sleep, mean | 9 ms sleep, max | 300 frames took | longest frame gap |
|---|---|---|---|---|
| idle | 29.6 to 36.6 ms | 55 to 59 ms | 6.1 to 6.9 s | 0.056 s |
| 10 busy processes | 24.6 to 29.5 ms | 45 to 47 ms | 5.2 to 5.5 s | 0.047 s |
| during `make test` | 40.8 to 54.3 ms | 91 to 107 ms | 6.4 to 13.9 s | 0.107 s |

During `make test` the case itself timed out in all three jobs. On Linux a 9 ms sleep returns within a fraction of a millisecond of the time asked for, and the case passes there (4.984 s on the development host, every Linux CI job so far).

`sub__limit` catches up a frame that is up to 32 ms late and re-seeds its frame clock after a later one. When every sleep overshoots by 20 to 100 ms, most frames are re-seeded, so the rate falls below 60 on that host for qb64pe's algorithm as much as for qbooster's port: the 8 s bound measures the host's sleep, not qbooster.

## Decision

- A new platform property `fine-sleep`: a sleep of a few milliseconds returns close to the time asked for. `scripts/probe-platform.c` reports it on Linux (`__linux__`), the hosts where it has been measured to hold; it is a compile-time property, so the probe's answer does not depend on load. x86-64 hosts are Linux in CI, so `limit_rate` still runs on every x86-64 job (ADR-1036). It also reports it under Emscripten (`__EMSCRIPTEN__`, `make TARGET=wasm`; ADR-1064). Without pthreads, Emscripten's sleep waits in a loop on the clock, and `limit_rate` passed under node with both the JSPI and the Asyncify build.
- `limit_rate` keeps its frames, bounds and blessed output and gains `' requires: fine-sleep`.
- A new case `limit_rate_short` runs everywhere: 60 frames of `_LIMIT 60` take at least 59 periods (accepts 0.96 s or more; the rate is never above 60) and less than 8 s. The worst frame gap measured on the macOS runner, 0.107 s, bounds 60 frames by 6.4 s, inside both the 8 s bound and the 10 s run limit.

## Consequences

- On macOS the upper bound of `_LIMIT`'s rate is checked only loosely (8 s for 60 frames); the lower bound, which does not depend on the host, is checked everywhere.
- A host that reports `fine-sleep` but sleeps coarsely would fail `limit_rate`; that is a reason to narrow the property, not to widen the bound.

## Evidence

- `conformance/limit_rate.bas`, `conformance/limit_rate_short.bas`, both blessed from qb64pe 4.5.0 in the dev container.
- `scripts/probe-platform.c`; CI runs 49731603865 (attempt 1) and 49738271910 (branch `diag/limit-rate-209`).

## Addendum: `win_limit_display` (#277)

`conformance/win_limit_display` (120 frames of `_LIMIT 60`, each drawn and presented by `_DISPLAY`; accepts 1.9 to 4 s) failed on the `macos-latest` portability job: on main 39a8b41 (run 49808419094) and on PR #223 (run 49803212279), both in the host-driven step, with `d < 4` false. On that runner a window case runs on the headless backend, so the case times the same `_LIMIT` loop as `limit_rate`, with an upper bound of about 33.6 ms per frame.

A diagnostic run on that runner (run 49810181871, branch `diag/win-limit-display-mac`: two macOS jobs, 3 CPUs each, the case's comparisons replaced by its value, each condition 4 times per job) measured:

| condition | 9 ms sleep, mean | 9 ms sleep, max | 120 frames, straight | 120 frames, host-driven |
|---|---|---|---|---|
| idle | 31.9 to 32.6 ms | 47 to 50 ms | 2.10 to 2.31 s | 2.13 to 3.79 s |
| during the whole suite, `-j 3` | 35.7 to 45.8 ms | 81 to 93 ms | 3.07 to 4.56 s | 3.33 to 4.71 s |

In the same jobs the unchanged case failed in 13 of the 16 runs of the whole suite (8 per job, half of them host-driven, the timing variants running alongside), straight and host-driven alike. On Linux the loop takes 1.984 s in both modes. With the headless backend's `QBRT_SLEEP_GRAIN_MS` (every sleep rounded up to a multiple of N ms), Linux reproduces the failure: 120 frames take 2.0 s at 20 and 30 ms, 2.2 s at 35 ms, 2.9 s at 40 ms and 6.0 s at 50 ms, the same in both modes. The handoff of host-driven execution plays no part. The bound measures the host's sleep, as `limit_rate`'s does.

- `win_limit_display` keeps its frames, bounds and blessed output and gains `' requires: fine-sleep`.
- A new window case `win_limit_display_short` runs everywhere: 60 presented frames take at least 59 periods (accepts .96 s or more) and less than 8 s. On the runner above the 60 frames of `limit_rate_short` took at most 2.52 s under the suite's load. With `QBRT_SLEEP_GRAIN_MS=100` on Linux the new case passes, and `win_limit_display` times out.
