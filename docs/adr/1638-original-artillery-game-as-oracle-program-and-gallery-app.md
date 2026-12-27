# ADR-1638: Hoverlob, an original artillery game, is an oracle program and a gallery app

- **Status:** Accepted
- **Date:** 2026-12-26
- **Related:** #638, #549, #550, #316; ADR-1345, ADR-1629, ADR-1550, ADR-1047, ADR-1042

## Context

The oracle programs of #549 are third-party sources, pinned and read-only, and a graphics program had to be compared through an instrumented copy (ADR-1629) because it seeded from the clock and polled keys in real time. Their licences also decide what the gallery (ADR-1550) may publish: two candidates have no grant.

A program written for this project has none of those constraints: its source is ours, so it can carry what the test needs, and the shipped game can be the tested game. It is also the one place to exercise, in a single program that qb64pe builds, the classic graphics, sound and text statements that qbooster supports.

## Decision

### The game

`apps/artillery/artillery.bas`, **Hoverlob**: an original two-player, turn-based artillery game, under the project's licence (MIT, `LICENSE`). It does not reuse the theme, names, art, text, sounds or layout of any existing game.

- Two hovercraft sit on generated hills (a sum of three sines with random frequency and phase, flattened and blended around each craft) under a dusk sky, stars, a sun and a wind sock. Each turn a player sets the barrel angle (5 to 85 degrees) and the power (10 to 100) and fires a plasma orb. Gravity, wind (-9 to 9, a random walk each turn) and the terrain decide where it lands. A blast within 22 pixels of a craft destroys it, so a self-hit scores for the opponent; every blast digs a crater that lasts for the round, and craft settle into the new ground. The first player to the score (default 3, `--to N`) wins; Enter plays again, Esc quits.
- Screen 13 with a custom palette (`PALETTE`). Statements: `SCREEN`, `PALETTE`, `LINE` (plain, `B`, `BF`, dotted style), `CIRCLE` (ellipse and arc), `PAINT`, `DRAW`, `PSET`, `POINT` (the orb's collision with terrain), `GET` and `PUT` (`XOR` for the orb), `LOCATE`, `COLOR`, `PRINT`, `CLS`, `SOUND`, `PLAY`, `DATA`/`READ`, `SELECT CASE`, `RANDOMIZE`, `COMMAND$`, `OPEN`/`LINE INPUT`, `_DISPLAY`, `_LIMIT`, `_SAVEIMAGE`, `INKEY$`. The exact list of qb64pe keywords the source uses is `conformance/oracle-programs/artillery/keywords.txt` (feeding `docs/coverage.md`).
- Input is only through `INKEY$`, in one function (`NextKey$`), which is also where the game waits for a frame (`_DISPLAY`, `_LIMIT 60`). Every animation is counted in loop iterations, never in time.

### Determinism and replay, in the shipped program

- `--seed N` fixes the generator (otherwise `RANDOMIZE TIMER`).
- `--replay FILE` takes the keys from a script by poll number instead of the keyboard, and saves the screen with `_SAVEIMAGE` at the polls the script names. The format is that of `conformance/oracle-programs/frames-helper.bas` (`every K`, `max N`, `key CALL TOKEN`), so a script is read the same way. The game that is tested is the game that ships: there is no instrumented copy, and a run is the same in any build however it is paced, because input and capture are tied to the game's own polls.

### Harness

`scripts/oracle-programs.sh` learns a program that lives in this repository. `runs.tsv` has a line `source<TAB>in-repo<TAB>DIR`; the program's checkout is DIR, and its "commit" in the transcript header is a 40-digit hash of the names and contents of the files under DIR, so any edit of the game needs a new bless (and the PR says so). An entry's sed field is `-`: nothing is instrumented, the keys file is copied to `keys.txt` in the run directory, and the run's arguments (`--replay keys.txt --seed 7 --to 2`) reach the program. qb64pe runs it under `xvfb-run` as for the instrumented entries. `QBOOSTER_ORACLE_INREPO_ROOT` replaces the checkout as the base of DIR for `scripts/oracle-programs-test.sh`.

Entries (`conformance/oracle-programs/artillery/`), both in `conformance/oracle-passing.txt`:

- `match` (seed 7, first to 2; 1655 polls, a frame every 25: 66 frames): title screen, aiming with every key (barrel, power, big power steps), a shot that falls short, one that leaves the field, a direct hit and the round banner, wind changes every turn, craters in the hills, three rounds, the win screen and Esc.
- `duel` (seed 3, first to 2; 960 polls, 38 frames): a barrel raised to 85 degrees and a self-hit, a hit from a blast beside the craft, the other player's win, Enter for a rematch and Esc during aiming.

The goldens are the sha256 of each frame, as for the other graphics programs; they are written only by `scripts/dev.sh scripts/oracle-programs.sh --bless`.

### Gallery

`apps/apps.json` lists `artillery` (publishable, `source.kind` in-repo, the project's licence quoted). `scripts/web-app.sh NAME OUT` builds an in-repo app from its manifest entry through `scripts/web-build.sh`; the `web-apps` matrix job of `ci.yml` runs it for each in-repo app (a new app is one more matrix entry) and uploads the page as `web-app-NAME`; the `site` job downloads them (`scripts/web-site.sh --apps-dir`) and assembles the site as before. `scripts/web-site-test.sh` runs each such app in headless Chrome with both builds (`web-test.mjs --check app`: 300 frames, a key, no stderr, a non-blank canvas), and its gallery check requires a card for every publishable app. The preview of a pull request links the app (`scripts/pages-comment.sh`).

## Consequences

- The oracle set gains a program whose every frame is checked against qb64pe, with no pin, no fetch and no licence question; the gallery gains a second app that nobody else's licence restricts.
- Frames saved after `PALETTE` changes have alpha 0 for the changed entries, in qb64pe and in qbooster alike (their PNG bytes agree); a viewer that honours alpha shows them as white. The golden is the hash, so this does not matter to the check; to look at a frame, force the alpha to 255.
- Editing the game means a re-bless, and a re-bless is legitimate only because the case itself changed.
- The audio is not compared (ADR-1629, "Not covered"); `SOUND` and `PLAY` are run and must not fail or stall.

## Evidence

- `scripts/dev.sh scripts/oracle-programs.sh --bless artillery`, then `scripts/oracle-programs.sh artillery`: `match` and `duel` pass frame for frame (104 frames).
- `scripts/oracle-programs-test.sh` (the in-repo cases), `scripts/apps-check-test.sh`, `make test`.
- CI jobs `oracle-programs`, `web-apps`, `site` and the pull request's preview.
