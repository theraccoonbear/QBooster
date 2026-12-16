# ADR-0003: SSS tests are gated by a ratchet list against a pinned SSS commit

- **Status:** Accepted
- **Date:** 2026-12-15
- **Related:** issue #1, #131, #155, #166, ADR-0001

## Context

Milestone M2 is the SSS console unit tests passing. Most of them cannot pass yet, so a CI job that requires all of them would be red until the milestone is complete, and a job that ignores them would not protect progress. SSS changes independently of this repository, so an unpinned checkout would make results drift.

## Decision

- `sss.ref` holds the SSS commit used; `scripts/fetch-sss.sh` clones exactly that commit into `build/sss`.
- `conformance/sss-passing.txt` lists the tests that must pass. `scripts/sss-tests.sh` exits non-zero only when a listed test does not pass, and reports passing tests that are not yet listed.
- Entries are only added; moving `sss.ref` is a separate, deliberate change.
- Tests run N at a time (`-j N`, `QBOOSTER_JOBS`, default the number of CPUs; CI passes `$(nproc)`). The results table, the summary and the exit status do not depend on N. Each test has its own directory under `build/sss-tests/run/NAME`: `root/` (symlinks to the SSS root's entries, the launch directory, so files tests create at `_STARTDIR$` stay out of the SSS tree and out of each other's way) and `bin/` (the executable). The C compile is about 80 % of the time and every test is one self-contained translation unit, so there are no objects to share between tests.
- The run limit is the program's CPU time, user plus system (`QBOOSTER_RUN_TIMEOUT`, 20 s; #166), measured with bash's `times` and enforced with a soft `ulimit -t` one second above it. A test the default does not fit has a limit of its own in `conformance/sss-cpu-limits.txt`, set from measurements of the qbooster and qb64pe builds (ADR-1210). A wall-clock limit counted the time a busy host or CI runner made the program wait, so music_test and audio_rate_test failed under load without any regression. A wall-clock cap (`QBOOSTER_RUN_WALL_CAP`, 120 s) remains only as a guard against a program that hangs. A listed test over either fails the ratchet.
- CPU time still grows under load, though far less than wall-clock time: on the 8-thread development host at load average 16, music_test took 26.5 s of CPU against 15.1 s on a quiet host (hyperthread sharing and clock scaling). A test over a limit while others are running is therefore still run again by itself after the rest, and that run decides.
- `results.tsv` records each test's CPU and wall-clock run time, and a passing test over half the CPU limit is reported as slow, so a slowdown is visible before it turns into a failure (#131). `scripts/sss-tests-test.sh` (in `make test`) checks the limits and the ratchet report against a stand-in SSS checkout.

## Consequences

CI gates on SSS from the first commit and tightens as features land. Bumping `sss.ref` can add or remove tests and is reviewed as such.

## Evidence

`scripts/sss-tests.sh` output and `build/sss-tests/results.tsv`.

## Addendum: how CI gets SSS (#314)

Every CI job fetched SSS anonymously, about eleven fetches per `ci.yml` run with no retry, and one refused request failed a job: main run 49872052962, job `sss-http`, `The requested URL returned error: 403` while the other jobs of the run fetched the same commit.

- Every job that needs SSS uses the composite action `.github/actions/sss` instead of calling `scripts/fetch-sss.sh` itself. It restores `build/sss` from `actions/cache` under a key made from `sss.ref`; a pinned commit's content never changes, so a hit is exact. `scripts/fetch-sss.sh` then runs natively on the runner and checks that `HEAD` is the pinned commit, fetching only on a miss; after a miss the checkout is saved at once, before any test touches it.
- On a miss the fetch sends the job's `GITHUB_TOKEN` (`SSS_TOKEN`), as an `http.extraheader` for github.com set through `GIT_CONFIG_*` variables, never in a URL or on a command line. A fetch that fails with HTTP 403, 429 or 5xx, a network error or a timeout is retried after 10, 30 and 60 s.
- Without `SSS_TOKEN`, as on a developer's machine, `scripts/fetch-sss.sh` fetches anonymously, with the same retries.
