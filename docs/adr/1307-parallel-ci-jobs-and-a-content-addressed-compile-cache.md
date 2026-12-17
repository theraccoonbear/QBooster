# ADR-1307: CI's long jobs run as parallel jobs; the SSS compiles reuse objects from a content-addressed cache

- **Status:** Accepted
- **Date:** 2026-12-16
- **Related:** issue #307; ADR-1083, ADR-1049, ADR-0003, ADR-1062, ADR-1054

## Context

A pull request's `ci.yml` run took about 5 minutes of wall clock (run 49839076181 on `main` 5m24s; run 49855357786 on PR #303 5m12s). Three jobs set it, each running several long suites one after the other: `host-driven` (three `make test` variants of 66-72 s each, then the sanitizer runs), `sdl2` (`make test` 78 s, `make sss-test` 108 s, the Xvfb pass 44 s, the XTest cases 20 s) and `host-driven-sss` (`make sss-test` 141 s, `make sss-game` 56 s, then audio, render and playthrough). The arm portability job took about 4 minutes. Once `libretro` also ran SSS's playthrough through the core, it took 4m50 (run 49860848476 on `main`: `libretro-test.sh --sss` 167 s, `sss-playthrough.sh --libretro` 75 s).

Most of that time is C compiles of generated programs. SSS's game is one translation unit of about 16 MB, about 40 s at `-O2` on one core; it is compiled in up to six jobs per run. `scripts/sss-tests.sh` compiles each of SSS's 67 console tests in each of the three sss-test jobs; on an 8-core host the compiles summed to 1568 s of 1693 s of phase time, the runs to about 100 s. A compile's output is a function of the preprocessed translation unit, the command line and the toolchain, and most pull requests change neither the generated C of most programs nor the runtime headers.

GitHub's documented limit for standard hosted runners is 20 concurrent jobs per account on the Free plan, 40 on Pro, of which 5 macOS (docs.github.com, "Actions limits", read 2026-12-16).

## Decision

