# ADR-1728: A browser page compiles QBooster's C with Clang and LLD as WebAssembly, linked against a kit built ahead of time from the pinned Emscripten

- **Status:** Accepted (implemented: the kit, #730; the page, #731, ADR-1731; the compiler, #729, which the page uses in CI only)
- **Date:** 2026-12-27
- **Related:** #728, #318 (tracker, and the spike's results in its comment), #729, #730, #731, #732, #733, #734, #735, #708, #714, #723; ADR-1064, ADR-1066, ADR-1083, ADR-1309, ADR-1711

## Context

An editor in a browser page (#318), and Run and Make of the QB64-PE IDE in a page (#708, #714), need the C that qbooster writes turned into a running program without a server.

The spike (#318, on main 903bad7) established by running, in headless Chrome 159:

- Clang and LLD built to WebAssembly compile and link that C in the page. Results equalled a normal `emcc -O2` build's for a graphics hello-world, `apps/deepcable`, `apps/artillery`, one render scene of SSS and 156 of 158 conformance cases; the other two differ for reasons of the page (audio rate, text encoding).
- Emscripten's driver is not needed. One prebuilt JavaScript file ("glue") serves every program. Between programs it differs in the name of the `.wasm` file, in the imports a program needs, and in one address range (below).
- At `-O0`, deepcable compiles in 1.3 s and SSS (17 parts) in 12.4 s with two workers; a link takes 0.1 to 0.2 s. The compiler is a download of 17 to 22.5 MB with gzip, the libraries 1.6 MB.
- LLVM 22 does not get through the IDE's C: one pass, "Fix Irreducible Control Flow", takes minutes on its largest functions. LLVM changed the algorithm on 2026-03-05 (commit 0a76568db0); LLVM 23.1.2 compiles all of it at `-O0`.
- The spike linked objects of LLVM 22 and 23 with libraries made by LLVM 24. It worked for the programs above; what else could differ between the versions was not examined.

## Decision

**Way.** Clang and LLD as WebAssembly in the page. Only builds for JavaScript Promise Integration (JSPI) at first. WebAssembly written by qbooster itself is a later option (#735), taken only if download size or compile time proves to be a problem. There is no compile server.

**One LLVM version throughout.** The compiler in the page, the kit's libraries and the kit's compiler headers come from the same llvm-project commit, and the pinned Emscripten decides which: the commit its own Clang and LLD were built from. A change of the Emscripten pin (`tools/container/install-emscripten-image.sh`) changes the compiler with it.

| Part | Version | Where it was read |
|---|---|---|
| Emscripten | 7.0.5 (8a4769663e53a3b44b1da03809cb079b45e032a4) | `emcc --version` in the image |
| Clang and LLD of the kit | 24.0.0git, llvm-project 57e4f60633e86b57c995d8415ee79b26f9f30c7c | `clang --version`, `wasm-ld --version` in the image |
| Clang and LLD in the page (#729) | the same commit; it has 0a76568db0 | `scripts/web-llvm.sh`, which stops when the image's compiler says another commit; GitHub's comparison of the two commits |
| Interim compiler in the page | `@yowasp/clang` 22.0.0-git20695-13, LLVM 22.1.6; the npm package's SHA-256 is `1fb5582be2ef27b0d2452ea5972b59bbc64b6cbbf99c33c4ac3510c60f3f56d6` | the package used in the spike |

**The interim compiler is the one exception to one version**, pinned by that version and SHA-256. It is not for the IDE. Nothing in the kit is changed to suit it. It stays the page's default for as long as our own compiler cannot be had outside CI. One setting chooses: `scripts/web-run.sh --compiler interim|own`. What makes `own` the default is a go-ahead to publish the compiler in a place that a development machine and the page's server can fetch it from. Then a fetch by the `id` of its manifest takes the place of `scripts/fetch-web-clang.sh`, and the interim compiler goes, with what `worker.mjs` does to suit it and `tools/web-run/rodata.c`.

**Our own Clang and LLD** (#729) are built from LLVM's sources by `scripts/web-llvm.sh`:

- *Emscripten is the system interface.* LLVM's build files and its file code name Emscripten as a host (`AddLLVM.cmake`, `HandleLLVMOptions.cmake`, `lib/Support/Unix/Path.inc`), and nowhere WASI. The pinned Emscripten is in the image already, and the page runs qbooster the same way. WASI would need a second SDK, a second C library's licence and an implementation of its calls in the page; it was not tried. LLVM is not patched.
- *One program for both tools* (`tools/web-llvm/`), which goes by the name it is started by. It is a project of its own beside LLVM's (`LLVM_EXTERNAL_PROJECTS`), made of Clang's driver and LLD's linker for WebAssembly only. LLD's own program would bring the linkers for ELF, COFF and Mach-O. Clang and LLD share LLVM's code generator, so two files would have it twice.
- *The driver runs the compiler in its own process*, as Clang does by itself on every system, so that the worker need not ask it for its command first.
- *Release, `-O2`, no assertions, WebAssembly target only, no threads* (a page has no shared memory without two HTTP headers), memory up to 4 GB, an 8 MB stack as on Linux. The static analyzer, plugins and ClangIR are off. The full list is in the script and in the manifest.
- *Sources by checksum:* LLVM's archive of the commit from GitHub (of the unpacked archive, since the compressed bytes are not promised to stay), CMake and Ninja from their projects' releases.
- *The result* is `clang.mjs`, `clang.wasm`, the licence texts and `manifest.json` with the source, the options, the versions, the size and SHA-256 of each file and an `id` over all.
- *Only one result is accepted.* The build is reproducible, so its `id` is in the repository (`tools/web-llvm/manifest.id`), and `scripts/web-llvm.sh verify` compares every built, saved or restored result with it. When a change of an input changes the files, the workflow fails at its first build, which prints the new `id`. That goes into the file in the same pull request, and the next run builds twice and accepts it. When the files stay as they are, so does the `id`.

**The LLVM build runs in CI only**, never on the development machine; the script refuses to build when `GITHUB_ACTIONS` is not `true`, in the dev container too (tested: `scripts/web-llvm-script-test.sh`). The workflow `web-llvm` runs when an input of the build, the kit, the page or their checks change (the list is in it), and by hand. It is not a part of `ci`. The result is kept in the Actions cache and nowhere else, under a key that is a hash over the script, `tools/web-llvm/` and the files that make the image:

- When the cache has it, only the checks run. When not, two machines build it, one after the other, in directories of different names. Only the second build is saved, and only when both have the `id` in the repository.
- GitHub removes an entry that was not used for 7 days, and the oldest ones when the repository's caches exceed their limit. Until it is built again, `ci` tests the page with the interim compiler only, and says so with a warning and in the summary of its run. What brings it back: starting the workflow `web-llvm` by hand on `main`, or a merge that changes a file of its list. That takes 40 to 50 minutes and gives the same bytes. There is no schedule for it.
- An entry that is not the pinned build makes every job red that restores it, `ci`'s `web-run` too. It has to be deleted by hand; the next run of the workflow builds it again.
- An entry made in a pull request can be read only by that pull request; one made on `main` by all. So after a merge that changes an input, `main` builds it once more.
- A pull request that does not touch the inputs never waits for LLVM: the job `web-run` of `ci` tests the page with our compiler when the cache has it, and with the interim one in any case.
- The cache is not a publication, but no secret either: a workflow run of any pull request to this public repository can read it.

The third-party build LuvHakii/llvm-wasm, with which the spike measured LLVM 23, has no licence: it is for local measuring, and is not shipped, committed or used in CI. Nothing of it was used for our own.

**The kit** (`scripts/web-kit.sh`, `make TARGET=wasm web-kit`) is a directory that holds everything but the compiler:

- *It follows emcc instead of restating it.* The script has emcc compile and link one program and takes the arguments, the headers and the list of libraries from the commands emcc runs. They go into `manifest.json` with `{kit}`, `{out}` and `{objects}` as placeholders. The optimisation level is not in the manifest.
- *The glue is emcc's own*, from a link that keeps the whole browser runtime, so it has every import a program can need: 65, where the programs of the test use 38 to 43.
- *The read-only data range comes from the module.* Emscripten's string cache (`libstrings.js`) keeps the text of strings whose address is in the read-only data, and emcc writes that range into the glue as two numbers. A range of another program would cache strings in writable memory, and the page would show old text. The kit's glue reads the exports `__rodata_start` and `__rodata_end` of the module it runs. The build stops if the two numbers are not those of its own module, or if the end address occurs anywhere else.
- *A program may import only what the glue has.* The list of JavaScript symbols that emcc gives to `wasm-ld` is cut down to the glue's imports, so a program that needs more fails at link time, by name.
- *The module reaches the glue* through Emscripten's `Module.instantiateWasm`, or as `program.wasm` beside it. This build of the glue ignores `Module.wasmBinary`.
- *Versions and checksums.* The manifest has the versions above, the glue's imports, exports and JSPI lists, the size and SHA-256 of every file, and an `id` over all of it. Two builds from the same source give the same `id`.

**The kit is checked against emcc in CI** (`scripts/web-kit-test.sh`, job `web-kit`), with the image's own Clang and LLD. The workflow `web-llvm` runs the same with our own (`--compiler own`), and the page's tests (`scripts/web-run-test.sh --compiler own`). Since both are the same LLVM commit, the test is strict: our compiler must give the module that the image's gives, byte for byte, and for a conformance case also the object of the second compile (ADR-1731). The workflow compares all cases when it is started by hand and when something changes that can make a difference: an input of the build, its pinned `id`, the kit and its checks, what runs the compiler under node, or the page's Builder. For any other change it compares a fixed sample, `scripts/web-kit-sample.txt`: constant expressions and NaNs, where another form of the second compile gave other results, and a spread of the language. `scripts/web-kit-cases.sh` chooses, and the log and the run's summary say which it was. The test proves that it does compare with the image's compiler: stand-ins for it that fail, print, or give another result in one step (compile, each step of the second compile, link) have to be found, and the native compiler has to be the one that is taken when none is named.

**Published only with the browser IDE.** Toolchain and kit files are on the Pages site as a part of the IDE's page (ADR-1767), and go into no release, package, other Pages asset or lasting CI artifact (checked: ADR-1731).

**Licences** of what a page would deliver. The kit carries the texts in `licenses/`.

| Part | Licence |
|---|---|
| Clang, LLD, the compiler headers, compiler-rt | Apache-2.0 with LLVM Exceptions |
| in LLVM's support library: BLAKE3, the regular expressions, ConvertUTF, the names of the Unicode characters, xxHash, regstrlcpy, MD5 | CC0 or Apache-2.0; BSD and Henry Spencer's; Unicode's; Unicode's for its data files; BSD 2-clause; ISC; public domain. The build takes the notices that are only in a source file from there. They were found by a search of all of LLVM's, Clang's and LLD's libraries and headers |
| libc++, libc++abi and Emscripten's C library in `clang.wasm` | Apache-2.0 with LLVM Exceptions; as below |
| Emscripten's glue and C libraries | MIT or University of Illinois/NCSA |
| musl (C library and its headers) | MIT, with the parts its `COPYRIGHT` lists |
| dlmalloc | public domain / CC0 |
| the QBooster runtime | this repository's `LICENSE` and `THIRD_PARTY_NOTICES.md` |
| `@yowasp/clang` | the package says ISC; what it contains is LLVM, under LLVM's licence |

Before anything is published, THIRD_PARTY_NOTICES.md gets a section for it.

## Not decided

- How `$EMBED` data reaches the module without C text: #732.
- Where the compiler and the kit are hosted, and how a page caches them. GitHub Pages' limits and its compression of `.wasm` files were not checked.
- Browsers without JSPI. An Asyncify kit would need the list of functions that unwind (ADR-1064) and `wasm-opt` in the page.
- Firefox, Safari and phones: only Chrome was run.

## Consequences

- An Emscripten update means a new LLVM build: a new commit and checksum in `scripts/web-llvm.sh`, one run of 20 to 25 minutes that says the new `id`, and one of twice that. Any change of the image's Containerfile, packages or Emscripten builds it again too, with the same bytes unless the change matters.
- The page with our own compiler can be tried by hand only where the compiler is, so in CI. The IDE's own C, which is not in this repository, was not compiled with it.
- Clang's time for one function can grow with the square of the number of its `FOR` and `WHILE` loops: natively at `-O0`, 500 loops that assign to an array element take 2 s and 1,000 take 7 to 10 s. A program with thousands of them in one function can so meet the page's limit. The time goes into the analysis for `-Wuninitialized`, which `-Wall` in the kit's arguments switches on: #774.
- A module made with the kit is larger than a normal build's, since `wasm-opt` does not run: in the spike 256 KB against 208 KB for deepcable at `-O2`.
- A change in the runtime's imports, in Emscripten's libraries or in the headers qbooster's C includes needs no change to the kit's scripts; one that breaks an assumption above fails the `web-kit` job.
- The comparison with emcc's glue knows two simplifications emcc makes when a program does not use a feature (a keep-alive counter that stays 0, and the function table not being kept in a variable). An Emscripten update may add others; the test then fails and names the piece.
- The kit takes more from emcc than the spike did: the include directories `fakesdl` and `compat`, all of emcc's libraries, and the image's own compiler headers.

## Evidence

- The results comment in #318: programs, times, sizes, the IDE, the options looked at.
- The LLVM build, on GitHub's runners with 4 processors and 16 GB, measured in the first builds: table generators 146 to 217 s, configuration 64 to 92 s, the program 768 to 1,134 s; 1.7 GB of disk. A build with other files than the pinned ones is not accepted, so all are equal, byte for byte. The cache entry is 21,025,136 bytes.
- Both compilers in the page (`scripts/web-llvm-test.sh`), headless Chrome 159 on such runners, `-O0`, two workers. The two figures are of two runs, on machines of different speed; within a run the compilers can be compared. "Large" is a generated program whose module-level code and one procedure are as large in C as the two largest functions of the IDE (2.5 and 1.35 MB), with more locals (287,000 and 140,000). Its first rows are from before the second compile that ADR-1731 gives such functions; the last ones have it, from one later run. Memory is the largest of one tool.

| Program | Compiler | First build, with download | Compile, second build | Memory |
|---|---|---|---|---|
| hello-world | own | 1.2, 0.9 s | 0.1, 0.1 s | 33 MB |
| | interim | 1.1, 0.9 s | 0.2, 0.1 s | 34 MB |
| `apps/deepcable` | own | 1.8, 1.4 s | 0.4, 0.2 s | 33 MB |
| | interim | 1.8, 1.3 s | 0.5, 0.3 s | 35 MB |
| SSS | own | 12.0, 7.2 s | 5.4, 3.1 s | 294 MB |
| | interim | 15.5, 8.9 s | 9.9, 6.0 s | 262 MB |
| Large | own | 6.4, 5.3 s | 3.4, 2.5 s | 294 MB |
| | interim | stopped at the limit of 120 s for one part, both times | | |
| Large, with the second compile | own | 8.5 s | 6.2 s | 424 MB |
| | interim | out of memory in one part | | |

- Linking took 0.1 s or less for each. The large program now has two parts that are compiled twice, since V8 refuses a function with more than 50,000 locals, whichever Clang made it (#734). The check builds it so with our compiler, inside the limit of 120 s for each run of a tool, and it has to print in Chrome what a normal build of it prints.
- Download: our own 66.2 MB, 22.3 MB with `gzip -9`, 14.9 MB with `brotli -11`; the interim one 74.8, 22.7 and 14.6 MB. A build with `-Os` was not tried, since the size is already the interim one's.
- Our compiler gives the module that the image's native Clang and LLD give, byte for byte, for all conformance cases, deepcable, SSS (6.2 MB) and the large program.
- `scripts/web-kit.sh`: 40 files, 6.35 MB (1.7 MB as `tar.gz`): 11 libraries 6.0 MB, glue 111 KB, 22 headers.
- `scripts/web-kit-test.sh`: every conformance case compiles at `-O0` with the kit's headers alone and links with the kit. For each program of its list, emcc's glue is contained in the kit's; the address range the module exports is the one emcc wrote; the memory limits and the stack are those of the normal build's module; and the arithmetic flags and the runtime are those of `make print-cflags` and `print-libs`. The same programs, and `apps/deepcable` translated in parts (ADR-1309) and linked from an object for each, pass their checks in headless Chrome like the normal build, with equal output, exit status and canvas where the program ends. The script makes a list of breaks in copies of the kit (glue, link and compile arguments, headers, libraries) and fails unless each is found.
