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
