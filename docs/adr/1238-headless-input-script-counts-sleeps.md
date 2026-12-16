# ADR-1238: While the headless input script plays, sleeps are counted on the clock, not slept

- **Status:** Accepted
- **Date:** 2026-12-16
- **Related:** #238, ADR-1055, ADR-1209

## Context

`win_inkey` failed `make test` on the `macos-latest` portability job with `timed out after 10s` (run 49749448942, attempt 1, job 153256940034; the same case passed on the re-run and on main). It ran on the headless backend from its `QBRT_INPUT` script.

The headless backend hands out a script step at most once per 10 ms of `qbrt_plat_time_ns` (ADR-1055, decision 3). The input cases poll in a loop with `_DELAY 0.01` whenever `INKEY$` or `_KEYHIT` is empty. A tap is two steps; after a press the next read comes within 10 ms of it and finds nothing, so it sleeps, and the release that follows it is a read that finds nothing as well. So each step costs one of the program's sleeps: `win_inkey`'s 143 script lines (about 280 steps) take about 280 sleeps of 10 ms, 3.0 to 3.9 s on Linux with the compile. ADR-1209 measured a 9 ms sleep on the macOS runner at 40.8 to 54.3 ms on average during `make test` (91 to 107 ms at most): 280 sleeps of 40 ms or more pass the 10 s run limit. The case's length is the number of its sleeps times the host's sleep, so a longer run limit would only move the threshold.

A test-only knob reproduces this on Linux: with `QBRT_SLEEP_GRAIN_MS=N` every sleep of the headless backend is rounded up to the next multiple of N ms above it.

| grain | before | after |
|---|---|---|
| none | 12 of 12 input cases pass | 12 of 12, 20 runs in 20 at `-j 12` |
| 20 ms | 12 of 12 | |
| 40 ms | `win_inkey` times out (10.7 s) | |
| 50 ms | `win_inkey` times out, 5 runs in 5 | 12 of 12, 20 runs in 20 at `-j 12` |
| 100 ms | `win_inkey` and `win_keys_hit` time out | 12 of 12 |
| 1000 ms | | 12 of 12 |

## Decision

- While an input script has steps left (a pending `wait FILE` counts), `qbrt_plat_sleep_ns` of the headless backend does not sleep: it adds the time asked for to an offset that `qbrt_plat_time_ns`, TIMER's milliseconds since midnight and the local date and time all include. The program and the script then see the times of a host whose sleep is exact, and a run's wall time no longer depends on the host's sleep or load. After the last step, sleeps are slept again; the clocks keep the offset, so they never go back.
- The step pacing itself is unchanged: at most one step per 10 ms of that clock, the first after a `wait` at once. The program's interleaving of reads, sleeps and steps is the one a fine-sleep host gives, so the blessed outputs are unchanged.
- `QBRT_SLEEP_GRAIN_MS=N` (1 to 1000) stays in the headless backend as the test-only way to simulate a coarse sleep. `scripts/headless-input-test.sh`, run by `make test`, checks that the grain lengthens sleeps with no script, that with script steps left `delay_basic` sleeps nothing and prints its blessed output, that every input case passes with a 100 ms grain, and that a bad grain is refused.

## Consequences

- The sdl2 backend reaches the same clock and sleep (`runtime/backends/sdl2/layer.h`), so an sdl2 build run with `QBRT_INPUT` behaves the same. Runs with real injected input (`QBOOSTER_INPUT_INJECT`, xinject under Xvfb) have no `QBRT_INPUT` and sleep as before; they run on Linux only.
- A program that sleeps while it waits for a step that never comes runs through its sleeps at once: the input cases' loops end on their `n > 1000` bounds and the case fails on its output instead of timing out.
- The controller script (`QBRT_PADS`, ADR-1056) is paced by polls, not time, and is not affected.

## Evidence

- CI run 49749448942, attempt 1: `FAIL win_inkey: timed out after 10s`, `conformance: 460 passed, 1 failed, 9 skipped`.
- The table above: `QBRT_SLEEP_GRAIN_MS=N scripts/conformance.sh -j 4` (or `-j 12`) on the twelve cases with `'> ` lines, on an x86-64 Linux host, before and after the change.
- `scripts/headless-input-test.sh`; `runtime/backends/headless/headless.c` (`qbrt_plat_sleep_ns`, `qbrt_plat_time_ns`, `wall_time`).
