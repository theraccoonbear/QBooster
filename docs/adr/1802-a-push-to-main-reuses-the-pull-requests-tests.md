# ADR-1802: A push to `main` does not repeat the tests that its files have passed; every job runs each night

- **Status:** Accepted
- **Date:** 2026-12-29
- **Related:** #802 (this decision), #788, #789, #663, #803; ADR-1307 (the jobs), ADR-1506 (the nightly downloads), ADR-1773 (the daily run)

## Context

A pull request merges only when it is up to date with `main` and every check of its head is green. The merge commit then has the files that were just tested, and the push run tested them once more. `scripts/merge-pr.sh` ran `make`, `make test` and `make rt-test` a third time, on the machine that merges.

Measured on 14 `ci` runs of 2026-12-28:

| | |
|---|---|
| Wall time of a run | median about 32 minutes, 26 to 48 |
| Job time of a run | 356 to 414 minutes |
| Jobs at once, seen at most | 40, of which 5 on macOS |
| The local step of `merge-pr.sh` | 221 to 368 s |

For each of the last six merge commits of `main`, the tree was the one that the pull request's last run had tested. In a push run (52396755288) the jobs that make the site took 23 of 389 job minutes.

## Decision

1. **A push to `main` leaves out each job that has passed with the same files.** `scripts/ci-reuse.sh` decides once per run, in the job `changes`. It looks up the last `ci` run of the merged pull request head and accepts it only if
   - the git tree of the commit that the run had checked out equals that of `main`. That commit is GitHub's merge of the pull request into `main`, not the pull request's head; the run names it in `referenced_workflows`;
   - the run is a pull request run of `ci.yml` in this repository, not a fork's, finished and successful;
   - the job "All checks pass" succeeded, every job is there, and none ended in another way than `success` or `skipped`.

   Commit messages and pull request numbers play no part. The workflow file is one of the files compared.
