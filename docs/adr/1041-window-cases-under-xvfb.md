# ADR-1041: Window cases are blessed under xvfb-run in the dev image and run headless through qbooster

- **Status:** Accepted
- **Date:** 2026-12-15
- **Related:** issues #41, #46, #38; ADR-0001, ADR-0004, ADR-0016, ADR-1036, ADR-1083, ADR-1113

## Context

Until now, `scripts/bless.sh` ran only `$CONSOLE:ONLY` programs. Those programs cannot open a screen, so `SCREEN`, `_DISPLAY` and the window statements that M3 needs (#46) had no qb64pe-blessed cases.

A qb64pe program built with `$CONSOLE` (without `:ONLY`) has both a window and a console. It needs an X server to start. The development host has no Xvfb, but the dev image has `xvfb` and `xauth` (ADR-1083), and CI's oracle job already runs `bless.sh --check` in that image.

qb64pe 4.5.0 behaviour, measured under `xvfb-run` in the dev image:

- **Startup.** A `$CONSOLE` program starts with `_DEST`, `_SOURCE` and `_DISPLAY` all -2 (SCREEN 0 page 0) and `_CONSOLE` -10. So PRINT reaches stdout only after `_DEST _CONSOLE`.
- **Exit.** At exit the program writes to stdout what a `$CONSOLE:ONLY` program writes:
  - END, and falling off the end, write `"\nPress enter to continue"`, then return at end of input.
  - SYSTEM writes nothing.
- **`$SCREENHIDE`.** libqb's `sub__display` returns at once when `screen_hide` is set. So under `$SCREENHIDE`, `_DISPLAY` leaves `_AUTODISPLAY` at -1. In a shown window, and in a `$CONSOLE:ONLY` program, `_DISPLAY` makes it 0.
- **`_SAVEIMAGE` and POINT.** Both read the image, not the frame last presented. Drawing made after `_DISPLAY` is visible to them at once.
  - So "drawing after `_DISPLAY` is not presented until the next `_DISPLAY`" (#46) is not observable from BASIC.
  - In qbooster it is observable only through `qbrt_plat_present_frame` (#47).
- **Window functions with no input.** `_FULLSCREEN` reads 0, then 1 after `_FULLSCREEN`, 2 after `_FULLSCREEN _SQUAREPIXELS`, and still 2 after `_FULLSCREEN OFF`. That last value comes from `sub__fullscreen`: it leaves the pending request alone when the requested mode equals the current one, and the current one is still 0.
  - `_EXIT` and `_MOUSEINPUT` read 0.
  - `_MOUSEX` and `_MOUSEY` read -1 under `$SCREENHIDE` and 0 in a shown window.

## Decision

1. **The case kind.**
   - A window case is a conformance case (`conformance/` or `conformance/pending/`) with the line `' window` among its first five lines.
   - It is a `$CONSOLE` program, usually with `$SCREENHIDE`. It prints its results on the console after `_DEST _CONSOLE`.
   - The metacommands are written in the case, not added by the scripts, so a case can also test a shown window.
2. **Blessing.**
   - `scripts/bless.sh` runs a window case's qb64pe build as `xvfb-run -a -s "-screen 0 1280x1024x24" timeout LIMIT EXE`.
   - The time limit applies to the program inside xvfb-run, so xvfb-run still stops its X server. An outer limit 30 s longer is the backstop.
   - Everything else is unchanged: stdin from `/dev/null`, compiles under the qb64pe install lock, a fresh run directory, and failure on `Continue?`, `y/n` or an `xvfb-run: error` line.
   - Where `xvfb-run` (`QBOOSTER_XVFB_RUN`) is not on PATH, bless.sh refuses before compiling anything. It exits with status 2 and prints the `scripts/dev.sh scripts/bless.sh ...` command to run instead.
   - `--check` and the changed-only selection (ADR-1113) treat window cases like any other case. The oracle workflow therefore covers them with no change: it already runs in the dev image.
3. **Running through qbooster.**
   - `scripts/conformance.sh` runs a window case like any case, on the headless backend, with `DISPLAY` removed from its environment. This happens on every CI job, the portability jobs included.
4. **Compiler and runtime support (the minimal part of #46).**
   - `$CONSOLE` marks the program as windowed. It now starts with `_DEST` and `_SOURCE` on page 0, through `qbrt_gfx_startup()`, which the generated code calls first. `$SCREENHIDE` is recorded the same way.
   - `SCREEN handle` ports the custom-screen path of `qbg_screen`:
     - SCREEN 0 pages 1-7 are freed, then page 0.
     - A previous image screen is kept as an ordinary image.
     - The image becomes the display page, `_DEST` and `_SOURCE`.
   - `SCREEN` with a mode number fails fast (ADR-0016).
   - The `_DISPLAY` statement does nothing under `$SCREENHIDE`. Otherwise it turns automatic display off and hands a 32-bit display page to `qbrt_plat_present_frame`.
   - Also ported: the `_AUTODISPLAY` statement and function, and the `_DISPLAY` function. Before this change, the `_DISPLAY` function compiled as an implicit variable.
5. **Pending cases.** Window cases that need forms the runtime does not have yet are blessed into `conformance/pending/` without drivers, because the runtime has no API for these forms yet. They graduate when #46 implements the forms:
   - `_FULLSCREEN`;
   - `_EXIT`;
   - `_MOUSEINPUT`, `_MOUSEX` and `_MOUSEY`.

## Consequences

- Blessing or checking a window case needs the dev container, or a host with Xvfb. Every other case can still be blessed natively.
- Window cases that pass through qbooster prove the headless behaviour on every platform, without an X server.
- The headless answers for `_FULLSCREEN`, `_EXIT` and the mouse are now fixed by qb64pe output. `$SCREENHIDE` changes the mouse answer, so each of these cases has a hidden and a shown variant.
- Other `SCREEN` arguments, the visual and active pages, and PRINT to a 32-bit screen still fail fast or are rejected at compile time.
- What qb64pe shows in its window is not compared. Pixels are compared through POINT, `_SAVEIMAGE` and, later, SSS's goldens (#49).

## Evidence

All results below were measured in the dev image (`localhost/qbooster-dev:14c53a175a947229`, qb64pe 4.5.0, Xvfb from Ubuntu 24.04).

- **Cases:**
  - Window cases: `conformance/win_minimal.bas`, `win_end.bas`, `win_end_implicit.bas`, `win_screen_handles.bas`, `win_autodisplay.bas`, `win_autodisplay_hidden.bas` and `win_display_saveimage.bas`.
  - `display_console.bas`: `_DISPLAY` in a `$CONSOLE:ONLY` program.
  - Pending window cases: `conformance/pending/win_fullscreen.bas`, `win_fullscreen_shown.bas`, `win_exit_mouse.bas` and `win_exit_mouse_shown.bas`.
  - Failfast: `conformance/failfast/screen_mode.bas`.
  - Script tests: `scripts/bless-test.sh` checks the refusal and the xvfb-run command line with a stand-in xvfb-run.
- **Determinism:** after blessing, `scripts/dev.sh scripts/bless.sh --check` of every window case (and `--check --pending` of the pending ones) was run five times in a row. Every run reported `same` for every case.
- **Source:** `sub__display`, `func__fullscreen`/`sub__fullscreen` and the custom-screen path of `qbg_screen` in `internal/c/libqb.cpp`, and the default handle of `sub__saveimage` in `internal/c/parts/video/image/image.cpp`.
