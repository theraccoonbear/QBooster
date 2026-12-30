# qbooster: development practices

Read [CONTEXT.md](CONTEXT.md) first in any session that touches code: it is the map and the vocabulary. ADRs live in [docs/adr/](docs/adr/); read the ones that touch the area being changed, and say so when a change contradicts one. An ADR for an issue is numbered 1000 + the issue number; run `scripts/adr-index.sh` after adding one.

## Change control (read before any push)

**Merging is pre-authorised.** Merging a pull request into `main` needs no per-merge go-ahead when all of these hold:

- every CI job is green, the portability jobs included, and no job is `continue-on-error`;
- the branch is up to date with `main`, and the checks are those of its exact head.

Merges go only through `scripts/merge-pr.sh`, invoked exactly as `/var/home/don/code/qbooster/scripts/merge-pr.sh N` (no env prefix or wrapper, so the project allow rule matches; merge commit; never admin, auto, squash or rebase). This is the project pre-authorisation that the global Change control section permits. Beyond green CI, a PR merges only when it is (1) done: everything its issue asks, nothing stubbed or silently deferred; (2) good: correct on a review of its own diff; (3) covered: each behaviour, form and error path it adds has a case that would fail without it. PRs merge in trains by default: a member stays a draft, runs the short set (ADR-1870) and is reviewed; the members are merged into one train branch, whose PR is opened ready for review so that it runs every job, and landed as one PR through `scripts/merge-pr.sh`. A train merges only with every job of its own run green; a short run is never a pass for a merge. When a train is red, the member is looked for by its changed paths first, then by splitting the train. A PR merges alone only when its body says `Fixes main red run`, when it is a flake fix that unblocks other PRs, or when the coordinator says so. An auto-mode denial of merge-pr.sh is reported verbatim as a block, never turned into an approval request.

After each merge, check `main`'s CI run for the merge commit. It leaves out the tests that the same files have passed on the pull request; when `main` has changed, the daily run repeats every job, and a failure there is a red `main` too (ADR-1802). A red run is classified from its log before anything is done, citing the failing step:

- **Code-red:** a step that builds or tests the project's code failed. All merging stops until `main` is green again. The failure is fixed at its root and never re-run to get green; a flaky test is a defect.
- **Infra-red:** the run failed before the project's code ran (network fetch, image build, runner or GitHub-side refusal). The failed job is re-run at once to restore green and confirm the code; the root cause is filed as an issue and fixed at normal priority. If the re-run fails again, the failure is treated as not transient and investigated. Merging continues for PRs whose own runs, which include current `main`, are fully green. (A one-off 403 on a fetch once froze merging for over an hour when "never re-run" was applied literally.)
- When the classification is unclear, it is code-red.
- `scripts/merge-pr.sh` enforces the stop: it refuses to merge, before waiting and again just before the merge call, while a job of `main`'s latest completed or in-progress `ci` run (a push, a manual run or a daily run with every job) concluded failure, timed_out or startup_failure (cancelled and skipped jobs do not count). The one exception is the PR that fixes the red: its body contains `Fixes main red run RUN_ID` and it merges with `scripts/merge-pr.sh --fixes-red RUN_ID N`, accepted only when RUN_ID is main's current red run.

A known or pre-existing code failure is fixed first, or, when it comes from the host (ADR-1036), the affected lines move into a case marked `' requires:`; it is never waved through. No job may be `continue-on-error`, and a PR merges only with every job of its own run green.

**Everything else stays gated.** Never do any of these without showing the exact change first and getting an explicit go-ahead in the same conversation turn, with no exceptions:

- pushing to `main` or any protected/default branch, even a one-line fix;
- tags, releases and any other publishing;
- repository settings other than Pages (branch protection, rulesets, secrets, webhooks);
- force-pushing, renaming branches, deleting any branch not covered below, rewriting or reverting history.

**Also pre-authorised, with no per-action go-ahead:**