2. **A job that the pull request's run skipped runs on `main`**: `ios`, when its path filter left it out (ADR-1307, addendum), and with it `sss-http`, whose artifact it reads.
3. **The site is built, tested and published on every push**, the newest SSS included (ADR-1773). The pages of pull requests are built without the credentials, so theirs cannot be used. (The addendum for #829 leaves out the checks that need no repeat.)
4. **Every doubt gives a full run**, as before: a push that is no merge commit, no run, another tree, an answer that is missing or cannot be read after three attempts, a job that failed, was cancelled or is missing, and whatever decision 12 finds.
5. **A change to what the Actions caches are made from is also a full run** (the container's files, the `*.ref` pins, the SDL2 build scripts). A pull request can use only its own caches and those written on `main`; without a run on `main` every pull request would build the images again. The pins of Firefox and QEMU, which each run fetches anew, are left out by name (#924); a new pin counts until it is listed there too.
6. **The last attempt of each job counts.** A run that succeeded only after a job was started again is complete. The same rule holds for merging: a pull request with such a run can be merged. Run 52433324687 is an example: `ios` failed on a tree that had passed on the pull request, and passed in the second attempt (#642). Run 52438945567 passed in the second attempt after a runner had lost its connection (#809).
7. **The gate accepts a skipped job only if `ci-reuse.sh` has confirmed its success** (`scripts/ci-gate.sh --reused`), next to the filtered `ios` of a pull request. The run's summary names the run that is reused and the jobs that run again.
8. **The one daily run (09:23 UTC) runs every job when `main` has no complete green run of its commit.** A push run that left out tests is not complete. Otherwise only the site's jobs run, and #788 decides whether there is anything for them to do. The output `mode` of the job `changes` says which it is: `full`, `reuse` or `site`. A pull request and a manual run are always `full`.
9. **A red daily run with every job is a red `main`, and only a green run with every job ends it.** `merge-pr.sh` reads push, daily and manual runs. A red daily or manual run stays in force behind a green push that began before it ended. A push that began later can only be its fix, since nothing else is merged, and by decision 12 that push runs every job. So it also tests what a pull request's run cannot, such as a build with the telemetry credentials. A daily run for the site alone, whose job `changes` has left out `build-test`, says nothing about `main`, whatever its result. If `changes` itself failed, no test ran, and the run is red.
10. **`merge-pr.sh` no longer builds and tests on this machine by default.** The checks of the exact head, which is up to date with `main`, decide. `--local` does what was the default. Everything else it guarantees stays.
11. **The `nightly` downloads come from complete runs** (ADR-1506, amended). A run that left out tests has not built them. The release is replaced when the run's commit is later than the release's, also when `main` has moved on since.
12. **A push reuses nothing unless the last run on `main` with every job is green and at most two days old.** Push, daily and manual runs count; those that left out the tests do not. Without this, a fix of a red daily run could end it with a run that does not repeat what had failed. It also makes up for a daily run that does not come: GitHub delays and drops scheduled runs under load, disables the schedules of a public repository after 60 days without activity, and reports neither. The first push more than two days after the last complete run is then a complete run itself. While nothing is pushed, nothing is tested, and no change waits for it.

## Consequences

- **A push run takes 20 to 28 minutes and 28 to 31 job minutes** instead of 32 and 389, measured on the first two (52476836767, 52488216896); 17 job minutes more when `ios` runs.
- **Intermittent failures show less often on `main`.** Each tree was tested twice, and is now tested once until the night. A failure that comes up once in 30 runs is found later, and by the nightly run, which tests several merges together. This is the price of the decision. The nightly run is therefore not optional: a red one stops merging, and decision 12 replaces one that does not come.
- What only a run on `main` does is seen once a day: the builds with the telemetry credentials (ADR-1486) for the desktop, mobile and console downloads. The page has them on every push.
- Two more things are found by the daily run at the earliest. The job `web-run` tests the page with the project's own compiler only when the Actions cache or the published site has it (ADR-1728, ADR-1767); if it was missing in the pull request's run, that run passed with a warning, and the push does not repeat it. And a new version of GitHub's runner images can break a job while `main` does not change: then the daily run is for the site only, and the first complete run after that shows it.
- The downloads are up to a day behind `main`.
- The compile caches of the SSS jobs (ADR-1307) are written on `main` once a day. They are looked up by prefix, so an older one still serves most of the objects.
- Every job of a run waits for the job `changes`, some seconds of work and the wait for a runner. On a push it also asks for the jobs of each run since the last complete one, one call per run; with the last complete run as the newest, the whole script took 8 s.
- Everything rests on answers of GitHub's API: `referenced_workflows` is there because `ci.yml` calls `sss-web.yml`. If that call goes away, every push is a full run again; `scripts/ci-reuse-test.sh` does not see that, the summaries of the runs do.

## The other workflows

- `oracle`, `sanitize` and `sss-determinism` do not run on a push to `main`; there is nothing to leave out. Their schedules stay.
- `web-llvm` (#729) runs on a push to `main` that changes its files. It puts the compiler into `main`'s cache, which pull requests read, and builds only when it is not there. It must keep running; its checks do not take part in the decision.
- `nightly`: decision 11.

## Alternatives

- **An artifact or a commit status written by the pull request's run, naming its tree.** Another thing to write, to keep and to trust; GitHub's own record of the run has it.
- **The tree of the pull request's head.** Wrong when the branch was behind `main` as the run began: the run then tested other files.
- **A merge queue.** It tests the merge commit before the merge and makes the push run unnecessary, but it is a repository setting, and this repository's merges go through `merge-pr.sh` with its own checks.
- **A workflow of its own for the nightly run.** Its runs would have another number and name than those of `ci`, which `pages-order.sh`, `nightly.yml` and `merge-pr.sh` read, and the jobs would have to move to a reusable workflow.

## Evidence

- `scripts/ci-reuse-test.sh` (`make test`): the decision on GitHub's recorded answers for run 52409801794, whose `ios` was skipped, and one test for each doubt; the runs on `main` that decision 12 looks at; that every job of `ci.yml` has the condition or belongs to the site; that `changes` has no condition, that the daily schedule is there and that the gate gets the list; that the list of cache inputs is complete.
- `scripts/ci-gate-test.sh`, `scripts/merge-pr-test.sh`, `scripts/nightly-release-test.sh` (`make test`).
- The script on the real answers for the six merges before this change: five are reused, one of them with `ios` still to run; the sixth moved `sss.ref` and is a full run. So is the next one, 1dc415f6, which changed `.github/actions/`.

## Addendum: the site's checks are not repeated either (#829)

With the tests left out, nearly all of a push run was `web-ide` (9.0 and 10.8 minutes) and then `site` (10.3 and 9.9). About half of each was browser checks that the pull request's run had passed.

1. **In the mode `reuse`, `main` still builds everything it publishes, and repeats no check of files that are the same.** `web-ide` builds and packs the IDE without `web-ide-test`. `site` assembles the site and runs `web-site-test.sh --sss site` in place of every check.
2. **What only `main` can show stays:** SSS's page built with the credentials, the start of the assembled site (the gallery, an old link and SSS, in both builds), the published SSS (ADR-1773) and the deployment. The checks of the finished files (`apps-check.sh --site`, with `web-ide-check.sh`) stay too, since `web-site.sh` runs them.
3. **Every other mode has all checks**, the daily run for the site alone included when it builds one (ADR-1773). The condition is "unless the mode is `reuse`", so an empty or unknown answer gives them too, and every doubt in `ci-reuse.sh` is a full run.
4. **No rule is needed for a `web-ide` or `site` that did not pass on the pull request.** The gate checks both and accepts neither as skipped, and `ci-reuse.sh` asks for a gate that passed.

**Why this is enough:** the same files give the same page. The version that `web-ide-publish.sh` prints, a hash over all published files of the IDE, was the same in the pull request's run and the push run of all five merges so far: 52468244133 and 52476836767, 52478685399 and 52488216896, 52489911692 and 52494449172, 52501426427 and 52512221996, 52515406030 and 52524086790. (It is the same only for builds in the same directory, whose path is in one of the files; CI's always are.) For the first pair the artifacts of the other apps were compared too: 135 files with the IDE's, without a difference.

**Not taken: publishing the pull request's files.** It would save about two minutes more and 10 job minutes. But the IDE's artifact is kept for one day only, so `main` would have to be able to build it anyway, and a pull request's run can read caches that an earlier state of its branch has written.

**The price** is the one of the decision above: a browser check that fails only now and then shows on pull requests and in the daily run, no longer at a push. And if `main`'s build of the IDE ever differed from the tested one, a push would not notice, and the page would stay up until the next complete run; #836 proposes to compare the versions.

Expected, not measured yet: about 10 minutes from the merge to the green gate, and 18 to 20 job minutes.

## Addendum (#868): what a complete run is

`merge-pr.sh` accepted every skipped check and left it to the gate to refuse one, so a run that leaves out tests could have passed for a merge.

1. **A pull request merges only when the newest `ci` run of its exact head is complete:** finished and green, with every job of that head's `ci.yml`, each one successful.
2. **A skipped job counts only when the run explains it:** `ios`, whose path filter the gate has checked; `pages-comment`, which tests nothing; `first` and `second` of `web-llvm` when its `look` and `check` passed, since the compiler was then in the cache. Any other skipped, missing or unknown job refuses the merge and is named.
3. **The mark of a complete run is the job "All checks pass".** A run that leaves out tests on purpose must give its gate another name. `merge-pr.sh` then refuses it, and `ci-reuse.sh`, which asks for the same name, does not reuse it. ADR-1870 has such runs, for drafts; decision 8's "always `full`" holds for the others.
4. **The run must have tested the head against `main`** (#877). `ci.yml` does not run when a pull request gets another base, so a complete run can belong to the base before. The commit that the run tested, found as in decision 2, has the head as its second parent, and its first must be on `main`.
