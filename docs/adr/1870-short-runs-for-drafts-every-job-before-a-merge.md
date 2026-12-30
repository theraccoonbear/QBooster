# ADR-1870: A draft pull request gets a short run; every merge still needs a run with every job

- **Status:** Accepted
- **Date:** 2026-12-29
- **Related:** #870 (this decision), #868; ADR-1802 (reuse on `main`, and what a complete run is), ADR-1307 (the jobs), ADR-1355 (the parts of `wasm`)

## Context

Most pull requests land in a train. Each had a full `ci` run of its own, and then the train had one with the same tests. The first of the two decides nothing about the merge.

## Decision

1. **The signal is the draft state: a draft gets a short run, and marking it ready for review starts every job on the same head without a push.** A pull request that goes with a train stays a draft. A train, or a pull request that merges alone, is opened ready or marked so; `merge-pr.sh` refuses drafts anyway.
2. **The short set** is the Linux build with `make test`, SSS's tests, the oracle's programs, QB64-PE's tests, one part of `wasm` (the cases with JSPI), and the jobs that the changed paths call for. `oracle` and `sanitize` are triggered as before.
3. **One table, `scripts/ci-short.tsv`, says which paths call for which jobs;** `scripts/ci-short.sh` reads it. A job that is not in the table runs. A changed path that is in no area runs every job, and so does every doubt. A job brings the jobs that it needs.
4. **A short run is never a pass for a merge.** Its gate is called "Short run passes". The ruleset, `merge-pr.sh` and `ci-reuse.sh` ask for "All checks pass", and `merge-pr.sh` refuses skipped and missing jobs besides (ADR-1802, addendum for #868).
5. **A train is not tested in full on the machine that makes it.** It needs `make`, the light checks and the tests aimed at its conflicts; CI runs the rest on the same head. Authors keep `make test` before the first push of a change.
6. **A red train:** the member is looked for by its changed paths first, then by splitting the train.

7. **The newest `ci` run of a head decides.** The checks of a short run stay on the head when the pull request is marked ready, with the names of jobs that the full run never uses, and a short run that is cancelled leaves a failed gate. `merge-pr.sh` leaves out the checks of older `ci` runs of the same head, by the run they belong to. That holds for an older red run with every job too, as for a job that is started again (ADR-1802, decision 6). Checks of other workflows always count.

What a merge needs does not change: every job green on the exact head, up to date with `main`.

## Times

Worked out from the job times of the runs 52541180109, 52570412293 and 52588570614, and measured on 2026-12-30 from creation to end:

| Run | Job minutes, worked out | Longest path, worked out, without the wait for runners | Measured |
|---|---|---|---|
| Draft: compiler, core runtime, cases, docs | 27 | 13 min (`wasm`, one part) | |
| Draft: window and SDL2 | 68 | 13 min | |
| Draft: page | 104 | 22 min (`web-ide`, then `site`) | 22.7 min, 117 job minutes (52732696272, 25 jobs) |
| Every job | 442 | 24 to 29 min from creation to end with free runners, 36 to 40 when runs overlap | a train: 29.1 min, 476 job minutes (52727339765); a single pull request: 32.3 min, 461 job minutes (52736440815) |

The last one was marked ready while its short run was going. Of its 32.3 minutes 5.2 were a wait for the cancelled run, in which a step with `always()` ran on (#886). Now only the gate has `always()`: a run starts when the one that it cancels has ended.

## Consequences

- A fault that shows only on Windows, macOS or a console, in a change outside their paths, is found in the train and not before. An author who expects one marks the pull request ready for the full run, and can make it a draft again.
- That holds for `ci.yml` too, which a draft runs with the short set: the script tests in `build-test` check its structure, but a mistake in a job that is left out shows only in the train. An author who changes such a job marks the pull request ready. A change of the `Makefile`, of an action or of any path that the table does not know runs every job.
- A push to a pull request that is ready runs every job again. A pull request opened as a draft and marked ready later has two runs, so a train is opened ready.
- The WebAssembly branches of `headless-input-test.sh`, `headless-output-test.sh`, `midnight-test.sh` and `pad-test.sh` run only in complete runs, since a short run has only the part `cases` of `wasm`.
- Running a short run again gives a short run: GitHub keeps the state that the run began with.

## Alternatives

- **A label.** Every other label would start a run too, and that run would cancel the one in progress.
- **The branch name `train/`.** It does not cover a pull request that merges alone, and cannot start a run without a push.
