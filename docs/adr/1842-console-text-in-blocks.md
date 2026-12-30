# ADR-1842: The console text of a page is in small blocks, and has an end at the top

- **Status:** Accepted
- **Date:** 2026-12-29
- **Related:** issue #842; amends ADR-1066 and ADR-1830; ADR-1062, ADR-1731

## Context

`page.js` kept the program's console text in one text node and added each line with `data +=`. The browser copied and checked the whole text for every line, and laid all of it out again for every frame. The time grew with the square of the number of lines: 10,000 lines took 1.1 s, 20,000 3.7 s, 40,000 15 s. After 20,000 lines, 95 more that came slowly cost 7.9 s of layout.

A program that prints without end is a common mistake. Its text had no limit, neither in the page nor in `qbrtPage.output`. With `PRINT x;` in a loop the text did not even reach the page: Emscripten's terminal keeps a line, a byte per array element, until its end.

## Decision

1. **Text goes into a small piece at the end**, and a full piece becomes a block (`div`) that is not touched again. A piece is full after about 128 lines, counting 80 characters as a line, or at 8,192 characters. The block then ends at a line end, and a line that the program has not finished stays in the piece: the field for an answer (ADR-1830) stands behind its question. The browser lays out and draws a block as a whole, so the size of a block bounds the work of a frame: with blocks of 65,536 characters Stop took 1.1 s on an emulated phone while a long line was printed, with 8,192 it takes 0.2 s.
2. **The page shows about the last 100,000 lines, and 20,000 on a phone or a tablet** (a coarse pointer), again of 80 characters: of 100,000 lines of 1000 characters some 8,000 stay. Once there is a tenth more, the oldest blocks go, and one line at the top names the number, and says that long lines are fewer. They go many at a time, since everything below them is drawn again. A person who has scrolled up keeps the text in view where it is, until that text itself goes.
3. **A line without an end comes in parts.** `Module.qbrtStart` takes `moreText`, which gets the unfinished line whenever it has 4,096 bytes, up to the last whole UTF-8 character. A line of more than 8,192 characters goes on in the next block. There the text breaks on the screen, and **text selected across that place has a line end there that the program did not print**. In lines up to that length a selection is exactly what was printed.
4. **`qbrtPage.output` stays whole, up to 16 million characters.** After that nothing is kept and reading it throws an error that says so. A check that reads it fails then, and cannot take a part for the whole.
5. `scripts/web-build.sh --watchdog` translates with `qbooster --watchdog`, as the compile-and-run page does. Without it a loop that only prints never lets the page's events in (ADR-1062).

## Consequences

- 100,000 lines take about 0.9 s with either build, and the time grows with the number of lines.
- **Memory.** What the page shows is the larger part: 100,000 short lines take about 300 MB in Chrome. A program that prints short lines for ever levels off, at 870 MB in one measurement and at 1.1 GB in another, each over a minute; one that prints a single line without end has peaks of 1.0 to 1.7 GB between two garbage collections. These figures are the resident memory of Chrome's renderer process.
- **Memory on a phone.** A phone's browser may end a page that takes much memory, so the limit is lower there. The same memory on an emulated phone, the median of the second half of a minute at full speed: 489 MB for short lines, where 100,000 lines had 845, and 374 MB for an endless line, where they had 552. The page has 101 MB before the program starts. Most of what is left is garbage that Chrome has not collected yet: after a forced collection it is 150 MB. So a lower limit gains little (5,000 lines: 429 and 354 MB), and neither does handing the text over only once in 250 or 1000 ms (510 and 526 MB for short lines). No way to lower it further was found.
- **What the limit of the output saves.** Without it, a program that prints short lines for ever has 148 MB of script memory instead of 37 after a minute, and one with an endless line 553 MB instead of 12. Both go on growing.
- Stop waits for the watchdog, which looks only once in 1024 passes of a loop. When one pass prints thousands of characters, Stop takes a second and more (#865).
- A selection of all the text has the page's own line at the top once text has gone.
- A page from the browser's cache that is older than the program's build, or the other way round, works as before: without `moreText` a line comes whole.

## Not covered

- Firefox and Safari are not measured, and neither is a real phone: the figures are of headless Chrome 159 on a desktop computer, the phone's with its emulated screen and touch.
- `content-visibility: auto` on the blocks took half the memory, but the height of the text was then an estimate and the end moved while scrolling.

## Evidence

- `--check text` of `scripts/web-test.mjs` (`scripts/web-test-text.mjs`) on `runtime/tests/browser/long_text.bas`, with both builds: 100,000 lines within 20 s with output, text and selection equal and the question's field behind them; 115,000 lines, and 27,500 on a phone's screen, with the oldest gone and the line in view unmoved; a line of 400,000 bytes of characters of 1 to 4 bytes; more than 16 million characters; a question of 6 to 7,906 characters that begins where a piece is nearly full; Stop within 1 s during both kinds of endless output, on a computer's and a phone's screen. The check of short lines on a computer's screen also passes with the page as it was before; the others do not.
- `scripts/web-run-test.mjs` (`stoprun`, `phone`): Stop of the compile-and-run page during the same two programs. That page has the JSPI build only.
- Time from the click to the end of the program, in ms, one run each:

| Lines | before, Asyncify | after, Asyncify | after, JSPI |
|---|---|---|---|
| 10,000 | 1077 | 141 | |
| 20,000 | 3738 | 200 | |
| 40,000 | 15225 | 350 | 350 |
| 100,000 | | 948 | 822 |
| 300,000 | | 2013 | 1921 |

- Stop, in ms, one run each:

| Program | JSPI | Asyncify | JSPI, phone | Asyncify, phone |
|---|---|---|---|---|
| short lines | 66 | 64 | 113 | 84 |
| one line | 90 | 57 | 228 | 237 |
