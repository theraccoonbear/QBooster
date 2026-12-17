# ADR-1374: QB64-PE's own compile_tests run through qbooster as a per-test ratchet, fetched each run, with nothing of them committed

- **Status:** Accepted
- **Date:** 2026-12-16
- **Related:** issues #374, #316 (M6), #385, #386, #387, #388, #389, #390; ADR-0003, ADR-0015, ADR-1036, ADR-1041, ADR-1049, ADR-1083, ADR-1317, ADR-1343

## Context

QB64-PE keeps its own test programs in `tests/compile_tests/` of its repository: 254 `.bas` files in 69 category directories. `tests/compile_tests.sh` compiles each one; the 210 with a `NAME.output` beside them are also run (on Linux under `xvfb-run`, with the results directory and `CATEGORY-NAME` as arguments, launched from the category directory) and their stdout and stderr compared with that file. They cover much of what M6 has to add, so they are a demand signal and a check that is independent of this project's own cases.

### Licence

At v4.5.0 (commit c8c207fd4553d3bb262eb5f4fcd6327fdaeafd6b, the oracle's version) the repository has no licence that covers the whole tree:

- `COPYING.txt` holds one line: "Please refer to licenses/README.md for licensing details."
- `licenses/README.md` lists the licences of what is linked into compiled programs. Its "QB64 Phoenix Edition Runtime" table maps `license_qb64.txt` (MIT) to libqb only: `internal/c/libqb.cpp, internal/c/libqb/, internal/c/qbx.cpp`. `tests/` and `source/` are named nowhere.
- `licenses/license_qb64.txt` is headed "License of QB64-PE runtime".
- No file under `tests/compile_tests/` has a licence or copyright header; its `*.license` files are expected outputs of `-f:GenerateLicenseFile`.
- GitHub's licence detection reports `Other` (`NOASSERTION`); the default branch has the same layout.

So whether the MIT grant reaches `tests/` is not stated (recorded on #374).

## Decision

1. **Nothing from QB64-PE's tests is committed.** No `.bas`, no `.output`, no output derived from them. The repository holds only the scripts, the pin (`qb64pe-tests.ref`) and the ratchet's test names (`conformance/qb64pe-tests-passing.txt`). Everything else is fetched or made on each machine, under `build/` (ignored).
2. **Fetched pinned, checked, read-only.** `scripts/fetch-qb64pe-tests.sh` fetches the pinned commit (depth 1) into `build/qb64pe-tests/src` as a sparse checkout of `tests/compile_tests/` and `source/` (the `qb64pe/` category includes `../../../source/...`). Like `scripts/fetch-sss.sh` it retries HTTP 403, 429 and 5xx, network errors and timeouts after 10, 30 and 60 s and takes an optional token. It checks HEAD against the commit and a SHA-256 over the `sha256sum` listing of every file of both directories against `qb64pe-tests.ref`. The scripts never write into the checkout, and both runners fail if `git status` shows a change there after a run.
3. **Expected output comes from qb64pe here, never from the `.output` files.** `scripts/qb64pe-tests-oracle.sh` (in the dev container: qb64pe 4.5.0, `xvfb-run`) compiles each test as `compile_tests.sh` does (`-f:OptimizeCppProgram=true -f:StripDebugSymbols=false -q -m -x`, from the category directory, or from the checkout root for a `.compile-from-base` test) and runs it as that script does on Linux. It writes `build/qb64pe-tests/expected/`: `index.tsv` (each test's oracle status), `out/` (what each program printed) and `key.txt`. The `.output` files are only compared with that output, and the count that differ is reported for information (0 of 208).
   - Every compile runs under `scripts/with-qb64pe-lock.sh`. With `-j N`, each of N workers compiles on a copy of the install of its own (`build/qb64pe-tests/oracle-work/qb64pe-K`), so N compiles run at once, each under the lock of its own install, and the shared install is never written to. Workers take the next unclaimed test, so long runs do not pile up on one worker.
   - `tests/` is linked into each install copy, as in a QB64-PE checkout: `include_paths/include_fixed_compile_location`, `include_multiple` and `embed/test` name paths relative to qb64pe's own directory.
   - The programs run with a null ALSA device as the default (`HOME` with an `.asoundrc`). Without one, the container and CI runners have no sound card, and ALSA's errors went into the output of 8 audio tests.
4. **The qbooster side is the same launch.** `scripts/qb64pe-tests.sh` translates each test from the same directory, compiles it with `cc` and runs it with the same arguments, environment and launch directory, without `xvfb-run` (the headless backend). The output must be byte-identical and the exit status 0. Each test's launch directory is a tree of symlinks (`qt_launch_tree` in `scripts/qb64pe-tests-lib.sh`, shared by both sides), so files a program writes stay out of the checkout.
5. **Classified, not faked.** Results are pass, diff, run-fail, cc-fail, transpile-fail (with the first diagnostic), oracle-fail (qb64pe gave nothing to compare with here) or excluded. A test is excluded, and run on neither side, only for a reason recorded in `QT_EXCLUDED`:
   - `http/read_example`: needs the network (reads https://www.example.com); neither CI's container nor the dev container has it.
   - `audio_sound_test/sound_test`: the qb64pe build gave no stable result in the dev container. In three runs it passed once, ran past 120 s once, and once aborted with `malloc(): unsorted double linked list corrupted`.
   Tests that need a display run under Xvfb for qb64pe and on the headless backend for qbooster, as the conformance window cases do (ADR-1041).
6. **Ratchet.** `conformance/qb64pe-tests-passing.txt` lists the tests that must pass, by `CATEGORY/NAME`. As with `conformance/sss-passing.txt` (ADR-0003), the run fails only when a listed test does not pass. Passing tests that are not listed are reported so they can be added, and names are only ever added.
7. **CI: expected output cached, keyed by its inputs.** `scripts/qb64pe-tests-oracle.sh --key` prints the pinned commit and SHA-256, the qb64pe version line and the SHA-256 of the oracle script and of `scripts/qb64pe-tests-lib.sh`. The `qb64pe-tests` job in `ci.yml` restores `build/qb64pe-tests/expected` from the Actions cache under a hash of that key. On a hit it only builds and runs with qbooster, N at a time. On a miss, `make qb64pe-test` runs the oracle first (`-j $(nproc)`), and the job saves the result under that key. `scripts/qb64pe-tests.sh` refuses an expected directory whose `key.txt` does not match the current inputs, so a stale cache is never used. The job gates ("All checks pass").

## Consequences

- At the first measurement, 33 of the 210 tests pass. All of them are in the ratchet.
- Each failure group maps to an M6 issue:

| Group | Tests | Issue |
|---|---|---|
| REDIM, ERASE, `_MEM` of arrays in TYPEs; `LEN(a())` | 48 | #385 (new) |
| Type-first lists: `DIM AS LONG a, b`, `AS type a(), b` in TYPE, REDIM with a scalar | 16 | #386 (new) |
| Window, desktop and clipboard functions (`_TITLE`, `_SCREENHIDE`, `_SCREENEXISTS`, `_DESKTOPWIDTH`, `_SCREENIMAGE`, `_SCREENX`, `_ICON`, `_CLIPBOARD$`, ...) | 17 | #337 (ADR-1343) |
| `_BIT`, `DEFLNG`, `_DEFINE`, `OPTION _EXPLICITARRAY`, `REDIM _RETAIN` | 12 | #324 |
| DECLARE LIBRARY, DYNAMIC and STATIC LIBRARY | 10 | excluded, ADR-1317 |
| `$ASSERTS`, `$COLOR`, `$DEBUG`, `$INCLUDEONCE` | 9 | #326 |
| PAINT with a tile, VIEW, WINDOW | 8 | #334 |
| `_STRCMP`, `_ADLER32`, `_DEFLATE$`, `_BIN$`, `_TOSTR$` | 6 | #329 |
| `ROOT`, `><`, F-exponent literals, VAL with a type, PRINT without separators | 6 | #388 (new) |
| `_ANDALSO`, `_ORELSE`, `_IIF` | 5 | #325 |
| TIMER statements, `ON ERROR GOTO _NEWHANDLER` | 5 | #333 |
| `_SNDOPEN`, `_MIDISOUNDBANK` | 4 | #340 |
| Predefined `$IF` names (`_CONSOLE_`, `_EXPLICIT_`, ...), `AND` in `$IF` | 4 | #387 (new) |
| `_LOADIMAGE` of formats other than PNG | 3 | #389 (new) |
| `_OPENHOST`, `_OPENCLIENT` | 3 | #342 |
| `SHARED x AS type` in a SUB | 3 | #369 |
| Paths relative to qb64pe's install directory (`'$include:'tests/compile_tests/...'`, `$EMBED:'tests/...'`) | 3 | by design, ADR-0015 |
| `_LOGERROR`, `_LOG_TRACE` | 2 | #327 |
| `_HSB32`, `COLOR` with a destination | 2 | #335 |
| `LEN` of a TYPE variable is 0 (a wrong result) | 1 | #390 (new) |
| `_UPRINTSTRING` | 1 | #336 |
| `_MOUSEHIDE` | 1 | #338 |
| `PLAY` | 1 | #339 |
| `_E` | 1 | #330 |
| `_CAST` | 1 | #331 |
| `_OFFSET` function | 1 | #341 |
| `_SIZE_OF_LONG` | 1 | #332 |
| `NAME ... AS` | 1 | #328 |

  A test is counted under its first failure; fixing it may reveal another.
- The three tests whose paths are relative to qb64pe's install directory cannot pass by design: qbooster has no install directory (ADR-0015). They are not excluded, because the qb64pe side runs them.
- A move of the pin, a new qb64pe in the image, or an edit to the oracle script or `qb64pe-tests-lib.sh` changes the key, and the next CI run regenerates the expected output (the cold time below). An edit to `scripts/qb64pe-tests.sh` alone does not.
- The fetch is about 60 MB of git objects and 300 MB checked out, on every run, because nothing of it may be cached in the repository and the decision is to fetch each run.
- Times on CI's `ubuntu-24.04` runner. Cold (a cache miss: the oracle, then qbooster): the `make qb64pe-test` step 5m33s, the job 6m13s (PR #394, first run). The job runs beside the others, and the wasm jobs that set CI's wall clock take about 14 minutes, so even a cold run does not lengthen it. The cache is therefore filled by `ci.yml` itself on a miss, not by a separate `oracle.yml` job. Warm (a cache hit): the step 12 s, the job 1m03s (PR #394, second run; the save step skipped). The fetch takes about 6 s of either.

## Evidence

- `gh api repos/QB64-Phoenix-Edition/QB64pe/commits/v4.5.0` gives c8c207fd4553d3bb262eb5f4fcd6327fdaeafd6b. `COPYING.txt`, `licenses/README.md` and `licenses/license_qb64.txt` were read at that commit. `gh api repos/QB64-Phoenix-Edition/QB64pe/license` gives `Other` / `NOASSERTION`.
- `scripts/fetch-qb64pe-tests.sh --sum` gives the same SHA-256 on two independent checkouts of the commit.
- `scripts/dev.sh scripts/qb64pe-tests-oracle.sh -j 8`: "208 of 210 ran to exit 0 under qb64pe; 0 of those differ from the repository's .output". Without the null ALSA device, 8 audio tests differed by ALSA's `cannot find card '0'` lines.
- `scripts/dev.sh make qb64pe-test JOBS=8`: pass 33, diff 4, run-fail 5, cc-fail 0, transpile-fail 166, oracle-fail 0, excluded 2 (the failure groups above come from its "failures by reason" list).
- Local times on the 8-thread development host, `scripts/dev.sh make qb64pe-test JOBS=8`: cold (oracle with 8 compiles at once, then qbooster) 403 s; warm 15 s. The oracle alone was 5m27s to 10m42s in earlier runs, depending on how the real-time audio tests and the network test's 120 s limit fell among the workers. Workers now take the next unclaimed test, and the network test is excluded.