- Cleanup: deleting branches, local and remote, whose PRs are merged or closed, and stale never-merged scratch, diagnostic and train branches; removing finished worktrees. Nothing open may depend on them (no open PR, no worktree with unpushed commits), and each removal is reported.
- GitHub Pages for this repository: enabling Pages and adding the workflow that deploys `main` and per-PR previews of the browser build.

"Show" means the target and the actual diff or command, then waiting. A broad instruction ("go", "ship it", "close this out") is a request to work out what is needed and report back, never by itself authorisation for an irreversible or outward-facing step. Approval covers the single action it was given for. Green CI is not evidence that a person has tried a change; a change that needs a person's hand check says so on its issue.

## Branches, issues, PRs

- Start new work from `main`, never from a feature branch. Branch name: `type/short-description-ISSUENUMBER` (e.g. `feat/arrays-12`), issue number last. Before writing a plan or code, check that the current branch has one; if not, stop and raise it. Work in a worktree: `git -C /var/home/don/code/qbooster worktree add /var/home/don/code/qbooster/.claude/worktrees/<name> -b <branch> origin/main`. Bring main forward by merging, never rebasing.
- Before opening a PR: `git log --oneline origin/main..HEAD` shows only this branch's commits.
- Stay on task. A bug or idea found along the way becomes an issue, not a change on the current branch, unless the current branch introduced it.
- PR body: `Closes #N` for every issue it resolves. Push after every commit on a PR branch. Open the PR as a draft once `make test` passes: a draft gets the short run. Mark it ready for review only when it is to merge alone, or when the full run is wanted early (sound, Mac, Windows): that starts every job on the same head. Open a train ready, not as a draft.
- Push once `make` and `make test` pass, plus the test that targets the change; CI runs the rest of the matrix in parallel. A train needs `make`, the light checks and the tests aimed at its conflicts on this machine, not `make test`: CI runs the same tests on the same head. Do not run long serial local suites that CI already runs before pushing, and do not leave a branch that others depend on unpushed while waiting on background runs.
- No AI attribution trailers in commits or PR bodies (`Co-Authored-By: ...` and similar).
- Write commits, issues, PRs and docs in neutral, impersonal terms: state decisions and requirements, never who said what.

## Planning

For any discrete task: a plan first, with relative effort (story points) and any concerns about the approach, agreed before code is written. When a coordinator's brief already fixes the approach, the brief is the agreed plan; a worker that finds the brief's approach wrong stops and reports instead of improvising.

## Scope

- Fix only what was asked. No drive-by refactors or clean-ups.
- No comments unless the reason is not obvious from the code. Comments that cite qb64pe behaviour name the conformance case or the libqb/qb64pe.bas function they come from.
- No new files unless the task needs them. No new dependencies: the toolchain needs only a C compiler. A backend may depend on its platform library (SDL2 for the sdl2 backend), behind `runtime/platform.h`.

## The oracle (project-specific)

- **Expected QB semantics come from qb64pe output, not recollection.** Before implementing or changing any behaviour, write a conformance case and bless it. Reading QB64-PE sources (`internal/c/libqb*`, `source/qb64pe.bas`) and the C++ qb64pe generates (`internal/temp/` in its install after `qb64pe -z` or `-x`) is the way to find what to test, never a replacement for running it.
- **`conformance/expected/` is only ever written by `scripts/bless.sh`** from qb64pe. Never hand-edit an expected file, and never re-bless to make a failing case pass: a failing case means qbooster or the runtime is wrong. A re-bless is legitimate only when the case itself changed or the qb64pe version changed, and the PR says which.
- **Super-Spaceguy-Shooter (SSS) is a read-only oracle from this repository.** Never edit its sources, tests or golden images, and never re-bless SSS goldens, from this repository or its worktrees. When changing SSS is the cheaper fix (both repositories have the same owner), the change is made only in SSS's own repository, as an issue or PR there; it lands under SSS's rules, and the SSS pin moves with `scripts/sss-pin.sh`.
- **Verify with the project's own stack.** QB semantics are checked by compiling a `.bas` with qb64pe; C is checked by compiling and running C. Do not re-derive QB or libqb arithmetic in another language (Python, JS) to "check" a result: a second transcription drifts. If a question genuinely cannot be answered this way, stop and explain why before doing anything else.

