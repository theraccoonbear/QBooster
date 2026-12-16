# ADR-0003: SSS tests are gated by a ratchet list against a pinned SSS commit

- **Status:** Accepted
- **Date:** 2026-12-15
- **Related:** issue #1, ADR-0001

## Context

Milestone M2 is the SSS console unit tests passing. Most of them cannot pass yet, so a CI job that requires all of them would be red until the milestone is complete, and a job that ignores them would not protect progress. SSS changes independently of this repository, so an unpinned checkout would make results drift.

## Decision

- `sss.ref` holds the SSS commit used; `scripts/fetch-sss.sh` clones exactly that commit into `build/sss`.
- `conformance/sss-passing.txt` lists the tests that must pass. `scripts/sss-tests.sh` exits non-zero only when a listed test does not pass, and reports passing tests that are not yet listed.
- Entries are only added; moving `sss.ref` is a separate, deliberate change.
- Tests run N at a time (`-j N`, `QBOOSTER_JOBS`, default the number of CPUs; CI passes `$(nproc)`). The results table, the summary and the exit status do not depend on N. Each test has its own directory under `build/sss-tests/run/NAME`: `root/` (symlinks to the SSS root's entries, the launch directory, so files tests create at `_STARTDIR$` stay out of the SSS tree and out of each other's way) and `bin/` (the executable). The C compile is about 80 % of the time and every test is one self-contained translation unit, so there are no objects to share between tests.
- The run limit applies to the program alone, not to queueing: a test that exceeds it while others are running is run again by itself after the rest, and that run decides.
- Each test runs under a wall-clock limit (`QBOOSTER_RUN_TIMEOUT`, 20 s); a listed test that runs past it fails the ratchet. `results.tsv` records each test's run time, and a passing test over half the limit is reported as slow, so a slowdown is visible before it turns into a timeout (#131).

## Consequences

CI gates on SSS from the first commit and tightens as features land. Bumping `sss.ref` can add or remove tests and is reviewed as such.

## Evidence

`scripts/sss-tests.sh` output and `build/sss-tests/results.tsv`.
