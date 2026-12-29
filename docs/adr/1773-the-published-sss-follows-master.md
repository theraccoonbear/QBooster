# ADR-1773: The published SSS is the newest green commit of its master; the tests keep the pin

- **Status:** Accepted
- **Date:** 2026-12-28
- **Related:** #773 (this decision, with the measurements); ADR-0003 (the pin), ADR-1506 (the nightly downloads), ADR-1518 (the reusable workflow), ADR-1550 (the site)

## Context

`sss.ref` pins the SSS commit that the test oracle is recorded from (ratchets, WAV sums, milestones), and it also decided which SSS was published. A pin moves with a re-bless and a full check, so the published game lagged: 15 commits and four days behind SSS's `master` on 2026-12-28. The published game has to follow `master` closely, the tests have to stay reproducible, and a defect in SSS must not make this repository's `main` red.

## Decision

1. **The commit to publish is settled once per run**, by the job `sss-web-ref` (`scripts/sss-published.sh`): off pull requests the newest commit of `master` with a green `Build` run on its push, read through the public API with the run's own token. No answer gives the commit of `sss.ref`, with a warning. On a pull request it is always that of `sss.ref`. Every later step uses the job's output; nothing asks again.
2. **What gates does not change.** The reusable workflow, its check and the tests of the assembled site run on the commit of `sss.ref`, on pull requests and on `main`; so does every other job.
3. **The last step of the job `site`, off pull requests, puts in the commit to publish** (`scripts/sss-publish.sh`): it fetches that commit, checks its files, builds the page as `sss-web.yml` does, assembles a second site with it and runs `scripts/web-site-test.sh --sss` on that (the gallery, the redirect of old links, and SSS started from `apps/sss/`, with both builds). Only if all of it passes does the second site take the place of the tested one. Any failure leaves the site with the commit of `sss.ref`, exit status 0, a warning on the run and a line in its summary with both commits and the step that failed.
4. **The page names its commit.** `web-site.sh --commit NAME=SHA` writes it into the site's `apps.json` (`built`), from which the gallery's card shows it; `apps/sss/credits.html`, linked from the game's page, names it too, and the licence address in `apps/apps.json` holds `@COMMIT@` instead of a SHA. `apps-check.sh --site` fails when they differ.
5. **`ci` also runs once a day on `main`** (09:23 UTC), and the `pages` job publishes from every run on `main`, not from pushes alone. So a push to `master` appears with the next merge here, at the latest within about a day; a manual run of `ci` on `main` publishes too, and one on another branch deploys nothing. Each of these runs builds and deploys the whole site; SSS is never deployed alone, since a deploy replaces what is under `apps/`.
6. **A run never puts an older site back.** `web-site.sh` writes the number of the CI run into the site's `apps.json` (`run`), and before a deploy of `main`'s site `scripts/pages-order.sh` reads the published one: when that comes from a later run, nothing is deployed and the summary says so. Comparing the commits here is not enough, since a scheduled, a manual and a push run can have the same commit and different ones of SSS. The deploys are in one concurrency group, so nothing comes between the check and the deploy. A run that is started again has its old number.
7. **The nightly downloads stay at `sss.ref`**, which their notes name. Nine jobs build them and check most against records of the pinned commit.
8. **The pin has a rule instead of automation**, for whoever coordinates the work here and checks it at the start of a session: it moves (`scripts/sss-pin.sh`) at the latest when it is 3 days or 10 commits behind a green `master`, and at once when a run on `main` says that it published `sss.ref` because `master` did not build or start.

### Why the newest green commit, not the head

While the head's own CI runs (2 to 32 minutes in the runs read for #773), and for as long as a red head stays, using the head only would put the page back to `sss.ref`, which can be days older. An older SSS also writes its settings file without the keys it does not know, so a step back can cost a player a story save.

## Consequences

- The page can be newer than the downloads and than what the tests ran on. What covers it is SSS's own CI and the start in headless Chrome; its game-level checks against qb64pe come with the next pin.
- A failure at `master` can be a QBooster defect (an unsupported keyword). It does not stop merging, and it is visible only in the run's summary and warnings, which the rule for the pin tells the coordinator to act on.
- `main`'s `site` job builds SSS a second time and starts it four more times.
- One `ci` run a day is added: every job when `main` has changed since its last complete green run, else the site's jobs (ADR-1802). A red one with every job stops merging; a red one for the site alone does not.
- Telemetry: rows from the page carry the version of the published commit and that commit's row format; nothing else changes (ADR-1486).
- The numbers belong to the workflow file: if `ci.yml` is ever replaced by a workflow of another file, they may start again at 1, and `run` has to be taken off the published `apps.json` once. A published file that cannot be read fails the job `pages` instead of deploying.

## Alternatives

- **A trigger from SSS's CI** (`workflow_dispatch` or `repository_dispatch`): minutes instead of up to a day, but it needs a token for this repository in SSS. An option, not taken.
- **A small workflow that rebuilds only the page every few hours**: a second writer to `gh-pages` with its own write permission and its own copy of the site's assembly.
- **Moving `sss.ref` by a bot**: a pin needs qb64pe's re-bless and somebody to read what newly fails.

## Evidence

- `scripts/sss-publish-test.sh` (`make test`): the scripts with stubs, every step of the publishing failing in turn, and every answer of the order check; `scripts/apps-check-test.sh`: the commit in `apps.json`, `credits.html` and the licence address; `scripts/web-site-test.sh` in CI: the card, the credits page and the links in Chrome.
