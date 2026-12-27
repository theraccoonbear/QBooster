# ADR-1654: qtrek and Mars-Rescue, third-party MIT games, are gallery apps built unmodified from their pinned commits

- **Status:** Accepted
- **Date:** 2026-12-26
- **Related:** #654, #655, #549, #550, #316, ADR-1345, ADR-1550, ADR-1628, ADR-1629, ADR-1639

## Context

The oracle programs qtrek and Mars-Rescue are pinned in `oracle-programs.ref` and are MIT-licensed (licence findings on #549). The oracle compares their instrumented copies (ADR-1629); what a visitor plays must be the real game. The manifest of the gallery (ADR-1550) already has the source kind `pin`, which nothing built until now, and `scripts/web-app.sh` (ADR-1639) builds the in-repo apps in a matrix of CI jobs.

## Decision

- **Manifest.** `apps/apps.json` has `qtrek` and `mars-rescue`, `source.kind` `pin`: `ref_file` `oracle-programs.ref`, `name` (the line of that file), `fetch` `scripts/fetch-oracle.sh`. A pinned app also has `credit` (`author`, `repo`, `licence_file`: the file of the checkout that holds the licence text). `scripts/apps-check.sh` requires these, that the named line gives a 40-digit SHA and that the fetch script exists; `scripts/app-pin.sh` gives the pinned commit (also for `web-site.sh`).
- **Build.** `scripts/web-app.sh NAME` fetches the checkout (`scripts/fetch-oracle.sh NAME`, on the host, since the container has no network; the container re-checks that HEAD is the pinned commit), builds the entry of `build/oracle/NAME` with `scripts/web-build.sh`, and fails unless the checkout is still at the commit with no local change afterwards. There is no instrumented copy and no sed: the source that is built is the one at the commit. The CI job `web-apps` restores the checkouts with `.github/actions/oracle-programs` (cached by `oracle-programs.ref`) before the build; `--list` now lists pinned apps too.
- **Credit and licence.** MIT requires the notice to travel with the program. The page directory gets `LICENSE.txt` (the licence file of the checkout, verbatim) and `credits.html` (title, author, upstream repository, the pinned commit as a link, the licence line, and that QBooster compiled the game from that commit without change); `web-build.sh --credits` sets `credits` in `config.js`, and the page shows a "Credits and licence" link to `credits.html` in its corner. The gallery's card of such an app (from `credit` in the site's `apps.json`, which `web-site.sh` extends with the commit) names the author, links the repository and the commit, says "unmodified, compiled by QBooster" and links `LICENSE.txt`. `apps-check.sh --site` fails when an app with a `credit` lacks `credits.html` or `LICENSE.txt`.
- **Tests.** `scripts/web-test.mjs --check qtrek|mars-rescue` (run by `scripts/web-site-test.sh` for every in-repo and pinned app, with the JSPI and the Asyncify build) plays the game by keys and requires, by pixel counts of the colours the game draws: qtrek: title screen, Space to the first level with its status bar, a turn and the phaser, Esc to the title screen, Esc ends the program with status 0; Mars-Rescue: the intro, a key to the difficulty choice, 2 to wave 1 over Mars, thrusters, Esc to the score screen, a key back to the intro, Esc to `exitGame` and then a key to end. The program must be running after every step but the last, with nothing on stderr. A step's screen is waited for until its colour counts hold (20 s at most) and the counts are printed, so a sample taken early or late is not a failure; the pauses before keys remain, since the games read keys some time after a screen appears and nothing on the page says when. Only colours the game draws the same on every run are counted: qtrek seeds its random numbers from the clock, so the enemy's path, its bolts and the collisions of the first seconds differ from run to run, and with them the two shield bars (#ff4100: 235 to 272 pixels in 50 local runs, 80 in one CI run, depending on hits taken and given; #662); the status bar's frame and labels (#0000ff, #000071, #ffbe00) are the same in every run. The `gallery` check also requires every credited card's text and links and that `LICENSE.txt` and `credits.html` are served with the right content. Fixtures in `scripts/apps-check-test.sh` cover the manifest rules, `app-pin.sh` and the credit files of the site check.

## END in the browser

Mars-Rescue leaves through `exitGame`, which ends with `END`. Since ADR-1628 `END` in a shown window waits for a key; in the browser build the program keeps running until a key arrives (the test requires it to be running 1.5 s after the Esc that reaches `END`), and then ends with status 0 (the page shows "The program ended"). The thanks screen and the "Press any key to continue" prompt are on a text page (`SCREEN 0`), which the window backends do not draw (`qbrt_plat_screen_place`, `runtime/backends/sdl2/program.c`; the browser shows the same): the canvas keeps the last graphics frame, here the intro, while the program waits. That gap is #655.

## Consequences

- Two more third-party games, each about 0.6 to 0.9 MB, in the gallery and the previews; each is built once per CI run in its own `web-apps` job.
- A change of a pin in `oracle-programs.ref` changes what is published; the entry's licence quote and URL (at the pinned commit) are re-read in the same change.
- Mars-Rescue's secret fifth difficulty, shown only after a restart, contains a vulgar label in the upstream text; the program is published as it is.
- Text pages in a window are not drawn: #655.

## Evidence

`scripts/apps-check-test.sh`, `make test`, the CI jobs `web-apps` (per app), `site` (`scripts/web-site-test.sh` in both browser modes) and the preview of the pull request.