- **Parallel jobs.** The long jobs are split; every new job runs exactly the commands of the steps it took over, and is in the needs list and the `scripts/ci-gate.sh` arguments of "All checks pass":
  - `host-driven` (`make test EXEC=host`, `rt-test`, the two sanitizer runs), `host-driven-watchdog` (zero poll budget and `--watchdog`), `host-driven-sdl2` (the SDL2 build's cases host-driven);
  - `sdl2` (cases, rt-test, audio, Xvfb, XTest) and `sdl2-sss` (the SSS console tests);
  - `host-driven-sss` (console tests and audio oracle) and `host-driven-sss-game` (game, render scenes, playthrough);
  - `libretro` (`scripts/libretro-test.sh --sss`) and `libretro-playthrough` (`scripts/sss-playthrough.sh --libretro`, which builds its own core);
  - `portability` on arm as two matrix entries, part `cases` and part `sss`; macOS keeps one job for both parts, because macOS runners are limited to 5 at once per account.

  A job that runs a suite after another job's suite no longer depends on that suite passing, so a failure in one does not hide the other's result.
- **Compile cache.** `scripts/cc-cached.sh OBJ SRC CC ARG...` compiles one C file to an object. `scripts/cc-program.sh`, through which every generated program is compiled (each part of a split program separately, ADR-1309), sends each compile through it when `QBOOSTER_CC_CACHE` is set; the link always runs. With `QBOOSTER_CC_CACHE=DIR`, an object is stored under the SHA-256 of: the compile's argument list (compiler, flags, source path); `GCC_EXEC_PREFIX` and `COMPILER_PATH`; `$CC -v` and the bytes of the compiler driver, `cc1` and the assembler; and the translation unit as `$CC FLAGS -E` writes it. That covers every file the compile reads (the preprocessed text holds every header, and `__DATE__`, `__TIME__` and `__FILE__` expanded) and every program that writes the object. Only a compile that succeeds and prints nothing is stored, so a hit has no diagnostics to replay. The link and the tests always run.
- **Between runs.** `.github/actions/cc-cache` restores `build/cc-cache/NAME` (NAME is `sss-game` or `sss-tests`) with `actions/cache` under the prefix `cc-NAME-<dev image ID>-`, newest first, and sets `QBOOSTER_CC_CACHE` (passed into the container by `scripts/dev.sh`). The image ID is the digest of the loaded image's configuration, so a cache is only restored into the toolchain that wrote it. One job per set saves (`sss-tests` and `sss-game`): it drops the entries the job did not use and saves only if it stored a new one. Pull request caches are scoped to the pull request; a pull request's first run restores `main`'s.
- The portability jobs do not use the cache: a hosted runner's native toolchain has no image ID, and on macOS the compiler driver is a shim, so the key would not name the compiler.

## Consequences

- Wall clock is set by the longest remaining job instead of the sum of suites; the run uses 6 more jobs (18 per `ci.yml` run, gate included, against 12 when this was measured; 25 against 19 once `sdl2-macos`, `wasm`, `web` and the pages jobs joined), each Linux one paying the dev image load (15-30 s). The path-filtered `oracle`, `sanitize` and `sss-determinism` workflows add one job each when they trigger. The plan is not visible through the API (`plan` is null), but 25 jobs of this repository have run at once without waiting, so the limit is above Free's 20; with Pro's 40, one run (22 jobs before the gate and pages) fits and a second at the same time queues 4 of its jobs, where with 16 jobs two fitted and a third queued. This change adds no macOS job; with `sdl2-macos` (ADR-1304, two matrix jobs) a run takes 3 macOS runners, so a second run at once waits for macOS runners.
- A cache hit is byte-for-byte the object a compile writes (Evidence), so test results do not depend on it. The hit rate depends on the change: a change to a runtime header misses everything; a compiler change misses only the programs whose generated C it changes; changes elsewhere hit. Over the 200 `ci.yml` runs before this change, 84 (42 %) had runtime headers and the dev image unchanged from an earlier run their cache would have been visible to, an upper bound for the game; 53 (26 %) had the compiler unchanged as well, a lower bound.
- A miss costs the key (about 0.3 s per test program: preprocessing, hashing) and the save: the compressed objects of one set, at most about 45 MB (sss-tests) and 8 MB (sss-game) per pull request run that stores.
- Without `QBOOSTER_CC_CACHE` nothing changes: `scripts/cc-program.sh` compiles as before. In CI the variable is set only in the jobs that restore a cache (the SSS console-test, game and libretro jobs), so there the audio oracle's programs and the libretro cores, which also go through `scripts/cc-program.sh`, are cached too.
- The measurements below were taken before qbooster split large programs into parts (ADR-1309), when `scripts/cc-cached.sh` compiled and linked whole programs; since then the cache works per part, so a change to the generated C misses only the parts it changes.
- The `libretro` and `libretro-playthrough` jobs restore the `sss-game` set for their headless build of the game; the libretro cores (`scripts/libretro-core.sh`, `-fPIC`) compile through `scripts/cc-program.sh` too and are stored there, but only the `sss-game` job saves the set, so the cores' objects are not kept between runs.
- macOS stays one job of about 3 to 5 minutes; splitting it would take two of the account's 5 macOS runners per run.

## Evidence

- Through `scripts/cc-program.sh`, after the split into parts (ADR-1309), in the dev image on an 8-core host: `scripts/sss-game.sh` built `sss` and `imgdiff` (16 generated C files) in 14 s with no cache, 15 s with an empty cache (16 objects stored) and 6 s with that cache (16 hits), and the three builds are byte-identical (`cmp`). `scripts/sss-tests.sh -j 8` took 122 s with no cache, 120 s with an empty cache (207 objects stored) and 24 s with that cache (207 hits, none stored); the 67 executables are byte-identical across the three runs and the name and status columns of `results.tsv` are equal.
- Before the split, in the dev image (`scripts/dev.sh`), SSS at `sss.ref`: `sss` and `imgdiff` built by `scripts/sss-game.sh` with no cache, with an empty cache (2 objects stored) and with that cache (2 hits, 4 s instead of 60 s) are byte-identical (`cmp`), and identical to the one-step `cc $CFLAGS -Iruntime/core -o EXE SRC $LIBS`; each stored object is byte-identical to a fresh `cc -c` of its source.
- `scripts/sss-tests.sh -j 8` with no cache (222 s), an empty cache (67 objects stored, 45 MB) and the filled cache (67 hits, 35 s): the 67 executables are byte-identical across the three runs and the name and status columns of `results.tsv` are equal. Timings were taken on a shared host under load (load average about 24 on 8 cores); the miss run's extra time was contention, as a direct timing of one test shows: `-E` 0.12 s, hashing 0.16 s, the compile 22.6 s.
- CI, `ci.yml` (wall clock from the run's creation to the last job's end; runner time summed over jobs):

  | run | wall | longest job | runner time | jobs |
  |---|---|---|---|---|
  | 49855357786 (PR #303, before) | 5m11s | host-driven 5m00s | 34m | 12 |
  | 49860848476 (`main` e1fc323, before) | 5m24s | portability (macos-latest) 5m12s | 38m | 12 |
  | 49866895405 (this change, empty compile cache) | 3m41s | portability (macos-latest, all) 3m29s; longest Linux job libretro 2m49s | 38m | 18 |
  | 49868848187 (this change, filled cache: 67 of 67 sss-tests and 2 of 2 sss-game hits in every job) | 4m43s, of which 37-106 s waiting for runners | portability (macos-latest, all) 3m03s; longest Linux job sdl2 2m52s | 30m | 18 |

  Up to the first of these runs no job waited for a runner: every job started within 5 s of its run, also at 25 jobs of this repository running at once (17:02:44Z on 2026-12-16), so the account's limit is above the Free plan's 20. During the second, four pull requests' runs overlapped and this repository's running jobs stayed at exactly 35-36 from 18:11:07Z to 18:14:26Z, a job starting only when another ended: the account's concurrent-job limit (40 on Pro, the rest presumably used elsewhere on the account) was reached, and this run's jobs waited 37-106 s. On the empty cache the sss-test steps took what they took before (95 s against 90 s); on the filled cache they took 13-19 s and `make sss-game` 3 s against 57 s. The cache steps took 3 s or less.

## Addendum: a new push to a pull request cancels its older run

- **Date:** 2026-12-17

### Context

Every `ci.yml` run asks for four macOS jobs (`sdl2-macos (straight)`, `sdl2-macos (host)`, `portability (macos-latest, all)`, `ios`), about 33 runner-minutes, and the account runs at most 5 macOS jobs at once (docs.github.com, "Actions limits", read 2026-12-17: 5 on Free, Pro and Team, shared with larger runners). On 2026-12-17 (UTC) macOS jobs waited up to 62 min for a runner before starting, and at 05:09Z queued ones had waited up to 70 min; Linux jobs' p90 wait over the same 34 h was 1.6 min. A run whose pull request had been pushed again still ran to the end: over 2026-12-15T18:50Z to 2026-12-17T04:56Z, 19 pull request runs were still running when a newer commit of the same pull request started its own run, and they spent 169 macOS runner-minutes after that point on a commit nothing would merge. For example, run 49971367373 (PR branch `test/qb64pe-compile-tests-374`) waited 27-62 min for its macOS jobs and ran all four after run 49972095517 had started for the branch's next commit.

### Decision

- `ci.yml`, `oracle.yml`, `sanitize.yml` and `sss-determinism.yml` have a workflow-level `concurrency` group. For a `pull_request` event the group is the workflow and the pull request number, with `cancel-in-progress: true`: a new run for a pull request cancels that pull request's older run of the same workflow, queued or running, and its jobs give their runners back.
- Every other event (pushes to `main`, schedules, manual runs) gets a group of its own run ID and `cancel-in-progress: false`, so no such run is ever cancelled or replaced. A plain shared group would not do for `main`: GitHub keeps one running and one pending run per group and cancels the pending one when a third arrives, whatever `cancel-in-progress` says (the same mechanism as #407).
- Merge-train branches are pull requests like any other: only a train's older commits lose their run; the latest head always runs to the end.
- The `pages` job keeps its own job-level `gh-pages` group unchanged, and `pages-cleanup.yml` keeps its group. A cancelled run's pending `pages` job leaves that group, so this does not add to #407; a deploy cancelled mid-way is replaced by the newer run's deploy of the same `pr-N/`.

### Consequences

- `scripts/merge-pr.sh` judges only the pull request's head: `gh pr checks` reads the checks of the head commit. On PR #384 (2026-12-17) it listed only run 49972149915 of the head `f7f351e` and its sibling workflow runs, not the earlier failed runs 49968404433 and 49964658552 of older commits. A cancelled older run's checks therefore stay on a commit merge-pr.sh never looks at.
- The cancelled run's "All checks pass" job (`if: always()`) still runs and fails on the superseded commit; that is not the head, so neither merge-pr.sh nor branch protection on the head sees it. `ci-gate.sh` is unchanged: a job of the head's own run that ends `cancelled` still fails the gate.
- Re-running an older commit's run of a pull request now cancels the head's run in progress; the head's checks then show `cancelled` and merge-pr.sh refuses to merge until the head is run again.
