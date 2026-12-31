# ADR-1773: The published SSS is the newest green commit of its master; the tests keep the pin

- **Status:** Accepted
- **Date:** 2026-12-28
- **Related:** #773 (this decision, with the measurements), #786 (the fallback is the commit published last), #787, #788 and #789 (its tests on pull requests, the daily refresh, a lasting fallback), #810 (a pin that is newer than the green commit); ADR-1802 (what a daily run does), ADR-0003 (the pin), ADR-1506 (the nightly downloads), ADR-1518 (the reusable workflow), ADR-1550 (the site)

## Context

`sss.ref` pins the SSS commit that the test oracle is recorded from (ratchets, WAV sums, milestones), and it also decided which SSS was published. A pin moves with a re-bless and a full check, so the published game lagged: 15 commits and four days behind SSS's `master` on 2026-12-28. The published game has to follow `master` closely, the tests have to stay reproducible, and a defect in SSS must not make this repository's `main` red.

## Decision

1. **The commit to publish is settled once per run**, by the job `sss-web-ref` (`scripts/sss-published.sh`): off pull requests the newest commit of `master` with a green `Build` run on its push, read through the public API with the run's own token. After it comes the fallback: the commit that the site has now (`built.commit` of `sss` in the `apps.json` of `gh-pages`), or that one first when the green commit is the older of the two. A pin that is newer takes the place of what is older: neither the commit that the site has nor the green commit is published when the pin is newer than it, so a pin that has moved on takes effect while `master` fails. The fallback is used only when it is 40 hex digits and on SSS's `master`, which the compare API tells; after a rewritten history it is not. Without either it is the commit of `sss.ref`, with a warning. On a pull request it is always that of `sss.ref`. The job's output is the list of commits to try; every later step uses it, and nothing chooses again.
2. **What gates does not change.** The reusable workflow, its check and the tests of the assembled site run on the commit of `sss.ref`, on pull requests and on `main`; so does every other job.
3. **The last step of the job `site`, off pull requests, puts in the commit to publish** (`scripts/sss-publish.sh`): it fetches that commit, checks its files, builds the page as `sss-web.yml` does, assembles a second site with it and runs `scripts/web-site-test.sh --sss` on that (the gallery, and with both builds the redirect of old links and SSS started from `apps/sss/`; with the JSPI build also the saves of earlier published versions, ADR-1067). Only if all of it passes does the second site take the place of the tested one. After a failure the next commit of the list goes through the same steps; when none is left, the site stays with the commit of `sss.ref`. The exit status is 0 in each case, with a warning on the run and a line in its summary that names what is published and, for every commit that failed, the step.
4. **The page names its commit.** `web-site.sh --commit NAME=SHA` writes it into the site's `apps.json` (`built`), from which the gallery's card shows it; `apps/sss/credits.html`, linked from the game's page, names it too, and the licence address in `apps/apps.json` holds `@COMMIT@` instead of a SHA. `apps-check.sh --site` fails when they differ.
5. **`ci` also runs once a day** (cron line 09:23 UTC), and the `pages` job publishes from every run on `main`, not from pushes alone. So a push to `master` appears with the next merge here, else with the next daily run; a manual run of `ci` on `main` publishes too, and one on another branch deploys nothing. Each of these runs builds and deploys the whole site; SSS is never deployed alone, since a deploy replaces what is under `apps/`.
   - **This is not a promise of a day.** GitHub documents that scheduled runs can be delayed at times of high load, that some queued jobs may then be dropped, and that in a public repository scheduled workflows are disabled when there was no repository activity for 60 days.
   - **It is a refresh when a complete run has tested this commit already** (ADR-1802): then it has the site's jobs only. Else it has every job, and publishes the site as a push does.
   - **A refresh does nothing when there is nothing to publish** (`scripts/site-run.sh`): the published site is from this commit of `main` (`commit` in `apps.json`) and has the first commit to try.
