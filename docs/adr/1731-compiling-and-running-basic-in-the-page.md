# ADR-1731: A page builds BASIC programs in web workers and runs each in a sandboxed frame

- **Status:** Accepted
- **Date:** 2026-12-28
- **Related:** #731, #318 (tracker), #714, #729, #732, #733, #734, #744, #745; ADR-1062, ADR-1066, ADR-1067, ADR-1309, ADR-1711, ADR-1728

## Context

ADR-1728 chose Clang and LLD as WebAssembly in the page and made the kit they link with. It left open the optimisation level, the number of workers and whether objects are kept between visits. This is the page: a person types BASIC, presses Run, and the program is translated, compiled, linked and run in the browser. Run and Make of the browser IDE (#714) are to use the same part later.

## Decision

**A build part that knows no page** (`tools/web-run/build.mjs`). `new Builder(options).build(main, files)` gives the module and the glue as bytes or fails with a `BuildError`; `cancel()` stops it, and the next `build()` can follow at once. The compile and link arguments are those of the kit's manifest. The page around it (`index.html`, `page.mjs`) is an editor, Run, Stop and the messages. The frame is a part of its own too (`frame.mjs`): the IDE page of ADR-1711 uses both.

**Tools run in web workers** (`worker.mjs`). The page compiles the toolchain's modules once and sends them to the workers with `postMessage`. A worker runs one tool at a time, each run with a fresh memory. A second worker is started only for a program of more than one part (ADR-1309). A tool that has to be stopped (Stop, the time limit of 120 s, no memory) is stopped by ending its worker; the next run starts a new one.

**The interim compiler is adapted in the worker**, not in the kit:

- its Clang driver cannot start programs, so the worker asks it for its command (`-###`) and runs that;
- its files in memory ignore `..` in a path, which `qbrt.h` uses, and copy the whole file at each write: both are replaced;
- its LLD (LLVM 22) does not define `__rodata_start` and `__rodata_end`, which the kit's glue reads. An object with an empty range (`tools/web-run/rodata.c`) is linked in. The glue then keeps no text of constant strings and reads them each time;
- it uses its own compiler headers in place of the kit's.

`scripts/fetch-web-clang.sh` fetches the package with the checksum of ADR-1728. Both compilers get an output that is not a terminal: Clang breaks its messages to the width of one, and the Builder reads whole lines. Our own compiler (ADR-1728, `scripts/web-run.sh --compiler own`, CI only) needs none of the four: the worker runs it as it runs qbooster, and it uses the kit's headers. Which of the two is in the page's `clang/` directory decides.

**Programs are compiled at `-O0`.** The runtime in the kit is at `-O2` whatever the level. Measured (below), `-O1` makes a program's own loops and calls 1.3 to 2.7 times as fast, and takes 2.5 times as long to compile; `-O2` was no faster than `-O1`. In an editor the wait after Run counts more. The level is an option of the Builder.

**Two workers.** For SSS, two take 11 s where one takes 20 s, and four take 9.4 s. The number is an option.

**Objects are kept in memory, as long as the page is open.** The key is the SHA-256 of the part, of the files all parts share, the arguments, and an id over kit and compiler. They are not kept between visits: a program that was never compiled in this visit costs 0.4 s (hello-world) to 1.2 s (deepcable), and storage in the browser would need a limit and a way to clear it. A program the size of SSS, 11 s, may justify it later.

**Errors have kinds** (`BuildError.kind`), each with its own message: the program rejected by QBooster (its messages, with file and line), C rejected (an internal error, with the part and Clang's text), a link that failed, a tool out of memory, over the time limit or ended abnormally, and a download that failed or is not the expected file. The page adds a module that does not start and a program that stopped by itself, and says so when the browser has no JSPI. QBooster's and Clang's messages quote the program, so a tool counts as out of memory only by a whole line that it prints for that alone, among them that it cannot open a file, which must be one the Builder gave it, or by the browser's exception. Words somewhere in the output do not count.

**Downloads are checked.** `files.json`, written by `scripts/web-run.sh`, has the size and SHA-256 of each file the tools need and of the kit's glue, which the page sends to the frame with the module. Every file comes from the page's own server, at the first Run. The check finds a download that is damaged, cut short or from another build. It is no protection against the server: `files.json` and the code that reads it come from there too. For that reason the page's own scripts (`page.mjs`, `frame.mjs`, `build.mjs`, `worker.mjs`, `program.js`, `page.js`) are not in it: the browser loads them by their address, before or beside the code that could check them. They are small, and one that is missing is reported: `page.mjs`, `frame.mjs` and `build.mjs` by a script in `index.html`, the others by the page.

**A program runs in a frame of its own origin.** The frame has `sandbox="allow-scripts"` without `allow-same-origin`. The module is sent to it as bytes (a compiled module cannot cross to another origin). In the frame, `program.js` starts `page.js` and the kit's glue unchanged. It refuses to start when its origin is not `null`, and takes a module only from the window around it: otherwise a page elsewhere could frame it without the sandbox and run its own code with this site's origin. What a program can reach:

- it is WebAssembly that can call only the glue's 65 imports;
- the keys of the browser, F5 for one, are the program's: `program.js` takes them from its first line on, until the runtime does, and the frame cannot have the focus before that;
- if it could run script, that script would be in the frame, with no access to the page around it, to the site's storage, databases, cookies and files, and could not navigate the page or open windows;
- HTTP requests of `curl_qb64` carry the origin `null` and reach only servers that allow every origin;
- files are in memory and are gone with the frame. Kept folders (ADR-1067) are not available;
- the page takes messages only from the frame it opened, ignores those that do not have the form `program.js` gives them, and shows their text as text, up to 10,000 characters. Script in the frame could still claim that the program ended. So Stop stays usable as long as there is a frame, and removes it.

**Stop removes the frame.** Programs are translated with `--watchdog` (ADR-1062), so a loop that waits for nothing still lets the page's click in. A loop that it does not cover, such as an error handler that retries with `RESUME` for ever (#745), blocks its process. Where the browser gives the frame a process of its own (tested with Chrome's `--site-per-process`), Stop still works, and the page starts the next program after the old process has ended. Where it does not (headless Chrome without that option), the page hangs with the program and has to be closed.

**Nothing is published** (ADR-1728), and that is checked. `scripts/web-unpublished-test.sh` allows the names `web-run`, `web-kit`, `web-clang` and `web-llvm` only in a short list of lines and files, over the workflows, the Makefile and the scripts, and refuses paths that take the directories in without the name; its header states what it cannot find. `scripts/apps-check.sh --site` refuses every file in the site that is not of the kind a gallery page has, and the kit's glue and a build of Clang by their content. CI does not keep them as artifacts either; our own compiler is kept in the Actions cache only, and the script checks that too.

**A build replaces the page at its end.** `scripts/web-run.sh` checks the port first, builds beside the directory it serves and then swaps the two, so a page being served keeps its files during a build. Pages are only in `build/web-run-pages`, under a plain name. The script removes nothing but its own work directory and a page that carries its mark, and refuses anything else, symbolic links included.

## Not decided

- Where the files are hosted and how long a browser may cache them. The local server allows no caching, so each load of the page downloads them again.
- Keeping what is typed in the editor when the page is closed.
- Desktop Chrome, Edge and other browsers: only headless Chrome was run.

## Consequences

- A line inserted or removed shifts the line numbers in the C of everything after it, so all later parts are compiled again, not only the changed one. A change that keeps the number of lines compiles one part (#744).
- `INPUT` works neither in a console program (the page has no console input, ADR-1066) nor on a text page (#599).
- The text of the editor reaches QBooster as UTF-8, so a character beyond ASCII in a string is more than one character for the program.
- SSS itself is translated and compiled, and starts, but `$EMBED` data passes through C text (#732).

## Evidence

Headless Chrome 159 in the dev container on a desktop computer (Intel i7-6700), files served from the same machine, `-O0`, two workers. Times are from pressing Run to the program's first output.

| Program | First Run of a visit | of it: load, translate, compile, link | Run again, unchanged | Largest memory of the page's process |
|---|---|---|---|---|
| hello-world | 1.2 s | 0.6, 0.04, 0.4, 0.1 s | 0.1 s | 453 MB |
| `apps/deepcable` | 1.9 to 2.0 s | 0.6, 0.06, 1.1, 0.1 s | 0.1 s | 487 MB |
| SSS (18 parts) | 16.4 to 17.2 s | 0.5, 3.6, 12, 0.2 s | 3.9 s | 1.2 GB |

- A changed hello-world in the same visit: 0.24 s. The page's process holds about 0.1 GB before the first Run (0.24 GB with SSS's files in it).
- Download: 76 files, 81.5 MB; 24.3 MB with `gzip -9` for each file. The compiler is 74.8 MB of it, the kit 6.2 MB, QBooster 0.4 MB. The time a network needs for it is not in the table.
- Compile time of deepcable: 1.1 s at `-O0`, 2.6 s at `-O1`, 2.8 s at `-O2`; of SSS with two workers: 11 to 12 s, 29 to 30 s, 31 s.
- Speed, seconds at `-O0`, `-O1`, `-O2`: a sieve over an array 1.39, 0.75, 0.76; floating-point arithmetic 0.060, 0.048, 0.048; string building 0.024, 0.018, 0.019; recursive calls 0.061, 0.023, 0.021.
- `scripts/web-run-test.sh` (CI job `web-run`): a console program, a conformance case against qb64pe's output, drawn pixels, keys, every kind of error and a run after it, Stop during a build and in loops, a build after a stop at each step, no worker left at work, no JSPI, the frame's isolation, false messages from it, one part compiled after a change and all after a change of a shared type, tools without memory, what a build may replace, and `apps/deepcable` from its source, whose 40 saved files equal those of the qb64pe build.
