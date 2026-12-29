# ADR-1803: The three slowest CI jobs run in two parts each

- **Status:** Accepted
- **Date:** 2026-12-29
- **Related:** #803 (this decision), #802; ADR-1307 (parallel jobs; its #452 addendum is reversed in one point), ADR-1355 (`make test PART=`), ADR-1344, ADR-1431

## Context

Job times of the last eight green `ci` runs up to 52433324687, median / maximum in minutes:

| job | time | what it ran one after the other (median) |
|---|---|---|
| `wiiu-newlib` | 27.5 / 35.6 | `make test` 478 s, `sss-render` 769 s, `sss-playthrough` 329 s |
| `windows (cases)` | 24.3 / 30.8 | `make test` 987 s, the cases host-driven 379 s |
| `sdl2-macos (straight)` | 22.6 / 25.3 | `make test` on SDL2 611 s, the SSS steps about 170 s, the headless `make test` 466 s |
| `ios` | 15.7 / 16.6 | |
| `web` | 14.9 / 17.1 | |
| `wasm (jspi, cases)` | 14.0 / 14.3 | |
| `android` | 13.9 / 17.2 | |

## Decision

1. **`windows`:** part `cases` runs the conformance cases straight and host-driven, the new part `scripts` the script tests, the split run (`make test PART="scripts split"`), `rt-test` and `libretro-test`.
2. **`wiiu-newlib`:** part `cases` runs `make test` and SSS's playthrough, part `render` SSS's render scenes. Both build SSS's game, about 30 s.
3. **`macos`:** the headless `make`, `make test` and `libretro-test` leave `sdl2-macos (straight)` for a job of their own. This takes back the first point of ADR-1307's addendum for #452. That was decided when every push to `main` held macOS runners too; since ADR-1802 it does so only once a day. A run asks for five macOS jobs at most, the account's limit, and one of them (`http-macos`) takes about a minute.
4. **`web`, `android`, `ios` and `wasm` stay as they are.** They are below 20 minutes, and a part more costs each of them its own setup (the image, the build and for `android` and `ios` the emulator, 2 to 5 minutes).

No command, platform or suite is dropped or moved to another schedule.

## Consequences

- Three more jobs per run, each with a checkout, the tools and a build of its own.
- A failure in `make test` no longer keeps the host-driven cases, `rt-test` or `libretro-test` on Windows from running, where they are now in another part.

## Evidence

Two runs of 2026-12-29 with the same conformance cases: 52454540960 (#806, jobs as before) and 52455950217 (this change).

| | before | after |
|---|---|---|
| Longest jobs, minutes | `windows (cases)` 31.0, `wiiu-newlib` 27.5, `sdl2-macos (straight)` 26.9 | `ios` 18.4, `wiiu-newlib (render)` 17.9, `windows (cases)` 17.6 |
| The other parts | | `wiiu-newlib (cases)` 14.7, `windows (scripts)` 14.3, `sdl2-macos (straight)` 12.7, `macos` 9.6 |
| Job minutes, all jobs | 399 | 419 |
| Jobs | 62 | 65 |
| Wall time, with the wait for runners | 37.3 | 45.5 |

- **The wall time of these two runs shows the queue, not the jobs:** other runs held the runners, and the first jobs of the second run waited 21 minutes. With free runners the longest chain is `sss-http` and then `ios`, about 21 minutes, against 31 before. #812 has the figures of a later run in which the wait for runners added 2.4 minutes.
- **Same coverage.** Every command of the three jobs runs as often as before; the builds and `sss-game` run once more in the new parts. The results agree, count for count: on Windows 1811 cases straight, 1811 host-driven, 1269 split; on the Wii U 1816 and 1271, 44 of 46 render scenes, 4 scripted runs; on macOS headless 1821 and 1272.

## Addendum (#872): `web` in two parts, `wiiu-newlib` in four

Seconds in the runs 52570412293 and 52588570614:

| Job | Step | |
|---|---|---|
| `web` | image and builds | 74, 74 |
| | `web-test`, 162 checks | 1078, 1004 |
| `wiiu-newlib (cases)` | conformance and split cases | 606, 441 |
| | `sss-playthrough` | 390, 252 |
| `wiiu-newlib (render)` | `sss-render`, 46 scenes | 713, 1012 |

1. **`web` has a part for each build of the page**, `jspi` and `asyncify` (`web-test.sh --wasm`). Both build every page, since a page has both builds. The two checks that are for Asyncify alone go with that part. The log says what the builds and the checks took.
2. **`wiiu-newlib` has `cases`, `playthrough`, `render-1` and `render-2`.** The scenes are dealt out in turn (`sss-render.sh --part K/N`). A scene of the ratchet that SSS no longer has stops a part, as it failed the whole run before.
3. **The scenes that take longest start first**, on every target: `slingshot2*`, then by the last frame that is compared. In byte order the five `slingshot2` scenes, of which three have taken more than 300 s each on a loaded runner (#540), started after 30 others. The log has the seconds of each scene, which it did not have before.
4. **`scripts/ci-parts-test.sh` checks that the parts together are everything**: each scene in one part and one only, and a step for each part.

Measured in run 52619191999, against the means of the three runs before (52541180109, 52570412293, 52588570614):

| Before, minutes | Parts, minutes |
|---|---|
| `web` 18.1 | `jspi` 15.5 (builds 512 s, checks 350 s), `asyncify` 13.3 (358 s, 283 s) |
| `wiiu-newlib (cases)` 14.4 | `cases` 12.4, `playthrough` 5.0 |
| `wiiu-newlib (render)` 14.5 | `render-1` 6.2, `render-2` 10.0 |

The parts add up to what ran before: 80 and 82 checks of `web-test`, 23 and 23 scenes with 91 and 68 frames, 4 scripted runs. `web` stays over 12 minutes in both parts: more than half of each is building the pages, one after the other, which both parts have to do. The slowest scenes were `slingshot2_lead` 280 s, `dishes` 243 s and `cantina_shift` 200 s.

The names of the jobs stay, so the gate, `ci-short.tsv` and `merge-pr.sh` need no new entry. The code for the scenes is built with `-O2` already; options of qemu were not tried.
