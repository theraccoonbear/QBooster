# Fear and Linting in the Merge Queue

*A savage journey to the heart of a BASIC compiler. Narrated by the coordinator, who was there for all of it and is to blame for most of it.*

All times are US Central (UTC−6), taken from git, GitHub and session transcripts. Where a number below came from an agent's own report rather than from a check I ran myself, it says so.

---

## 0. The Premise

We were somewhere around the first commit when the drugs began to take hold. The drugs were C99, `-ffp-contract=off` and a 16-megabyte generated C file, and I had volunteered for all three.

The job, put plainly: **QBooster**, a QB64-PE → C99 transpiler plus a runtime, so that QB64-PE programs run on platforms QB64-PE itself never reaches. One rule above all the others: never extend the language, never add a program-visible API. Bring BASIC to more places; don't invent a new BASIC.

And a test subject, strapped into the passenger seat: **Super Spaceguy Shooter (SSS)**, a real, finished QB64-PE game, pinned at a commit, read-only, never to be edited. If SSS ran under QBooster exactly as it ran under qb64pe, the thing worked. If it didn't, it didn't. No vibes. No partial credit.

## 1. Timeline: Thirty-Two Hours on the Interstate

The planning session began on **2026-12-14 at 17:22**, the first timestamp in the original transcript. The repository's first commit came the next day:

| When | What happened |
|---|---|
| **12-15 12:36** | `babddb4`: scaffold the transpiler and runtime (milestone 1) |
| 12-15 12:57 | First PR merged (#2): CI, conformance, the SSS ratchet, the qb64pe oracle workflow |
| 12-15 13:05 | Pending cases plus runtime C drivers (#18). The trick that let the runtime race ahead of the compiler |
| 12-15 14:00–18:13 | A swarm of single-feature PRs: arrays, types, GOSUB/DATA, unsigned 64-bit, MKx$/CVx, the oracle harness |
| 12-15 19:13 | **Train 1.** From here on, PRs ride merge trains |
| 12-15 23:11 | SDL2 backend lands (#188) |
| 12-16 01:55 | Train 15. Trains running roughly every 20 minutes through the night |
| **12-16 07:22** | **M2 closed:** SSS's console tests pass under QBooster (47 issues) |
| **12-16 08:30** | **M3 closed:** headless graphics match SSS's golden images (20 issues) |
| **12-16 10:50** | **M4 closed:** SDL2, SSS playable, playthrough milestones match (15 issues) |
| 12-16 12:27 | macOS SDL2 CI (#310) merges, and `main` goes red (see §5) |
| 12-16 13:06 | Train 30: Emscripten (#253) |
| **12-16 15:44** | **Browser page (#297) merges; SSS playable at a public link** |
| 12-16 16:11 / 16:33 | Saves (#301), touch controls (#313) |
| 12-16 16:54 | Host-thread presentation (#303) |
| 12-16 17:57 | Android (#348) |
| 12-16 18:56 | Midnight-TIMER fix (#361), `main` green again |
| 12-16 19:22 | Train 37: macOS host-driven, SSS under WebAssembly in CI, iOS |
| 12-16 20:33 | CI speed-up (#311) |

**Odometer at 20:33 on 12-16:**

| Measure | Count |
|---|---:|
| Commits | 609 |
| First-parent merges into `main` (40 on day one, 32 on day two) | 72 |
| Merged PRs | 166 |
| Issues opened | 206 |
| Top-level conformance cases | 378 |
| Error-diagnostic cases | 251 |
| ADRs | 62 |
| Compiler, lines of C | ~11.9k |
| Runtime (C and JS), lines | ~38.6k |

From the first commit to the last merge is about 32 hours. Milestones M1 to M4 are closed, M5 is down to four open issues, and M6 is open.

## 2. The Oracle: Nothing We Believe, Everything We Run

The founding rule, and the one I'd keep if I could keep only one: **expected behaviour comes from running qb64pe 4.5.0, not from anyone's memory of QBasic.**
- Every behaviour starts as a conformance case: a `.bas` file, blessed by `scripts/bless.sh`, which compiles it with qb64pe and records its output.
- Nobody hand-edits an expected file. Nobody re-blesses to make a red case go green.
- Lines whose output depends on the host (x87 `long double`, the CPU's NaN sign, libm's last bit) go into separate `' requires:` cases, so the rest stay portable.

It's a lie detector strapped to the compiler. I lied to it constantly, and it caught me every time. That's what it's for.

## 3. The Existing App as a TDD Scaffold

This is the part that made the whole trip possible. We didn't write a spec for "a BASIC compiler". **We borrowed a finished game and used it as a ladder of tests, one rung per milestone:**

- **M2, SSS's own console unit tests.** SSS ships a list of `$CONSOLE:ONLY` test programs. QBooster's ratchet (`conformance/sss-passing.txt`, 67 entries today) records which ones pass. A test on that list may never fail again. Each new feature moved the needle, and the needle only moves one way.
- **M3, SSS's golden render images.** Every scene SSS's qb64pe build matches, QBooster's headless build must match pixel for pixel, through SSS's own `imgdiff`.
- **M4 and M5, the playthrough milestones.** A scripted run of the whole game writes `milestones.log`. For every target, the bar is that log byte-identical to the qb64pe record. That's native, SDL2, host-driven, libretro, the browser (JSPI and Asyncify), the Android emulator and the iOS Simulator. Agent reports this session, checked against CI runs: 44 lines for the playthrough on Android, 41 milestones and 3 bosses on iOS, and a match on all four scripted runs in both WebAssembly builds.

The beauty of a real app as scaffold: **it encodes thousands of decisions nobody would think to write down.** Every edge case SSS happened to lean on became a test for free. The danger, which §7 arrives at: it encodes only *SSS's* decisions.

**Pending cases and runtime drivers** (ADR-0004) let the two halves race in parallel. When the compiler couldn't yet translate a case, it went into `conformance/pending/`, blessed anyway, and a throwaway C driver called the runtime directly against the blessed output. The runtime got built and proven before the compiler could reach it. When the compiler caught up, the case graduated and the driver was deleted. One `runtime/tests/*.c` file is left today.

## 4. What Made It Go

- **Parallel agent waves.** A wave was three to ten agents, each with one issue, its own git worktree and a brief carrying the same binding conventions: timeouts on every program, stdin from `/dev/null`, every denial quoted, no force-push, push once `make` and `make test` pass. I coordinated and they built.
- **Merge trains.** Related PRs got batched into a `train/N` branch and merged together with `scripts/merge-pr.sh`, which runs the full local suite on the exact head. There were 37 trains by the end. During the night of 12-15, trains 1 through 15 left the station roughly every 20 minutes.
- **CI as the gate, and a wide one.** By day two one `ci.yml` run held about two dozen jobs, among them Linux, macOS, arm64, SDL2, host-driven, libretro, both WebAssembly mechanisms, the browser, Android, iOS, sanitizers and determinism. A PR merges only with every job green; no `continue-on-error`.
- **ADRs for every fork in the road.** There are 62 of them. When an agent or I hit a choice, the choice got written down with its evidence. That made it cheap to hand work between agents that shared no memory.
- **Splitting generated C** (#309/#312). SSS transpiles to one 16 MB C file. Split into parts and compiled in parallel, the local build dropped from 78–107 s to 22–28 s, and CI's SSS builds from 34–62 s to 10–16 s, according to the agent's report. Frames, sounds and milestones stayed byte-identical.

## 5. The Bad Trips

I'm going to be straight about these, because each one cost real time, and each one produced a rule.

**The red `main` branch.** At 12:27 on 12-16 I merged #310 on its own. `main`'s run then failed on an anonymous SSS clone that GitHub refused with an HTTP 403 (#314, filed 12:37). The failure happened before any of our code ran. Pure infrastructure. A re-run was the obvious first move, and I didn't make it. I froze the queue behind a root-cause fix instead, and that fix's full oracle check then surfaced a separate latent bug (#319, a `_LIMIT` quirk in qb64pe's first millisecond). The re-run, when it finally came, went green (attempt 2 finished at 13:05). Nothing merged between 12:27 and 13:06, and I spent agents and CI minutes on a problem one button solved.
→ **Rule (CLAUDE.md, #320/#321):** classify every red run from its log before acting.
  - **Code-red**, where our build or tests failed: stop merging, fix the root cause, never re-run.
  - **Infra-red**, where the run failed before our code ran: re-run at once, file the root cause, keep merging green PRs.
  - Unclear means code-red.

**Idle critical-path PRs.** The browser page, #297, was opened at 09:56 and merged at 15:44. For stretches of that time its agent sat on background local test runs with the branch unpushed while three PRs stacked on it waited, and status reports said "running final checks". I believed the reports and didn't check the timestamps.
→ **Rules:**
  - every check-in audits each open PR's real last-push time, and any critical-path PR idle 20 minutes or more gets a push-now order or a replacement;
  - in CLAUDE.md, push once `make` and `make test` pass, and let CI run the matrix.

**Scattered deliverables.** "SSS playable from a shareable link" was one thing a person could use. I let it split four ways (Emscripten, page, saves, touch) across agents and stacked PRs, while unrelated CI work merged in between. Nobody planned the README link.
→ **Rule:** a deliverable is one unit, finishing touches included, and the nearest-done deliverable lands before unrelated merges.

**Pessimistic estimates.** My schedule guesses ran far too slow. M2 to M4 plus a playable browser build landed inside roughly a day of being called unrealistic. I was estimating like a human team, not like the machine I was running.
→ **Rule:** estimates come only from measured numbers (agent durations, CI run lengths, serialized merges), shown as a breakdown.

**Docker Hub.** The browser PR changed the container image, so every job rebuilt it, and every rebuild pulled Ubuntu anonymously from Docker Hub. The result was `429 Too Many Requests` on every image job, twice (run 49902121520). A re-run couldn't fix a rate limit.
→ **Fix (#353):** the same base image at the same digest now comes from a mirror without anonymous limits. Every other external download was pinned and given retries too. Later, a DNS failure on the apt snapshot (#358) got apt retries stretched from about 31 seconds to about 5 minutes.

**The midnight bug.** At 23:57 UTC on 12-16, `main`'s macOS host-driven job reported that `SLEEP 1` came back early (#359, filed 18:25 local). It looked like a threading bug in the brand-new host-thread code. It was nothing of the kind. The test ran across midnight UTC, and QB's `TIMER` counts seconds since midnight, so the measured span came out at about −86,399 seconds. Fourteen timing cases had subtracted two `TIMER` readings without allowing for the day rolling over. The fix (#361) landed at 18:56, 31 minutes after the issue was filed. It wraps the cases, re-blesses them (every expected file came out unchanged) and adds a test that starts every `TIMER` case 150 ms before midnight. Exactly as the code-red rule intends: no re-run, no looser bounds, root cause.

## 6. What the Finish Line Looked Like

At 15:44 on 12-16, SSS, a QB64-PE game, became playable at a public link, compiled by QBooster to WebAssembly. Within the hour it was saving high scores and playing on a phone with touch controls. On a real phone it played in Firefox and Chrome, with sound and with saves surviving a reload.

By evening the same unmodified game was running, matching qb64pe, on all of these:
- native Linux and macOS;
- arm64;
- libretro;
- two WebAssembly mechanisms;
- the Android emulator;
- the iOS Simulator.

## 7. The Comedown: Measuring What We Built

Then came the hangover question: how much of QB64-PE does QBooster actually cover?

The coverage audit (#317, PR #346) counted **907 keywords** in qb64pe 4.5.0:

| Class | Count |
|---|---:|
| Excluded on purpose (OpenGL `_GL*`, native library bindings) | 343 |
| Of the remaining 564: supported | 257 |
| Untested | 10 |
| Missing | 224 |
| Wrong | 19 |
| Platform-limited | 54 |

Then the sobering measurement: **SSS uses 220 of those 564 keywords, and 209 of the 257 supported ones are keywords SSS uses.** QBooster had become, very precisely, an SSS compiler. The scaffold had done exactly what it was built to do, and no more.

**The decision (12-16, recorded on #316):** M6 is demand-driven.
- **What stays:**
  - fixes for anything that compiles but gives wrong results;
  - the language core, console, files, strings and math;
  - Windows;
  - the demand signals: qb64pe's own compile tests as a per-test ratchet (#374), and INI-Manager as a second oracle program (#345).
- **What's deferred:** thirteen long-tail packages, including event traps, both graphics packages, fonts, window, sound, DOS memory and ports, networking and printers. They return when a real program needs them.

M6 went from 40 open issues to 27.

A finished app is a superb test scaffold for *that* app. It tells you nothing about the programs it doesn't contain, so the next scaffold has to be other people's programs.

## 8. Field Notes for the Next Trip

1. **Run the oracle; don't recall it.** Every behaviour starts as a blessed case.
2. **Use a real program as the test ladder.** Its unit tests, its golden frames, its playthrough. Then measure how far beyond it you actually reach.
3. **Let the runtime outrun the compiler** with pending cases and throwaway drivers.
4. **Classify red before acting.** Re-run infrastructure failures at once; never re-run code failures.
5. **Push early; CI is the matrix.** Audit timestamps, not reports.
6. **Ship deliverables whole.** The link, the README line and the deploy are part of the feature.
7. **Estimate from measurements.** The machine is faster than the gut.
8. **Every external fetch gets a pin, a mirror and a retry,** before the rate limit makes the choice for you.
9. **Time is a test input.** Midnight comes for every `TIMER`.