## C and floating point (project-specific)

- C99, compiled with `-Wall -Wextra`; fix every warning, in qbooster, the runtime and generated code (the conformance runner fails a case whose C compile prints anything).
- `-ffp-contract=off` always; never `-ffast-math` or any flag that relaxes IEEE semantics. `-fwrapv` (see ADR-0002). On 32-bit x86, `-msse2 -mfpmath=sse`, not x87.
- Runtime code reaches the host only through `runtime/platform.h`. No OS or library headers for I/O, windowing, audio or time in `runtime/core`, `gfx`, `snd` or `math`.
- Names: the tool is `qbooster` and runtime symbols start with `qbrt_`; qbooster writes them only via `compiler/src/names.h`. Do not spell the name anywhere else in code.

## Build and test

```sh
make                     # build/qbooster, build/libqbrt.a
make test                # script tests, then scripts/conformance.sh: every case of every kind, N at a time
make test JOBS=N                 # same with N cases at once (default: the number of CPUs; or QBOOSTER_JOBS)
scripts/conformance.sh [-j N] NAME...   # selected cases; output and exit status are the same for any N
# make test, rt-test, oracle-test and sss-test print their elapsed time last ("make test: N s (...), load L, swap M MB"); reports quote it
scripts/bless.sh NAME...         # (re)bless selected cases from qb64pe
scripts/bless.sh --pending NAME... # same for conformance/pending/
make rt-test                     # runtime C drivers vs blessed output
scripts/bless.sh --check         # diff qb64pe output against expected/, changing nothing: only cases whose
                                 # inputs changed since the merge base with origin/main (ADR-1113)
scripts/bless.sh --check --all   # the same for every case (the weekly oracle run)
scripts/merge-pr.sh [--local] N # merge PR N after every check of its exact, up-to-date head (--local: also make/test/rt-test here); never admin/auto/squash/rebase
make sss-test                    # SSS console tests against the ratchet (conformance/sss-passing.txt), N at a time
make sss-test JOBS=N             # same with N tests at once (default: the number of CPUs; or QBOOSTER_JOBS)
scripts/sss-tests.sh [-j N] [NAME...] # results and exit status are the same for any N
scripts/sss-pin.sh SHA           # bump the SSS pin: fetch, re-bless pin-tied files from qb64pe, update citations, run checks
```

The same commands run unchanged in the reproducible container (ADR-1083), which is what CI's Linux jobs use and holds qb64pe, Xvfb, SDL2 and libcurl headers:

```sh
scripts/dev.sh make test                  # any command: builds the image if its inputs changed, then runs it
scripts/dev.sh scripts/bless.sh --check   # qb64pe from the image (/opt/qb64pe), its own copy per container
QBOOSTER_DEV_NET=1 scripts/dev.sh scripts/fetch-sss.sh   # the container has no network unless asked
```

If native and container results differ, report the difference. The container's qb64pe is the oracle (ADR-1331): such a case is blessed with `scripts/dev.sh scripts/bless.sh`, and the difference is recorded in the PR.

**Testing discipline.** A feature with several operators, keywords or forms needs a qb64pe-blessed case for every one of them, not one representative: a formatter branch, an operator or a statement form that no case exercises is untested. A new diagnostic gets a `conformance/errors/` case whose first line is `' expect: <exact message>`.

**Pending cases and runtime drivers** (ADR-0004). When qbooster cannot compile a case yet, put it in `conformance/pending/NAME.bas`, bless it with `scripts/bless.sh --pending NAME`, and test the runtime against it with a C driver `runtime/tests/NAME.c` (defines `qbrt_program()`, calls the `qbrt_*` API) via `make rt-test`. `make test` skips pending cases. Graduation: once qbooster compiles the case, `git mv conformance/pending/NAME.bas conformance/`, `git mv conformance/pending/expected/NAME.txt conformance/expected/`, delete the driver. The driver is temporary; the `.bas` through qbooster is the real test.