6. **A run never puts an older site back.** `web-site.sh` writes the number of the CI run into the site's `apps.json` (`run`), and before a deploy of `main`'s site `scripts/pages-order.sh` reads the published one: when that comes from a later run, nothing is deployed and the summary says so. Comparing the commits here is not enough, since a scheduled, a manual and a push run can have the same commit and different ones of SSS. The deploys are in one concurrency group, so nothing comes between the check and the deploy. A run that is started again has its old number. The same script compares the commits of SSS too: when the site to deploy has an older one than the published site, or that cannot be told, the run gets a warning and its summary says that players can lose saves. It is deployed all the same, since the rest of the site is newer. The check is here because another run may have deployed after the commits were chosen.
7. **The nightly downloads stay at `sss.ref`**, which their notes name. Nine jobs build them and check most against records of the pinned commit.
8. **The publishing is tested on pull requests that change it.** `scripts/site-run.sh` knows its paths; the job `site` then also runs `scripts/sss-publish.sh --test`, every step of decision 3 with the commit of `sss.ref`. That commit is known to build and start, so a failure is one of the scripts and fails the job. Nothing of it is published, and the job gets no secret.
9. **A lasting fallback makes a workflow of its own red**: `sss-behind.yml`, once a day, some hours after the daily run. `scripts/sss-behind.sh` fails when for more than two days the published commit has not been the newest green one of `master`, or `master` has had pushes with no green run. The time is the age of SSS's own runs, so nothing is stored, and a passing error of one night does not show. It is no job of `ci.yml`, because its cause can lie outside this repository, and a red `ci` run on `main` stops merging, keeps the nightly downloads from being replaced and makes the next daily run a complete one.
10. **A red run of either has a rule**, for whoever coordinates the work here and reads the last ones at the start of a session.
   - `sss-behind` red: the pin has to move, or SSS's `master` needs a look. It stops no merge.
   - A red refresh, with the site's jobs only: a defect to fix, or run again when it failed before the project's code ran. It is not a red `main` either; `scripts/merge-pr.sh` passes over it (ADR-1802).
   - A red daily run with every job is a red `main`.
11. **The pin has a rule instead of automation**, for whoever coordinates the work here and checks it at the start of a session: it moves (`scripts/sss-pin.sh`) at the latest when it is 3 days or 10 commits behind a green `master`, and at once when a run on `main` says that it published another commit because the one of `master` did not build or start. From then on the pin is the fallback, if it is newer than what the site has.

### Why the newest green commit, not the head

While the head's own CI runs (2 to 32 minutes in the runs read for #773), and for as long as a red head stays, using the head only would leave the page at the fallback, although a newer commit is known to be good.

### Why the fallback is not the pin

The pin can be older than what is published, and **a step back can cost players their saves**: an SSS that writes its settings file leaves out the keys it does not know, so a visit to an older page can remove the `story_*` keys and any other newer ones from the browser for good. At the commit published last, the page knows every key that it has written itself. The pin comes last because it can always be published: its page is built and tested in the same run. A step back is then possible in these cases, each with the warning of decision 6:

- the commit published last does not build or start any more, with this repository's `main` as it is now, or is no longer on SSS's `master`;
- the published `apps.json` is absent, damaged or cannot be read, and the newest green commit fails too;
- a passing error, such as a network that is down for some minutes, hits both commits in one run. The site then records the pin, so that the commit from before is no fallback any more, and only a green commit of `master` leads on from there.

## Consequences

- The page can be newer than the downloads and than what the tests ran on. What covers it is SSS's own CI and the start in headless Chrome; its game-level checks against qb64pe come with the next pin.
- A failure at `master` can be a QBooster defect (an unsupported keyword). The page then keeps the SSS it has. It does not stop merging; it is visible in the run's summary and warnings, and after two days in a red run of `sss-behind`.
- `main`'s `site` job builds SSS a second time and starts it four more times; after a failure a third time.
- One `ci` run a day is added: every job when `main` has changed since its last complete green run, else the site's jobs (ADR-1802). A red one with every job stops merging; a red one for the site alone does not. For the site alone it costs about 23 job minutes when something is to be published (the jobs of run 52396755288, whose whole took 389), and two short jobs when not.
- The refresh cannot be started by hand; a manual run is a complete one. `sss-behind` can.
- Telemetry: rows from the page carry the version of the published commit and that commit's row format; nothing else changes (ADR-1486).
- The numbers belong to the workflow file: if `ci.yml` is ever replaced by a workflow of another file, they may start again at 1, and `run` has to be taken off the published `apps.json` once. A published file that cannot be read fails the job `pages` instead of deploying.

## Alternatives

- **A trigger from SSS's CI** (`workflow_dispatch` or `repository_dispatch`): minutes instead of a day or so, but it needs a token for this repository in SSS. An option, not taken.
- **A small workflow that rebuilds only the page every few hours**: a second writer to `gh-pages` with its own write permission and its own copy of the site's assembly.
- **Moving `sss.ref` by a bot**: a pin needs qb64pe's re-bless and somebody to read what newly fails.

## Evidence

- `scripts/sss-publish-test.sh` (`make test`): the scripts with stubs, every step of the publishing failing in turn, for the first commit and for both, the site's commit newer than the pin, older than the pin, missing, damaged and off `master`, and every answer of the order check; `scripts/site-run-test.sh`: when the site is built, published or tested, and when SSS counts as behind; `scripts/apps-check-test.sh`: the commit in `apps.json`, `credits.html` and the licence address; `scripts/web-site-test.sh` in CI: the card, the credits page and the links in Chrome.
