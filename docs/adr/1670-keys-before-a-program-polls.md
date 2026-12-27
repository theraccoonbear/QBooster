# ADR-1670: Keys that arrive before a program polls

- **Status:** Accepted
- **Date:** 2026-12-27
- **Related:** #670, ADR-1055, ADR-1066, ADR-1668

## Context

In qb64pe's window a key is handled when it is pressed: it enters the `INKEY$` buffer (15 keys, later ones dropped), the `_KEYHIT` queue (8191 codes, the oldest dropped) and sets the flag that ends `SLEEP`, whether or not the program is reading input. qbooster's backends hand platform events to the runtime only when the program polls (`qbrt_input_pump`). The events wait meanwhile: in SDL's queue (sdl2), in the page's queue (`qbrtWeb.events`, browser.js), in the input script (headless).

## Findings

Measured with `conformance/win_keys_early.bas` (taps during a busy wait on `TIMER` and during `_DELAY`, 20 taps against the 15-key limit, a held Shift) and `runtime/tests/browser/early_keys.bas` (600 taps):

1. Buffering before the first poll already matched qb64pe in the sdl2 and browser backends for those cases.
2. `SLEEP` after a press that arrived earlier ended at once on the sdl2 and browser backends; in qb64pe it lasts its time (the press set `sleep_break` before `sub_sleep` cleared it). `qbrt_sleep` cleared the flag first and read the waiting press afterwards. Fix: `qbrt_sleep_break_clear` reads the waiting events first (`runtime/core/qbrt_keys.c`).
3. The page's queue stopped taking events at 1024 (512 taps), dropping the newest; qb64pe keeps all 1200 `_KEYHIT` codes of 600 taps. Fix: the cap is 65536 events; pointer moves alone stop at 1024 so that a pointer over the page cannot crowd out keys.
4. The queue is emptied only by the program's polls, so it stays non-empty while a program computes without reading input (Mars-Rescue's `drawIntroLevel` holds it for about 1 s). That is the same as a window's buffers and is not a stall. Keys lost in the gallery games come from the games: Mars-Rescue's `waitForKey` flushes `INKEY$` for 0.3 s before it waits, and `k$ = INKEY$` precedes `SLEEP 3`.

## Decision

- The headless backend hands a script's events out as the program polls, so it cannot model keys that arrive during a wait. A case with `' realtime-input` in its first five lines runs only where a real source delivers them (`QBOOSTER_INPUT_INJECT`, `scripts/web-test.sh`) and is skipped by `scripts/conformance.sh` elsewhere. `win_keys_early` is blessed from qb64pe by `scripts/bless.sh` and runs in the sdl2 job's injection step and in `scripts/web-test.sh`.
- `runtime/tests/browser/early_keys.txt` is written by `scripts/early-keys-oracle.sh` from qb64pe's window (600 taps typed by xinject, about 25 s; `--check` compares). It is not a conformance case because of that run time. `scripts/web-test.mjs --check earlykeys` sends the same taps to the page without a pause and then creates the file the program waits for.
- `scripts/web-test.mjs`'s pinned-game check no longer pauses before or after a key: each key is sent when the previous step's screen has its colours. The summary line counts only steps without a failure.
