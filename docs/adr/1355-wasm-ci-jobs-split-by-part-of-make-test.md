# ADR-1355: CI's wasm jobs run one part of make test each

- **Status:** Accepted
- **Date:** 2026-12-16
- **Related:** issue #355; ADR-1064, ADR-1307, ADR-1309, ADR-1083

## Context

After ADR-1307 split CI's long native jobs, the two `wasm` jobs (one per yield mechanism, ADR-1064) set the wall clock of every `ci.yml` run. Each ran, one after the other, `make TARGET=wasm test`, `rt-test`, `make test` again in the stress setting (`QBRT_POLL_BUDGET_NS=0`, `WATCHDOG=1`) and, for Asyncify, `scripts/asyncify-check.sh` with and without `--watchdog`.

Step times on `main` (run 49960332673, 06bb790, the first run after ADR-1307; dev image restored from the cache):

| job | total | dev image | `make test` | `rt-test` | stress `make test` | asyncify-check (two runs) |
|---|---|---|---|---|---|---|
| wasm (jspi) | 20m13s | 66 s | 566 s | 2 s | 567 s | - |
| wasm (asyncify) | 21m38s | 68 s | 496 s | 2 s | 489 s | 232 s |

Within the jspi job's `make test` (its log's timestamps): the script tests 100 s (`host-test.sh` 43 s, `headless-input-test.sh` 26 s, `midnight-test.sh` 24 s), `conformance.sh` 305 s, `conformance.sh --split` 141 s, `browser-keys-test.sh` 20 s; the stress run is the same within a few seconds. In that run the longest other jobs were `ios` 12m57s and `android` 12m51s, then `portability (macos-latest, all)` 6m40s and `sdl2-macos (straight)` 6m35s; the longest Linux job in the dev image was `web` 5m33s.

Where a case's time goes, in the emscripten image on an 8-thread development host (shared, load average 35 to 38), 40 conformance cases (every ninth), each phase run alone:

| mechanism | qbooster | `emcc -c` | link | node |
|---|---|---|---|---|
| asyncify | 0.4 s | 11.6 s | 142.8 s | 4.0 s |
| jspi | 0.4 s | 12.3 s | 157.9 s | 4.6 s |

The link is about 90 % of a case. `EMCC_DEBUG=1` on one jspi link (3.5 s): JS symbol generation 0.9 s, the program's JS glue 0.7 s, `wasm-opt` 0.4 s, the JS minifier 1.3 s, the rest under 0.1 s each. The symbol generation is not cached because the image's Emscripten cache is frozen (`FROZEN_CACHE`, ADR-1083), and Emscripten skips its symbol-list cache then; the other steps produce the program's own output.

## Decision

- **`make test PART=...`.** The Makefile's `test` target takes `PART=scripts` (the script tests, and under `TARGET=wasm` `browser-keys-test.sh`), `PART=cases` (`conformance.sh`) or `PART=split` (`conformance.sh --split`); several may be given. Without `PART`, `make test` runs every part, in the same order as before; any other value is an error. The parts are the commands of the target, so `make test` and the three parts together run the same commands.
- **The `wasm` matrix.** CI's `wasm` job is a matrix of mechanism (`jspi`, `asyncify`) and part, each in its own job:
  - `cases`: `make test PART=cases`;
  - `cases-stress`: the same in the stress setting;
  - `split`: `make test PART=split`, then the same in the stress setting;
  - `scripts`: `make test PART=scripts`, `make rt-test`, then `make test PART=scripts` in the stress setting;
  - for Asyncify only, `asyncify-check`: `scripts/asyncify-check.sh` and `scripts/asyncify-check.sh --watchdog`.

  Every job first builds with `WERROR=1`. Within a job, a later step runs after an earlier one fails (`!cancelled()`), so one failure does not hide another. The job keeps its id, so the gate's `needs` list and `scripts/ci-gate.sh` arguments are unchanged: the matrix's result is its jobs' combined result.
- **`scripts/web-build.sh`** builds through `scripts/cc-program.sh` (ADR-1309): the parts of a split program, SSS's game among them, compile in parallel, once per mechanism, and the Asyncify link still goes through `scripts/asyncify-link.sh` (`--wrap-link`).
- **No compile cache for the wasm cases.** `emcc -c` is under a tenth of a case's time, so caching objects the way `scripts/cc-cached.sh` does for the SSS programs (ADR-1307) would save at most that; the links would all still run.

## Consequences

- Each mechanism's suites run side by side: the longest wasm jobs are now `asyncify-check` and the plain `cases` jobs, about 6 minutes each, against 20 to 22 before (see Evidence). The assurance is the same: the same cases and script tests, in both settings, for both mechanisms, plus `rt-test` and `asyncify-check`, all gating.
- A `ci.yml` run has 7 more jobs (9 wasm jobs instead of 2), each paying the dev image load (about 70 s). With the account's concurrency limit (ADR-1307: about 40 at once), two runs at once wait for runners sooner.
- The native jobs still run `make test` without `PART`, unchanged.
- The link's fixed cost (the JS steps above) stays; it is the cost of building the program that is tested.

## Evidence

- `make -n test` without `PART` lists the same commands as before; `PART=scripts`, `cases` and `split` list only theirs; `PART=bogus` stops with `PART must be scripts, cases or split, not 'bogus'`.
- CI, `ci.yml`, job times from start to end:

  | run | longest wasm job | longest other jobs |
  |---|---|---|
  | 49960332673 (`main` 06bb790, before) | wasm (asyncify) 21m38s, wasm (jspi) 20m13s | ios 12m57s, android 12m51s, portability (macos-latest, all) 6m40s, sdl2-macos (straight) 6m35s |
  | 49968308432 (this change) | wasm (asyncify, asyncify-check) 6m25s | ios 12m49s, android 10m15s, sdl2-macos (straight) 7m19s, sdl2-macos (host) 6m34s, portability (macos-latest, all) 4m53s |

  The wasm jobs of the second run, start to end: asyncify `asyncify-check` 6m25s, `cases` 5m50s, `cases-stress` 5m52s, `split` 6m01s, `scripts` 4m33s; jspi `cases` 6m16s, `cases-stress` 5m04s, `split` 5m22s, `scripts` 4m27s. Every one ended within 6m28s of the run's creation; the dev image step took 44-71 s of each. The macOS jobs of that run waited 12 to 26 minutes for a runner (other pull requests' runs held the account's macOS runners), so that run's wall clock was set by them.
- `web`: `make TARGET=wasm web-test` took 257 s before (run 49960332673) and 252 s with this change; SSS's C compile is a small part of it (the cases are built and run in Chrome one after another), so building SSS through `scripts/cc-program.sh` saves little there. On the development host (load average 4 to 19, so only indicative), `make TARGET=wasm web` took 268 s and 340 s at origin/main and 233 s with this change.
