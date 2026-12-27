# ADR-1511: A browser page tells its program that it is hidden with the file /tmp/qbrt_hidden

- **Status:** Accepted
- **Date:** 2026-12-23
- **Related:** #511 (this decision), #40 (M5); ADR-1062, ADR-1066, ADR-1067

## Context

A phone's browser hides a tab when the person switches to another tab or app, and may freeze or discard it soon after. The last point at which a page reliably runs code is the change to hidden (MDN, `visibilitychange`: "Transitioning to `hidden` is the last event that's reliably observable by the page"; Chrome's Page Lifecycle article: the terminated state "cannot be reliably detected in many cases (especially on mobile)"). A program that holds data in memory (SSS's telemetry CSV, ADR-1067) has to write it then.

A program has no event queue for this, and SSS has to compile unchanged under stock qb64pe, so the signal cannot be a new statement or function. It is a file the program already knows how to look for.

## Facts established

- **The path.** `/tmp` is an in-memory (MEMFS) directory of the page's file system, outside the kept directories; the page makes it if it is missing (`FS.mkdirTree`), so the path does not depend on Emscripten's default directories. It is visible to QB's file statements through the same platform calls as any path. It is never one of the kept directories of ADR-1067 (`/home/web_user` and each `--persist DIR`), so a file in it is never written to IndexedDB. A build that makes `/tmp` a kept directory (`web-build.sh --persist /tmp`) would have the file written back; it is not a use this ADR supports. `scripts/web-test.sh` checks that the program sees the file with `_FILEEXISTS`.
- **No animation frames while hidden.** MDN, `requestAnimationFrame`: its calls "are paused in most browsers when running in background tabs or hidden iframes". The HTML standard's text for running animation frame callbacks says nothing of hidden documents (it was read for this decision), so the pause is the browsers' and not the standard's.
- **Timers are throttled while hidden.** The HTML standard lets a user agent wait a further implementation-defined time before a timer's task ("This is intended to allow user agents to pad timeouts as needed to optimize the power usage of the device"). Chrome (Chrome 88 timer throttling article) checks the timers of a hidden page once a second; after the page has been hidden for 5 minutes and is otherwise idle (a chain count of 5 or more, silent for 30 seconds), once a minute. The article is silent on `MessageChannel`.
- **A frozen page does not run.** Chrome's Page Lifecycle article: a frozen page's timers and fetch callbacks do not run, and it says no time between hidden and frozen. Safari does not support the Page Lifecycle API; the time iOS gives a page after `pagehide` is not documented in the sources read, and is not assumed here.

## Decision

1. **The signal.** While the page is hidden, the empty file `/tmp/qbrt_hidden` exists in the program's file system. It is made at `visibilitychange` when `document.visibilityState` is `hidden`, and at `pagehide`; it is removed at `visibilitychange` when the state is visible and at `pageshow`. If the page is hidden when the program starts, the file exists from the start. The two events are redundant on purpose: a handler that sees the state it already set does nothing. A program polls `_FILEEXISTS("/tmp/qbrt_hidden")`; natively, and under stock qb64pe, the file does not exist, so the same code runs and never takes the branch.
2. **The program keeps being stepped.** The host loop waits for each frame with `requestAnimationFrame`. While the page is hidden it waits with a 16 ms `setTimeout` instead, and a wait for an animation frame already pending at the change ends at once; when the page is visible again, animation frames resume. Waits (`_DELAY`, `_LIMIT`, `SLEEP`) were timers before and stay so; poll yields stay messages to the page itself.
3. **What the program can rely on.** The file's existence is the state of the page as the events reported it. It does not promise how much stepping a hidden page gets: at least the throttled timer rate (about one step a second in a hidden Chrome tab) until the browser freezes the page, after which none. A program writes what it must keep as soon as it sees the file, within one step, and does not count on a second.
4. **Not a persistence guarantee.** Files a program writes to a kept directory (ADR-1067) are written to IndexedDB after the step, which is asynchronous and may not finish before the page is frozen or closed; the page does not wait for it (`pagehide` has no synchronous way to wait for IndexedDB). Writing sooner and in smaller pieces is the program's means of losing less.
5. **Tests.** `runtime/tests/browser/page_hidden.bas` waits for an animation frame at each `_DISPLAY` and prints what it sees of the file. `scripts/web-test.sh` (the `hidden` check of `web-test.mjs`, JSPI and Asyncify, for both a `visibilitychange` and a `pagehide`/`pageshow` pair) requires: the file absent at the start; present after the hiding, in the page's file system and as the program sees it; the program steps on while no animation frame is given; absent after the showing; the output equal to `page_hidden.txt`.

## Consequences

- The emulation of hiding in the test is the page's own events and `visibilityState`, with animation frames held while hidden; see Evidence for why a real hidden tab is not used.
- A program that deletes the file itself while the page is hidden does not get it back until the next change.
- No conformance case: the file does not exist natively, which is what a case would bless.

## Evidence

- `QBOOSTER_DEV_TARGET=emscripten scripts/dev.sh scripts/web-test.sh` (Chrome for Testing 159.0.8154.107, Emscripten 7.0.5): `page_hidden` passes for `visibility` and `pagehide`, with JSPI and with Asyncify. With the hidden branch of the frame wait disabled (a mutation, not committed), both `visibility` runs fail with "timed out waiting for the program to step while hidden" and the `pagehide` runs, whose emulated page keeps its animation frames, pass: the test sees the timer path.
- A real tab cannot be hidden in the test's headless shell: with two tabs open, `Page.bringToFront` on each left both at `visibilityState` `visible` with no `visibilitychange`, and `Page.setWebLifecycleState` `frozen` did not stop the page's animation frames or timers (counters kept rising over 500 ms). The test therefore dispatches the events itself and holds animation frames while "hidden" (`HIDDEN_HOOK` in `scripts/web-test.mjs`). That the real browsers fire these events and pause animation frames is taken from the sources above, not tested here.
- The program's view of `/tmp` and the file: `page_hidden.bas` prints `start: none`, `hidden`, `stepping while hidden` and `visible` from `_FILEEXISTS("/tmp/qbrt_hidden")` in the page, and the test reads the same path from the page's Emscripten file system.
- Sources: MDN `Window.requestAnimationFrame` and `Document: visibilitychange event`; Chrome for Developers "Heavy throttling of chained JS timers beginning in Chrome 88" and "Page Lifecycle API"; the HTML standard's timer initialisation steps and animation frame callbacks; all read on 2026-12-23. Not found in them: how long iOS Safari runs a page after `pagehide`.
