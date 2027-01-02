# ADR-1731: A page builds BASIC programs in web workers and runs each in a sandboxed frame

- **Status:** Accepted
- **Date:** 2026-12-28
- **Related:** #731, #318 (tracker), #714, #729, #732, #733, #734, #744, #745; ADR-1062, ADR-1066, ADR-1067, ADR-1309, ADR-1711, ADR-1728, ADR-1930
- **Amended by:** ADR-1959: the page sends the frame one more message, `{ filled }`, whether the program's screen fills it

## Context

ADR-1728 chose Clang and LLD as WebAssembly in the page and made the kit they link with. It left open the optimisation level, the number of workers and whether objects are kept between visits. This is the page: a person types BASIC, presses Run, and the program is translated, compiled, linked and run in the browser. Run and Make of the browser IDE (#714) are to use the same part later.

## Decision

**A build part that knows no page** (`tools/web-run/build.mjs`). `new Builder(options).build(main, files)` gives the module and the glue as bytes or fails with a `BuildError`; `cancel()` stops it, and the next `build()` can follow at once. The compile and link arguments are those of the kit's manifest. The page around it (`index.html`, `page.mjs`) is an editor, Run, Stop and the messages. The frame is a part of its own too (`frame.mjs`): the IDE page of ADR-1711 uses both.

**Tools run in web workers** (`worker.mjs`). The page compiles the toolchain's modules once and sends them to the workers with `postMessage`. Each run of a tool has a worker of its own, which ends with it (amended by #832): the browser keeps the memory of a finished tool until it cleans up a worker, and in one that goes on that comes late. Two workers at a time are used only for a program of more than one part (ADR-1309). A tool that has to be stopped (Stop, the time limit of 120 s, no memory) is stopped by ending its worker.

**The interim compiler is adapted in the worker**, not in the kit:

- its Clang driver cannot start programs, so the worker asks it for its command (`-###`) and runs that;
- its files in memory ignore `..` in a path, which `qbrt.h` uses, and copy the whole file at each write: both are replaced;
- its LLD (LLVM 22) does not define `__rodata_start` and `__rodata_end`, which the kit's glue reads. An object with an empty range (`tools/web-run/rodata.c`) is linked in. The glue then keeps no text of constant strings and reads them each time;
- it uses its own compiler headers in place of the kit's.

`scripts/fetch-web-clang.sh` fetches the package with the checksum of ADR-1728. Both compilers get an output that is not a terminal: Clang breaks its messages to the width of one, and the Builder reads whole lines. Our own compiler (ADR-1728, `scripts/web-run.sh --compiler own`, and the page of the IDE) needs none of the four: the worker runs it as it runs qbooster, and it uses the kit's headers. Which of the two is in the page's `clang/` directory decides.

**Programs are compiled at `-O0`.** The runtime in the kit is at `-O2` whatever the level. Measured (below), `-O1` makes a program's own loops and calls 1.3 to 2.7 times as fast, and takes 2.5 times as long to compile; `-O2` was no faster than `-O1`. In an editor the wait after Run counts more. The level is an option of the Builder.

**A part with a function of too many locals is compiled a second time** (#734). Browsers refuse a module with a function of more than 50,000 locals. At `-O0` Clang puts many intermediate values in a local of their own, set once and read once, so the number grows with the length of the function: a generated program of mixed statements reaches the limit with 5,600 at module level, and two functions of the QB64-PE IDE are over it. The Builder counts the locals in each object. A part that has a function with more than 49,000 (parameters count too) is compiled again in two steps: Clang writes its intermediate code as at `-O0` (`-emit-llvm`), and makes the object from that code with `-O1 -Xclang -disable-llvm-passes`. At `-O1` the passes of Clang's WebAssembly back end that keep values on the stack and let them share locals run. A part that needs it costs two more runs of Clang; every other program is compiled as before.

**The results are those of `-O0`**, because the second compile starts from the intermediate code of `-O0`, and what follows does the same to it as `-O0` does, apart from where values are kept:

- the front end works as at `-O0`, with the arithmetic options of the manifest;
- `-disable-llvm-passes` switches off the passes over intermediate code, those over the whole module included;
- `-O0` marks every function `optnone`, so instruction selection works as at `-O0` and the optimizations of the back end leave the function alone.

This was shown by comparing the instructions (below). What may differ is where a value is kept, and the order of the operands where that has no meaning (`a + b`); only an operation on two NaNs could show it, by the sign of its NaN, which WebAssembly leaves open.

Looked at and not taken:

- *`-O1` with `#pragma clang optimize off` over the C.* As few locals, but other results. The pragma lets Clang contract `a * b + c` to `llvm.fmuladd` in spite of `-ffp-contract=off`, and IPSCCP, a pass over the whole module, evaluated expressions of constants, `ATN` and `SIN` of a constant included, with one rounding where the program has two: `ATN(1#) * ATN(1#) - .6168502750680849#` gave -8.933670413421548D-18 in place of 0. That the target has no fused multiply-add does not prevent this, because it happens in the compiler.
- *The same with `-disable-llvm-passes`.* It gives these expressions right, but `x - y` after a multiplication is still compiled as `x + (-y)`, which changes the sign of a NaN that `PRINT` shows, and `SQR` calls the library in place of an instruction.
- *Compiling every part so.* A long function can take more than twice as long as at `-O0`, and minutes with the interim compiler.
- *Choosing by the size of the C.* A local stands for 3 to 90 bytes of C, so a limit that never misses would take in many functions that do not need it.
- *`-O1` alone.* The longest procedure of the IDE did not finish in 280 s.
- *Shorter C from QBooster.* Without any error check or release of temporaries the IDE's module-level code would still have 105,810 locals. Splitting a function is a change for every target, because `GOTO`, `GOSUB` and `ON ERROR` jump across it.

**Two workers.** For SSS, two take 11 s where one takes 20 s, and four take 9.4 s. The number is an option.

**Objects are kept in memory, as long as the page is open**, those of the last program built, but for a build that asks to leave them alone (ADR-1930). The key is the SHA-256 of the part, of the files all parts share, the arguments, and an id over kit and compiler. They are not kept between visits: a program that was never compiled in this visit costs 0.4 s (hello-world) to 1.2 s (deepcable), and storage in the browser would need a limit and a way to clear it. A program the size of SSS, 11 s, may justify it later.

**Errors have kinds** (`BuildError.kind`), each with its own message: the program rejected by QBooster (its messages, with file and line), C rejected (an internal error, with the part and Clang's text), a link that failed, a tool out of memory, over the time limit or ended abnormally, and a download that failed or is not the expected file. The page adds a module that does not start and a program that stopped by itself, and says so when the browser has no JSPI. QBooster's and Clang's messages quote the program, so a tool counts as out of memory only by a whole line that it prints for that alone, among them that it cannot open a file, which must be one the Builder gave it, or by the browser's exception. Words somewhere in the output do not count.

**Downloads are checked.** `files.json`, written by `scripts/web-run.sh`, has the size and SHA-256 of each file the tools need and of the kit's glue, which the page sends to the frame with the module. Every file comes from the page's own server, at the first Run. The check finds a download that is damaged, cut short or from another build. It is no protection against the server: `files.json` and the code that reads it come from there too. For that reason the page's own scripts (`page.mjs`, `frame.mjs`, `build.mjs`, `worker.mjs`, `program.js`, `page.js`) are not in it: the browser loads them by their address, before or beside the code that could check them. They are small, and one that is missing is reported: `page.mjs`, `frame.mjs` and `build.mjs` by a script in `index.html`, the others by the page.

**A download that does not come** (amended by #767). The Builder fetches `files.json`, `worker.mjs` and every file of the list with the rule of ADR-1066: when a download fails or none of them gets anything for 30 seconds, that file is asked for once more, past the browser's cache, and then the build fails with the file's name and the reason. The next Run starts again. The files of the frame are not the Builder's: its origin is its own, so a script in it cannot read what it fetches. `frame.mjs` puts in a new frame, once, when `program/index.html`, `program.js` or `page.js` does not come. These are small, and are waited for in all and not by their parts: 4 seconds twice for the first two and then 30 seconds, and 30 seconds for `page.js`.

**A program runs in a frame of its own origin.** The frame has `sandbox="allow-scripts"` without `allow-same-origin`. The module is sent to it as bytes (a compiled module cannot cross to another origin). In the frame, `program.js` starts `page.js` and the kit's glue unchanged. It refuses to start when its origin is not `null`, and takes a module only from the window around it: otherwise a page elsewhere could frame it without the sandbox and run its own code with this site's origin. What a program can reach:

- it is WebAssembly that can call only the glue's 65 imports;
- the keys of the browser, F5 for one, are the program's: `program.js` takes them from its first line on, until the runtime does, and the frame cannot have the focus before that;
- if it could run script, that script would be in the frame, with no access to the page around it, to the site's storage, databases, cookies and files, and could not navigate the page or open windows;
- HTTP requests of `curl_qb64` carry the origin `null` and reach only servers that allow every origin;
- files are in memory and are gone with the frame. Kept folders (ADR-1067) are not available;
- a `SHELL` has no effect. The IDE that was built from its own source is the one exception (amended by ADR-1930): the page sends a script with it that serves its commands in the frame, and this can ask the page for two things, to build a text and to show what was built, in another frame like this one. The frame also tells that there was a key or a click in it, without saying which. Nothing else of the page answers a frame;
- the page takes messages only from the frame it opened, ignores those that do not have the form `program.js` gives them, and shows their text as text, up to 10,000 characters. Script in the frame could still claim that the program ended. So Stop stays usable as long as there is a frame, and removes it.

**Stop removes the frame.** Programs are translated with `--watchdog` (ADR-1062), so a loop that waits for nothing still lets the page's click in. A loop that it does not cover, such as an error handler that retries with `RESUME` for ever (#745), blocks its process. Where the browser gives the frame a process of its own (tested with Chrome's `--site-per-process`), Stop still works, and the page starts the next program after the old process has ended. Where it does not (headless Chrome without that option), the page hangs with the program and has to be closed.

**This page is not published**, and its parts only with the browser IDE (ADR-1767); that is checked. `scripts/web-unpublished-test.sh` allows the names `web-run`, `web-kit`, `web-clang` and `web-llvm` only in a short list of lines and files, over the workflows, the Makefile and the scripts, and refuses paths that take the directories in without the name; its header states what it cannot find. `scripts/apps-check.sh --site` refuses every file in the site that is not of the kind a gallery page has, and the kit's glue and a build of Clang by their content. CI keeps them as artifacts only for the IDE's way to the site; our own compiler has no artifact of its own, and the script checks that too.

**A build replaces the page at its end.** `scripts/web-run.sh` checks the port first, builds beside the directory it serves and then swaps the two, so a page being served keeps its files during a build. Pages are only in `build/web-run-pages`, under a plain name. The script removes nothing but its own work directory and a page that carries its mark, and refuses anything else, symbolic links included.

## Not decided

- Where the files are hosted and how long a browser may cache them. The local server allows no caching, so each load of the page downloads them again.
- Keeping what is typed in the editor when the page is closed.
- Desktop Chrome, Edge and other browsers: only headless Chrome was run.

## Consequences

- A line inserted or removed shifts the line numbers in the C of everything after it, so all later parts are compiled again, not only the changed one. A change that keeps the number of lines compiles one part (#744).
- `INPUT` works on a program's screen (ADR-1599) and in a console program (ADR-1830).
- The text of the editor reaches QBooster as UTF-8, so a character beyond ASCII in a string is more than one character for the program.
- With the interim compiler, the second compile of a function with too many locals takes from one and a half to more than four minutes, so it can run into the time limit, and the message then says that a procedure is too long; with our own compiler it takes seconds.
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
- A worker for each run, against workers that are used again (our own compiler, the same computer, medians of 4 rounds; the memory is that of all of Chrome, its shared pages counted once):

| | Used again | One for each run |
|---|---|---|
| SSS, first build | 12.3 s, 1,139 MiB at most | 12.6 s, 872 MiB |
| SSS changed, all 19 parts / one part | 9.6 / 9.1 s | 10.0 / 9.0 s |
| SSS, 4 changed builds, at most / after them | 1,111 / 809 MiB | 723 / 404 MiB |
| hello-world, first build | 1.5 to 3.3 s, 505 MiB | 1.5 to 3.5 s, 510 MiB |
| hello-world, 30 changed builds, each | 0.12 s | 0.20 s |
| the same, at most / after them | 737 / 401 MiB | 471 / 332 MiB |

  A second measurement on the same computer: SSS's first build 1,220 MiB against 923, and 30 builds of a small program 807 against 588. So the saving there is about 220 to 270 MiB. A new worker started ahead of the next run saved no time.
- Too many locals, with the LLVM of the kit, native, one part at a time:

| Function | C | `-O0`: locals, time, peak memory | second compile: locals, time of its two steps, peak memory | `-O1` |
|---|---|---|---|---|
| the IDE's module-level code | 2.5 MB | 168,690; 2.5 s; 257 MB | 6; 1.0 + 2.1 s; 320 MB | 77; 29 s; 365 MB |
| the IDE's longest procedure | 1.35 MB | 93,207; 1.1 s; 167 MB | 9; 0.6 + 0.9 s; 191 MB | stopped after 280 s, 996 MB |
| 9,000 times `a(1) = a(1) + 1` | 2.6 MB | 54,013; 1.9 s; 305 MB | 3; 0.7 + 4.1 s; 416 MB | not measured |

- The second compile against `-O0`, instruction by instruction: for each function, every store, call, branch and return in order, with the whole expression of each operand, whichever local or place on the stack holds it. No difference in 888 conformance cases (6,844 functions), SSS and deepcable (1,748) and the IDE (888), together 1.45 million instructions. With the pragma 1,252 functions of the conformance cases differ and 389 are gone, with the pragma and `-disable-llvm-passes` 729 differ. It was done once, for the kit's target and the kit's native LLVM 24. It holds for our own compiler too, whose second compile must give the same object as the native one, byte for byte, for each of the cases (`scripts/web-kit-test.sh --compiler own`). It has to be done again for another LLVM; of the interim compiler only output was compared.
- The IDE's 32 parts compiled so and linked with the kit: Chrome refuses the module of 8.0 MB without the second compile, and accepts the one of 5.9 MB with it. The IDE's C was compiled and linked in the page itself with our own compiler in a trial in CI (run 52399032538, headless Chrome, 4 processors, 16 GB): 32 parts, 10.4 MB of C, two of them compiled twice, in 13.5 s with two workers and 19.7 s with one. With QBooster in the page too it took 14.8 s and 21.7 s. The largest tool used 234 MB, and Chrome 1.36 GB at most in these four builds. The module of 6,019,314 bytes was the same each time, and passed the checks `run`, `file`, `graphics` and `error` of `scripts/web-ide-test.sh`. The IDE that was built so and then built itself from its editor took 118.9 s, and Chrome 1.56 GB. Since #813 the check `self` of `scripts/web-ide-test.sh` (CI job `web-ide`) has the page's Builder build the IDE's own source, and uses the IDE that comes out of it. In every run of the workflow `web-llvm` a generated program with functions of the size of the IDE's two largest is built and run in the page (ADR-1728).
- The largest number of locals in SSS is 6,270, in deepcable 821. With the second compile forced on every program, all conformance cases give the expected output (`make TARGET=wasm test PART=cases` with a stand-in for emcc: 1,811 passed, 30 skipped), and in the page `apps/deepcable` saves the same 40 files as its qb64pe build. The cases alone are no proof: with the pragma they passed too, and `fp_const_calls` is skipped there, because it needs glibc's maths library for its last digits. `scripts/web-kit-test.sh` (CI job `web-kit`) makes the last program of the table with some lines more (54,073 locals), checks that V8 refuses it as `-O0` compiles it, and runs it in Chrome after the second compile. It also checks that 49,000 is the most locals V8 accepts beside 1,000 parameters, the most it allows, and that the kit's target has no relaxed SIMD. The lines more are `conformance/fp_const_calls.bas`, library functions of constants with more arithmetic on them, which must print what qb64pe printed, and a subtraction that must keep the sign of a NaN; `web-run-test.sh` runs the same after one compile and after two. Both fail with the pragma, and with the pragma and `-disable-llvm-passes`. A program of 1,800 long assignments, with the same expressions, was refused, compiled again (84 s for all runs of the interim compiler) and run wholly in the page once.
- `scripts/web-run-test.sh` (CI job `web-run`): a console program, a conformance case against qb64pe's output, drawn pixels, keys, every kind of error and a run after it, a file of the Builder and each of the frame that is missing, refused, cut short, silent or slow, Stop during a build and in loops, a build after a stop at each step, no worker left at work, no JSPI, the frame's isolation, false messages from it, one part compiled after a change and all after a change of a shared type, a refused module's message, the second compile (with a lower limit) and, in each of its two steps, Stop, the time limit and no memory, tools without memory, what a build may replace, and `apps/deepcable` from its source, whose 40 saved files equal those of the qb64pe build.