**Adding a conformance case:** write `conformance/NAME.bas` (`$CONSOLE:ONLY`, a first-line comment saying what it probes, ending with `SYSTEM` unless it tests END), run `scripts/bless.sh NAME`, read the blessed output, then make `scripts/conformance.sh NAME` pass. Lines whose result comes from the host (x87 `long double`, the CPU's NaN sign, libm's last bit) go in a separate case with `' requires: NAME` on its second line (ADR-1036).

## Running programs safely

A qb64pe-compiled console program that hits an unhandled runtime error prints `Continue? y/n` and re-reads stdin; at end of input that loops forever.

- Every program, test and compile runs with a wall-clock limit (`timeout`), bounded output (`| head`, `| tail`, or a file), and stdin from `/dev/null`. The scripts already do this; scratch runs must too.
- Treat `Continue?`, `y/n`, `Runtime error` or the same line repeating as a failure: stop the process at once, then fix the cause.
- Never start a program without a limit, and never detach one from the harness (`&`, `nohup`, `setsid`, `disown`). The harness's run-in-background option with a `timeout` is fine.
- Never run two qb64pe compiles at once on one install: it compiles inside its shared install directory without a lock, so concurrent builds can produce each other's binaries. `scripts/bless.sh` runs each compile under `scripts/with-qb64pe-lock.sh`, whose lock file is keyed on the resolved qb64pe install (`${XDG_RUNTIME_DIR:-/tmp}/qbooster-qb64pe-<uid>-<hash>.lock`), so it holds across worktrees and checkouts. Any other tool that drives the install runs its compile through that helper too. `QBOOSTER_QB64PE_LOCK=<path>` picks another lock file, `QBOOSTER_QB64PE_LOCK=none` skips locking (use it inside an outer `flock` on the same file, which the helper cannot see). Nested helper calls do not deadlock.
- Write each command so it raises no permission prompt: one command per call, absolute paths, `git -C <dir>`, `make -C <dir>`, `gh -R theraccoonbear/QBooster`; no `cd`, no `&&`/`;`/`||` chains, no `bash -c`/`sh -c` wrappers, no writes outside the repository or the job tmp directory, scratch in the worktree's `build/` (gitignored), never `/tmp`. Pipes into standard text tools are fine. A command likely to prompt anyway goes to the coordinator as an exact request, and other work continues. Report a raised prompt; a chained command that raised none is not a slip, but write the next one plainly.

## Definition of done

1. `make` builds without warnings and `make test` passes.
2. Behaviour changes have qb64pe-blessed conformance cases.
3. Docs that state the changed behaviour (README, CONTEXT.md, ADRs, script headers) are updated in the same change; `scripts/coverage.sh` rows are updated when it can run (it needs qb64pe's source/, in the container at /opt/qb64pe).
4. Committed and pushed to the PR branch; PR open with `Closes #N`: a draft when it goes with a train, ready for review when it merges alone.
5. Every job of its CI run green; before a merge, every job of a complete run, the portability jobs included (see Change control).

Do not report a task as done before all of these hold.

## Worktrees

Agents reuse or remove the worktrees they create; do not leave finished ones behind.

The main session owns leftovers: when `~/.claude/bin/agent-cleanup` lists a stale wait-loop process owned by one of this user's Claude sessions, or a finished worktree older than its threshold, the main session runs `agent-cleanup --apply` and reports what was removed. Workers only report what agent-cleanup lists; they do not stop processes they did not start.

## Milestones

- **M1** diff harness against qb64pe; the PRINT path (done: see conformance/).
- **M2** SSS's console unit tests pass (the entries of `tests/list.txt` in SSS: 68 at the time of writing).
- **M3** headless graphics; SSS render scenes match SSS goldens.
- **M4** SDL2 backend; SSS playable; playthrough milestones match.
- **M5** the program yields at `_DISPLAY`; then Emscripten, libretro, mobile.
- **M6** QB64-PE support beyond SSS, demand-driven.
- **M7** consoles through homebrew toolchains (tracker #379).
