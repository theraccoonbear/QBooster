# ADR-1049: SSS's game runs through SSS's own runners, checked against SSS's goldens and records from the qb64pe build

- **Status:** Accepted
- **Date:** 2026-12-16
- **Related:** #48, #49, #52, #38, #39; ADR-0003, ADR-0015, ADR-1036, ADR-1053, ADR-1083

## Context

M3 and M4 are measured with SSS's game (`sss.bas`) itself: its render suite (`tests/render/`: 26 scenes, 53 golden screenshots) and its scripted runs (`tests/playthrough/run.sh`, `tests/tutorial/run.sh` in the cases `full`, `waiver` and `gated`). These runners were written for the qb64pe build:

- `tests/render/run.sh` builds `builds/sss` and `builds/imgdiff` with `tools/buildqb` (qb64pe), runs every scene under `xvfb-run`, writes `tests/render/out/` inside the checkout and compares with `builds/imgdiff` (`tools/imgdiff.bas`). A failing gameplay scene does not fail SSS's run (`GAMEPLAY_GATING=0`), because SSS re-blesses gameplay goldens freely before v0.1.
- The playthrough and tutorial runners take the binary from `SSS_BIN` and a launch folder from `PLAYTHROUGH_OUT` / `TUTORIAL_OUT`, and start the game under `xvfb-run` when `DISPLAY` is unset.
- `tools/buildqb` runs `tools/make-version.sh`, which writes `src/sys/version.bas` (the version names the checkout's commit), and creates an empty `assets/.env`; both inside the checkout, which is read-only for this project.

`tools/imgdiff.bas` uses `_COMMANDCOUNT`, which qbooster did not have.

First measurements, SSS at `sss.ref` (f360ad9), with #46, #169, #170 and #172 on `main`: the qbooster build passes 26 of 26 scenes (53 of 53 frames), `--version` and `--help` print what the qb64pe build prints, and all four scripted runs pass with `milestones.log` byte-identical to the qb64pe build's, natively (Fedora, glibc 2.43) and in the dev container. The qb64pe 4.5.0 build, in the dev container under Xvfb, also passes all 26 scenes.

## Decision

- **Launch trees, SSS unchanged.** `scripts/sss-game.sh` (`make sss-game`) builds `sss.bas` and `tools/imgdiff.bas` from `build/sss-game/root/`, a tree of symlinks to the SSS root in which `src/`, `src/sys/` and `assets/` are real directories: SSS's own `tools/make-version.sh` runs there with `GIT_DIR`/`GIT_WORK_TREE` naming the checkout, so it writes `version.bas` into the tree with the checkout's commit, and `assets/.env` is an empty file of the tree. `tools/bake_speech_dict` is not run (it rewrites the committed `assets/speech_dict.txt`). The qbooster build must compile with no compiler output; `--qb64pe` builds the same way as `tools/buildqb` (`qb64pe -w -x`, `tools/curl-link-stub`'s linker flag), linking `<install>/assets` to the tree as ADR-1053 does.
- **SSS's runners do the running and comparing.** `scripts/sss-render.sh` (`make sss-render`) runs `tests/render/run.sh --no-build SCENE` for each scene, in parallel, each from a launch tree of its own (`build/sss-render/<builder>/tree/SCENE`: links to the SSS root, to `run.sh`, `scenes/` and `golden/`, and `builds/` linking the prebuilt executables), so the directives, masks, tolerance 0 and imgdiff invocation are SSS's own and `out/` stays under `build/`. `scripts/sss-playthrough.sh` (`make sss-playthrough`) runs the playthrough runner and the three tutorial cases at the same time, from the checkout, with `SSS_BIN` and the launch folders under `build/`.
- **Stand-ins, not edits.** `scripts/sss-shims/` holds `xvfb-run`, which drops its options and runs the command (the headless backend opens no window), and `buildqb`, which only checks that the prebuilt executable is in `builds/`. For the qbooster build the harness puts `scripts/sss-shims/` first on `PATH` and unsets `DISPLAY`, so the runners take their `xvfb-run` path and the result does not depend on the host having an X server. The qb64pe build runs under the real `xvfb-run`, as in SSS's CI.
- **Records from the qb64pe build.** `scripts/sss-game-oracle.sh --bless`, in the dev container, writes `conformance/sss-game/`: `cli.txt` (`--version`, `--help`), `imgdiff.txt` (the qb64pe-built imgdiff's exit status, output and diff-image SHA-256 on 17 fixed pairs of goldens, `scripts/sss-imgdiff-check.sh`), `render-baseline.txt` (each scene's verdict for the qb64pe build) and `milestones/CASE.log`. Nothing else writes them; `--check` (the `oracle` workflow's `sss-game-check` job) re-runs the qb64pe side and compares. A move of `sss.ref` needs a re-bless.
- **What gates.** `make sss-game` fails when `--version`/`--help` differ from `cli.txt`. `make sss-render` fails when the qbooster-built imgdiff disagrees with `imgdiff.txt` (so its verdicts can be trusted) or when a scene listed in `conformance/sss-render-passing.txt` does not match all its goldens; unlike SSS's runner, gameplay scenes gate like ui scenes, since the baseline shows the qb64pe build matches them at `sss.ref`. `make sss-playthrough` fails when a runner fails or a `milestones.log` (frame numbers and NARR lines included) is not byte-identical to the qb64pe build's.
- **CI.** One `sss-game` job in `ci.yml`, in the dev image, parallel to the other jobs and under "All checks pass": build, fetch SSS, `make sss-game`, `make sss-render`, `make sss-playthrough`; on failure it uploads the screenshots, diff images, runner logs, `milestones.log`, `game.out` and telemetry CSVs. The portability jobs (macOS arm64, Linux arm64) run the same three targets natively after `make test`; macOS gets bash from Homebrew, since SSS's runners need bash 4 (`mapfile`, associative arrays). The `sss-game-sdl2` job runs the same three targets with `BACKEND=sdl2` under SDL's dummy drivers and must give the same results (ADR-1054). The `wasm-sss` job runs them with `TARGET=wasm`, the game built with emcc and run under node, with JSPI and with Asyncify (ADR-1065, #299).
- `tests/playthrough/determinism.sh` is not run: its `--realtime` half takes the playthrough's length in real time (about four minutes) and belongs with frame pacing (#58).

## Consequences

- The render ratchet starts at all 26 scenes; a change that moves one pixel of any scene, or one milestone frame, fails CI with the images or the log diff.
- The harness depends on the runners' output format (`frame N ok:` and `FAIL frame N doesn't match` lines in `run.sh`, the `PASSED`/`FAILED` verdict lines); a change to them at a new `sss.ref` shows up as `error` results and is handled with the pin move.
- The game checks run on every CI host, not only x86-64 Linux. The game's renderer, particles and synth call the host libm (`SIN`, `COS`, `SQR`, `EXP`) and the records come from x86-64 glibc (the spec, ADR-1036), but on macOS arm64 (Apple libm, clang) and Linux arm64 every scene, imgdiff pair, `--version`/`--help` and milestone log matched. If a later change makes one host differ, the cause is shown before the check is narrowed to x86-64 (ADR-1036); ADR-1065 makes this the rule: SSS's gameplay must be identical on every target, with the host libm.
- Time (CI, first green run): `sss-game` job 1m35s in all (build of `sss.bas` about 60 s, 26 scenes about 10 s, the four runs about 15 s side by side), shorter than the `sss-tests` job it runs beside; the portability jobs grew by about 1.5 min (Linux arm64 2m34s, macOS 3m10s). Natively on the development host: about 50 s of C compile at `-O2`, scenes 12 s at 8 at once, scripted runs 20 s.

## Evidence

- `make sss-game`, `make sss-render`, `make sss-playthrough`, natively, through `scripts/dev.sh` and in CI on Linux x86-64, Linux arm64 and macOS arm64 (PR #183): "sss --version and --help print what the qb64pe build prints"; "scenes passing: 26 of 26; frames matching: 53 of 53"; "imgdiff: the qbooster build agrees with the qb64pe build on 17 image pairs"; each of the four runs PASSED with "milestones.log identical to the qb64pe build's".
- `scripts/dev.sh scripts/sss-game-oracle.sh --bless`: "blessed 7 files from QB64-PE Compiler V4.5.0, SSS f360ad901d9e48bf7ce9fff970c8e4d804f63f9a"; the qb64pe build passes 26 of 26 scenes and the four runs.
- Re-bless for the pin a2c98a7ece2a915e5b71f0ac97e182c029b85830 (the moon slingshot, SSS #528; #482), in the container: "blessed 7 files from QB64-PE Compiler V4.5.0, SSS a2c98a7ece2a915e5b71f0ac97e182c029b85830"; the qb64pe build passes 35 of 35 scenes (120 of 120 frames) and the four runs. The qbooster build passes 34 of 35 scenes: frame 130 of `slingshot2` differs from its golden in one pixel by 1 in one channel (x 120 to 129, y 113 to 119), where the qb64pe build matches.
- Re-bless for the pin b71bee6d18d5ea8ce7d068f8391f42c8cec454c7 (per-row session ids, system and frame-time telemetry, the Worker CORS allow-list; #490), in the container: "blessed 7 files from QB64-PE Compiler V4.5.0, SSS b71bee6d18d5ea8ce7d068f8391f42c8cec454c7"; the qb64pe build passes 35 of 35 scenes (120 of 120 frames) and the four runs.
- Re-bless for the pin 738a21ae85212c89018edaf403b57894fc546823 (telemetry reads the platform from the embedded `BUILD_*` lines; #494), in the container: "blessed 7 files from QB64-PE Compiler V4.5.0, SSS 738a21ae85212c89018edaf403b57894fc546823"; only the SHA lines and the version text (`0.1.0-dev+738a21a`) changed.
- A copy of the SSS checkout with `title-100.png` replaced by `title-160.png`: `scripts/sss-render.sh` reports `title` failing, keeps `diff-100.png` and exits 1.
- `conformance/commandcount.bas` (`_COMMANDCOUNT`, libqb `func__commandcount`).

## Addendum: the game's compile through a cache (ADR-1307)

With `QBOOSTER_CC_CACHE` set, `scripts/cc-program.sh` (through which `scripts/sss-game.sh` compiles) compiles each part through `scripts/cc-cached.sh`. In CI an object is reused from a content-addressed cache when the preprocessed translation unit, the command line and the toolchain are unchanged; the render scenes and the playthrough always run.

## Addendum: macOS through the SDL2 jobs (ADR-1307, #452)

The portability job no longer runs on macOS. On macOS the three targets run in the two `sdl2-macos` jobs (`BACKEND=sdl2` under SDL's dummy drivers, straight through and host-driven), against the same records and ratchet; Linux arm64 still runs them headless.
