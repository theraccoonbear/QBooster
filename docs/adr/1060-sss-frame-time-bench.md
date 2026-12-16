# ADR-1060: SSS's frame-time bench compares the qbooster build with two qb64pe builds, unpinned, on demand

- **Status:** Accepted
- **Date:** 2026-12-16
- **Related:** #60 (this decision), #39, #52, #58; ADR-1049, ADR-1054, ADR-1062, ADR-1083

## Context

M4 (#39) asks that the qbooster build of SSS's game take no longer per frame than the qb64pe build on SSS's bench scripts, on the reference machine (the i7-6700 development box).

SSS has its own bench (SSS #394, `src/sys/bench.bas`, `tools/container/in/bench.sh`, `docs/testing.md` "Frame-time bench"): `sss --input-script tests/bench/SCRIPT.txt --bench FILE` plays a seeded script flat out (input-script runs skip the 60 fps throttle), times each rendered frame in ten phases with `TIMER(0.001)` (`sim`, `backdrop`, `scene_build`, `raster`, `particles`, `overlay`, `fx`, `hud`, `rest`, `total`) and writes avg, p95 and worst milliseconds per phase. `tests/bench/bench.txt` is level 2 under fire with a boss explosion every 100 frames, `level1.txt` level 1 with the same movement; both 1800 frames, `--god`, `--seed 1`.

Facts that shape the comparison, established on this machine:

- **qb64pe does not optimise by default.** `source/qb64pe.bas` adds `-O2` to the program's C++ flags only when `OptimizeCppProgram` is on (lines 13058-13068 of the 4.5.0 install in the dev image); `/opt/qb64pe/settings/config.ini` has `OptimizeCppProgram=False`, and SSS's `tools/buildqb` (`qb64pe -w -x`) does not change it. So the build SSS ships compiles the generated C++ without optimisation; `-f:OptimizeCppProgram=true` on the command line turns it on for one compile.
- **The qb64pe build is multi-threaded; the qbooster build is not.** Pinned with `taskset` to one CPU (with its Xvfb), the qb64pe build's `total` on `bench.txt` was 18.1 ms per frame (median of 7, CPU 7, load 3.5 to 17); unpinned, 4.4 ms (median of 7, load 3.4 to 6.7). Even `sim`, which draws nothing, went from 0.66 to 2.05 ms. The qbooster build was 1.9 and 1.1 ms. Pinning to one CPU therefore measures qb64pe's threads competing for that CPU more than the program.
- **`rest` is not like for like.** It holds `_DISPLAY`. The headless backend's `qbrt_plat_present_frame` returns at once unless frame output is asked for (`runtime/backends/headless/headless.c`); the qb64pe build hands the frame to its display thread, which draws it with OpenGL under Xvfb. The other phases are the program's own work in both builds.
- `perf` is installed neither on the host nor in the dev image; SSS's phase counters are the profile.

## Decision

- **`scripts/sss-bench.sh` (`make sss-bench`, in the dev container: `scripts/dev.sh make sss-bench`).** It builds three games with `scripts/sss-game.sh`: `qbooster` (headless backend, the project's `-O2`), `qb64pe` (as `tools/buildqb` builds it) and `qb64pe-o2` (the same with `-f:OptimizeCppProgram=true`, new option `--qb64pe-o2` of `scripts/sss-game.sh`). Each run is SSS's own bench invocation, from a fresh launch folder, under `timeout`, stdin from `/dev/null`; the qb64pe builds run under `xvfb-run` with SSS's screen size. Builds take turns run by run (default 5 runs per build and script; `bench` and `level1`). Printed: per run, wall-clock and CPU time (user + system, children included) and the load average at its start; per phase, the median and spread (max - min) of the per-run averages, and the ratio of the qbooster median to each qb64pe median. It exits non-zero only when a build or run fails.
- **Not pinned by default.** `--cpu LIST` (`make sss-bench CPU=LIST`) pins every run with `taskset -c`, for comparing a single-threaded change against itself; the cross-build comparison is unpinned, for the reason above.
- **A measurement, not a gate.** `.github/workflows/sss-bench.yml` runs it only on `workflow_dispatch` and uploads the tables. Shared runners are not the reference machine and their timings move with their neighbours; nothing in `ci.yml` depends on it. The reference numbers are the ones below, taken on the reference machine.

## Results

i7-6700 (4 cores, 8 threads), Fedora-based host (Bazzite 44), dev image (`scripts/dev.sh`, GCC of Ubuntu 24.04, qb64pe 4.5.0), SSS f360ad9, `make sss-bench RUNS=7` unpinned. Other builds ran on the machine at the same time; the 1-minute load average at each run's start was 3.4 to 6.7 (`bench`) and 4.5 to 7.3 (`level1`). Median (spread) of the per-run averages, ms per frame:

`tests/bench/bench.txt`

| phase | qbooster | qb64pe | qb64pe -O2 | qbooster / qb64pe | qbooster / qb64pe -O2 |
|---|---|---|---|---|---|
| sim | 0.124 (0.136) | 0.661 (0.433) | 0.216 (0.119) | 0.19 | 0.57 |
| backdrop | 0.231 (0.224) | 0.423 (0.251) | 0.416 (0.220) | 0.55 | 0.56 |
| scene_build | 0.040 (0.041) | 0.281 (0.195) | 0.115 (0.081) | 0.14 | 0.35 |
| raster | 0.296 (0.261) | 1.616 (1.080) | 0.583 (0.337) | 0.18 | 0.51 |
| particles | 0.119 (0.145) | 0.401 (0.281) | 0.265 (0.205) | 0.30 | 0.45 |
| overlay | 0.020 (0.038) | 0.077 (0.075) | 0.059 (0.048) | 0.26 | 0.34 |
| fx | 0.003 (0.007) | 0.019 (0.016) | 0.012 (0.011) | 0.16 | 0.25 |
| hud | 0.081 (0.105) | 0.247 (0.107) | 0.136 (0.078) | 0.33 | 0.60 |
| rest | 0.148 (0.128) | 0.632 (1.165) | 0.347 (0.293) | 0.23 | 0.43 |
| **total** | **1.058 (1.024)** | **4.360 (3.578)** | **2.071 (1.311)** | **0.24** | **0.51** |
| wall s per run | 2.163 (2.080) | 8.556 (6.773) | 4.332 (2.401) | 0.25 | 0.50 |
| CPU s per run | 2.143 (1.904) | 12.942 (7.436) | 6.382 (3.415) | 0.17 | 0.34 |

`tests/bench/level1.txt`

| phase | qbooster | qb64pe | qb64pe -O2 | qbooster / qb64pe | qbooster / qb64pe -O2 |
|---|---|---|---|---|---|
| sim | 0.108 (0.113) | 0.681 (0.272) | 0.213 (0.083) | 0.16 | 0.51 |
| backdrop | 0.234 (0.138) | 0.478 (0.163) | 0.431 (0.132) | 0.49 | 0.54 |
| scene_build | 0.036 (0.031) | 0.271 (0.093) | 0.092 (0.046) | 0.13 | 0.39 |
| raster | 0.251 (0.177) | 1.497 (0.620) | 0.510 (0.185) | 0.17 | 0.49 |
| particles | 0.002 (0.003) | 0.027 (0.032) | 0.013 (0.025) | 0.07 | 0.15 |
| overlay | 0.022 (0.026) | 0.070 (0.040) | 0.054 (0.034) | 0.31 | 0.41 |
| fx | 0.003 (0.005) | 0.018 (0.011) | 0.014 (0.001) | 0.17 | 0.21 |
| hud | 0.090 (0.095) | 0.269 (0.113) | 0.141 (0.068) | 0.33 | 0.64 |
| rest | 0.155 (0.075) | 0.687 (0.632) | 0.324 (0.172) | 0.23 | 0.48 |
| **total** | **0.903 (0.643)** | **4.003 (1.946)** | **1.734 (0.689)** | **0.23** | **0.52** |
| wall s per run | 1.885 (1.349) | 7.938 (3.966) | 3.687 (1.544) | 0.24 | 0.51 |
| CPU s per run | 1.868 (1.290) | 11.911 (4.951) | 5.397 (2.068) | 0.16 | 0.35 |

The spreads come mostly from one or two runs that met a burst of other load (for example `bench` run 7: 2.0, 7.7 and 2.8 ms); in the runs at load 3.4 to 4.6 the qbooster `total` was 0.99 to 1.17 ms and the qb64pe one 4.15 to 4.44 ms. Two earlier pinned sittings (CPU 7, 7 runs, load 3.5 to 17) gave `total` ratios of 0.11 (`bench`) and 0.12 (`level1`) against `qb64pe`, and 0.24 to 0.31 against `qb64pe-o2`.

The qbooster build takes less time than both qb64pe builds in every phase of both scripts, so no phase is slower and no hot-spot issue is filed. The closest are `backdrop` (0.49 to 0.56) and `hud` (0.60 to 0.64 against `-O2`).

## Consequences

- #39's frame-time item holds on the reference machine: average `total` per frame 0.24 (`bench`) and 0.23 (`level1`) of the qb64pe build's, and about half of a qb64pe build with `-O2`.
- The headless build does not present frames, so `rest` favours it; the other phases carry the comparison. A like-for-like presentation comparison needs the SDL2 build (ADR-1054) under Xvfb, which this bench does not run.
- Numbers depend on the machine and on its load; the bench records the load with every run, and a comparison is made within one sitting.
- The bench adds about 3 minutes of runs (5 runs, two scripts) to the three builds (2 to 4 minutes each for the qb64pe builds in the dev container).

## Evidence

- `scripts/dev.sh make sss-bench RUNS=7` (the tables above), `scripts/dev.sh scripts/sss-bench.sh --no-build --runs 7 --cpu 7` (the pinned figures).
- `source/qb64pe.bas` lines 13058-13068 and `settings/config.ini` in `/opt/qb64pe` of the dev image (`OptimizeCppProgram`).
- `runtime/backends/headless/headless.c` (`qbrt_plat_present_frame`).
- SSS `src/sys/bench.bas`, `tools/container/in/bench.sh`, `tests/bench/bench.txt`, `tests/bench/level1.txt`, `docs/testing.md`.
