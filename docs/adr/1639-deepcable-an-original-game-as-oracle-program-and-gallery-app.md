# ADR-1639: Deepcable, a game written for this project, is an oracle program (built unmodified, scripted runs) and a gallery app

- **Status:** Accepted
- **Date:** 2026-12-26
- **Related:** #639, #638, #549, #550, #316, ADR-1345, ADR-1629, ADR-1550, ADR-0004

## Context

The oracle programs of #549 are third-party sources: pinned, read-only, and (ADR-1629) compared through an instrumented copy, because a real-time program seeds from the clock, paces itself by the clock and offers no way to capture its screen. Their licences also decide whether they may be published in the gallery (ADR-1550). A program written here can avoid all of that: it can be deterministic by design, take its own test hooks, and be the same text in the test and in the shipped page. The design must not copy an existing game; mechanics are those of the genre, the theme, look, text and sounds are original.

## Decision

- **The game.** `apps/deepcable/deepcable.bas`. A survey drone lays cable through four cave chambers: the cable is its body, ore cores lengthen it by 3, gems (timed, random) by 6 and 50 points; rock and the cable itself cost one of three battery cells (an extra cell at every 500 points, at most five); a chamber is cleared when its ore quota is collected, and the chambers repeat with a higher quota and a higher tick rate. SCREEN 13 with a custom palette (animated for the ore's glow), cells of 8 by 8 pixels, text with LOCATE/PRINT/PRINT USING and box characters, enlarged title lettering made by reading the font back with POINT, sprites with GET and PUT (PSET and XOR), LINE (plain, B, BF, dashed), CIRCLE, PAINT with a border colour, DRAW with S and C and M, VIEW SCREEN, PLAY with built strings, SOUND, DATA/READ/RESTORE, a TYPE with a fixed string, arrays of integers and strings, and file output with WRITE # for the trace.
- **Determinism and input.** `--seed N` calls `RANDOMIZE N`, otherwise `RANDOMIZE TIMER`. The game reads a key only in `ReadKey$` (INKEY$), once per tick and once per poll in every menu; the tick rate is a `_LIMIT` that a scripted run skips. A run is therefore a function of the seed and the keys.
- **Test hooks in the shipped source.** `--script FILE` (format in the header of the source: `key POLL TOKEN`, `every K`, `marks`, `prefix NAME`, `trace`, `max N`) replaces the keyboard by the script, saves frames with `_SAVEIMAGE` (at every Kth poll, at each milestone of the game, and at the end), and writes `NAME-trace.csv`, one row of game state per poll. Without the argument the hooks do nothing; the browser page has no arguments. There is no instrumented copy and no sed script: the program that is built, run and blessed is the one that ships.
- **Harness.** `conformance/oracle-programs/deepcable/runs.tsv` has `source`, `in-repo`, `apps/deepcable` (`scripts/oracle-programs.sh`): no fetch; the program is copied into `build/oracle-programs/BUILDER/deepcable/main.src` and built from the copy; the pin in the transcripts' `commit` line is `in-repo sha256:` and a hash of the files under the path, so any edit of the game fails the qbooster run until it is re-blessed in the same change; the entry's keys field (`*.keys.txt`) names the files of the program's data directory copied next to the executable. qb64pe runs the entry under `xvfb-run` (ADR-1629). One entry, one qb64pe compile, four runs with their own key scripts and seeds: `title` (idle title, sound toggle, quit), `play` (a turn, pickups and growth, a gem, pause, sound off and on, a chamber cleared, the next chamber, a crash, the splash again, leave, quit), `over` (three crashes, game over, restart, WASD, the no-reverse rule, pause, leave), `deep` (a self-bite, two gems, the extra cell, chamber 2 cleared, chamber 3, crash, leave).
- **Goldens.** The frames and traces are files in the run directory, so the transcript lists each as `sha256 size name`; `expected/main.txt` is written only by `scripts/dev.sh scripts/oracle-programs.sh --bless deepcable` from qb64pe 4.5.0. `deepcable/main` is in `conformance/oracle-passing.txt`.
- **Gallery.** `apps/apps.json` has an `in-repo` entry (project licence, MIT). `scripts/web-app.sh NAME` builds an in-repo entry with `scripts/web-build.sh` from its manifest fields; `scripts/web-app.sh --list` gives the matrix of the CI jobs `web-apps-list` and `web-apps`, each uploading the page as the artifact `web-app-NAME`; the `site` job passes them to `scripts/web-site.sh --pages`. `scripts/web-test.mjs --check deepcable` (in `scripts/web-site-test.sh`, both builds) starts the page, presses the title and splash keys, turns and pauses, and requires a running program, no stderr and the cave colours on the canvas; the gallery check requires the grid's link.

## Consequences

- Real-time graphics, palette animation, GET/PUT, PAINT, DRAW, VIEW SCREEN, PLAY/SOUND calls and file output are compared frame for frame in one whole program that is not third-party.
- Frames are compared as PNG hashes; audio is not compared (ADR-1629). BEEP is not used: qb64pe writes to `/dev/tty` for it, which put shell errors into the transcript.
- `_SAVEIMAGE` of a palette screen writes alpha 0 for every entry set with PALETTE (qb64pe's behaviour, matched by the runtime); the RGB values are what differs between frames.
- Changing the game means a new bless in the same change; the PR says so.

## Evidence

`scripts/dev.sh scripts/oracle-programs.sh --check deepcable` (qb64pe against the blessed transcripts), `make oracle-test` (qbooster), `scripts/oracle-programs-test.sh` (the in-repo mechanism on a stand-in), `scripts/apps-check-test.sh`, CI jobs `oracle-programs`, `web-apps`, `site`.
