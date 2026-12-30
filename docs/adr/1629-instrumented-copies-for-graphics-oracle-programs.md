# ADR-1629: Graphics oracle programs are compared through a per-program instrumented copy, built identically by qb64pe and qbooster

- **Status:** Accepted
- **Date:** 2026-12-26
- **Amended by:** ADR-1839 (a hash of the screen at every key poll, besides the pictures), ADR-1899 (a copy of a program of this repository; `QBAsk`, for answers that are typed)
- **Related:** #629, #549, #316, #628, #609, ADR-1345, ADR-1042, ADR-1047, ADR-1055, ADR-1083

## Context

ADR-1345 compares what a console program prints, how it exits and which files it leaves. A program that draws to a window (qtrek and Mars-Rescue, the first batch of #549) needs its frames compared, and a run of both unmodified programs showed why that cannot be done from outside:

- Neither program calls `_DISPLAY`, so `QBRT_FRAME_DIR` (ADR-1047) writes nothing, and qb64pe has no frame output at all; the dev image has no screenshot tool.
- Both seed with `RANDOMIZE TIMER`. `QBRT_TIME_OF_DAY_MS` fixes where qbooster's day starts but `TIMER` still advances, and qb64pe has no such control.
- Both pace themselves by the clock (`PLAY "l64p64"` in qtrek, a `TIMER` busy-wait and a 0.3 s `INKEY$` flush loop in Mars-Rescue). A key typed by `xinject` (qb64pe) or `QBRT_INPUT` (qbooster) lands on a different frame in each run, and the number of `INKEY$` calls in the flush loops depends on the clock.

## Decision

- **An instrumented copy.** The third-party sources stay read-only: fetched at a pinned commit (`oracle-programs.ref`, `scripts/fetch-oracle.sh`) and never edited. Per program, `conformance/oracle-programs/NAME/instrument.sed` is a small checked-in sed script, and `conformance/oracle-programs/frames-helper.bas` is one shared helper. `scripts/oracle-programs.sh` copies the checkout into `build/oracle-programs/BUILDER/NAME/ENTRY.src`, passes the entry's source through the sed script (it fails when the script changes nothing), appends the helper (with the source's line endings), and builds that copy. qb64pe and qbooster compile the same text.
- **What the instrumentation does.** The seed becomes `RANDOMIZE 7`. Every key poll that the program's loops make (`INKEY$` in qtrek; the main loop's poll and the blocking wait of `waitForKey$` in Mars-Rescue) goes through the helper, which counts calls and returns the key that `keys.txt` schedules for that call number. The helper saves the screen with `_SAVEIMAGE` at the calls that `keys.txt` names (`every K`, a final frame, a frame at each blocking wait) and ends the program at `max N`. The run is the same in any build however it is paced, because input and capture are tied to the program's own polls and not to the clock. Mars-Rescue also saves a frame before each wave's `SLEEP 3`, and its closing `END` is kept: the helper saves the exit screen as `exit.png` and makes the file `exitready` just before it, and the entry's exit-input script (`exit.input.txt`, a sixth field of the `entry` line of `runs.tsv`) types the key that ends END's wait (ADR-1628), by `scripts/xinject.c` under qb64pe and by `QBRT_INPUT` under qbooster. xinject's wait for the file lasts the run limit (`XINJECT_WAIT_SECS`), since the game is paced by the clock.
- **Entries.** `runs.tsv` gains two optional fields on `entry NAME SOURCE [SED KEYS]`. `keys.txt` (one per entry, `conformance/oracle-programs/NAME/ENTRY.keys.txt`; directives in the header of the helper) is copied into the run directory. qb64pe runs an instrumented entry under `xvfb-run` (a private X server per run). `xvfb-run` folds standard error into standard output, so the transcript drops the lines that libasound prints for the missing sound card in the dev image (`ALSA lib ...`).
- **Goldens.** The frames are files in the run directory, so ADR-1345's transcript already lists them as `sha256 size name`: the goldens are hashes, not PNGs (ADR-1042: the same PNG bytes in both builds), and `conformance/oracle-programs/NAME/expected/ENTRY.txt` is written only by `scripts/dev.sh scripts/oracle-programs.sh --bless` from qb64pe. Repository size stays small (a few KB per entry).
- **The unmodified program.** Each program also has an entry without sed, keys or runs (`unmodified`): both builds compile the program as it is, and qbooster must compile it too. It is not run, since both builds sit on the title screen for a key that nothing sends.
- **Entries at first.** qtrek `play` (700 calls: movement in every direction, torpedo, plasma and phaser, sound on and off, pause and resume, quit to the title screen and out), `sweep` (900 calls) and `fire` (1200 calls); Mars-Rescue `win` (intro, difficulty, wave 1 flown, the other eleven waves skipped with the F10 cheat, win screen, exit) and `quit` (wave 1 flown, ESC, score screen, exit). Each runs in about 20 to 40 s. All of them pass and are in `conformance/oracle-passing.txt`. `make oracle-test` and the existing `oracle-programs` job of `ci.yml` (dev image, run limits as in ADR-1345) run them; the `oracle` workflow's `--check` runs the qb64pe builds against the goldens.

## Not covered

- Audio. qb64pe's captured device frames are not stable between runs (`scripts/sound-oracle.sh`), so game audio needs scripted waits between sounds or a repeat-until-agree rule; it is left for a later change.
- The text of END's own prompt: the window is gone when the program ends, so `exit.png` is the exit screen before END.
- qtrek's `gameOver` and high-score save, and Mars-Rescue's out-of-fuel and out-of-oxygen screens, were not reached by the scripts; Mars-Rescue's restart into a second game takes 24 waves of `SLEEP 3` and exceeds the run limit.

## Consequences

- Real-time graphics programs join the ratchet with frame-exact comparison and no change to their sources.
- A program's own control flow is touched only where the sed script says so, in a few lines that are listed in the script; a change in qbooster that alters one pixel of any compared frame fails the entry (checked by perturbing `qbrt_line`: all five entries differ).
- Moving a pin re-blesses, and the sed script must still match; a script that no longer changes the source fails the entry.
- Mars-Rescue's instrumented copy skips its clock waits (#651): the per-pass 10 ms busy-wait, the 1 s "GET READY!" wait, the 0.3 s key flush and the 3 s SLEEP of each wave's intro. The program reads TIMER nowhere else, input and capture are tied to its polls, and the blessed transcripts are unchanged, so the entries' run time no longer depends on machine load.
