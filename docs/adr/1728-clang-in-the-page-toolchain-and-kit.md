# ADR-1728: A browser page compiles QBooster's C with Clang and LLD as WebAssembly, linked against a kit built ahead of time from the pinned Emscripten

- **Status:** Accepted (the kit is implemented, #730; the compiler and the page are not: #729, #731)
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
| Clang and LLD in the page (#729, not built yet) | the same commit; it has 0a76568db0 | GitHub's comparison of the two commits |
| Interim compiler in the page | `@yowasp/clang` 22.0.0-git20695-13, LLVM 22.1.6; the npm package's SHA-256 is `1fb5582be2ef27b0d2452ea5972b59bbc64b6cbbf99c33c4ac3510c60f3f56d6` | the package used in the spike |

**The interim compiler is the one exception to one version.** Until #729 delivers, development and CI of the page part (#731, #733) use it, pinned by that version and SHA-256. It is not for the IDE. Nothing in the kit is changed to suit it.

**The LLVM build runs in CI only** (#729), never on the development machine. The third-party build LuvHakii/llvm-wasm, with which the spike measured LLVM 23, has no licence: it is for local measuring, and is not shipped, committed or used in CI.

**The kit** (`scripts/web-kit.sh`, `make TARGET=wasm web-kit`) is a directory that holds everything but the compiler:

- *It follows emcc instead of restating it.* The script has emcc compile and link one program and takes the arguments, the headers and the list of libraries from the commands emcc runs. They go into `manifest.json` with `{kit}`, `{out}` and `{objects}` as placeholders. The optimisation level is not in the manifest.
- *The glue is emcc's own*, from a link that keeps the whole browser runtime, so it has every import a program can need: 65, where the programs of the test use 38 to 43.
- *The read-only data range comes from the module.* Emscripten's string cache (`libstrings.js`) keeps the text of strings whose address is in the read-only data, and emcc writes that range into the glue as two numbers. A range of another program would cache strings in writable memory, and the page would show old text. The kit's glue reads the exports `__rodata_start` and `__rodata_end` of the module it runs. The build stops if the two numbers are not those of its own module, or if the end address occurs anywhere else.
- *A program may import only what the glue has.* The list of JavaScript symbols that emcc gives to `wasm-ld` is cut down to the glue's imports, so a program that needs more fails at link time, by name.
- *The module reaches the glue* through Emscripten's `Module.instantiateWasm`, or as `program.wasm` beside it. This build of the glue ignores `Module.wasmBinary`.
- *Versions and checksums.* The manifest has the versions above, the glue's imports, exports and JSPI lists, the size and SHA-256 of every file, and an `id` over all of it. Two builds from the same source give the same `id`.

**The kit is checked against emcc in CI** (`scripts/web-kit-test.sh`, job `web-kit`), with the image's own Clang and LLD. Compiling with the compiler in the page is tested by #731 and #733.

**Nothing is published.** Toolchain and kit files go into no release, package or Pages asset without an explicit go-ahead; CI artifacts are the limit.

**Licences** of what a page would deliver. The kit carries the texts in `licenses/`.

| Part | Licence |
|---|---|
| Clang, LLD, the compiler headers, compiler-rt | Apache-2.0 with LLVM Exceptions |
| Emscripten's glue and C libraries | MIT or University of Illinois/NCSA |
| musl (C library and its headers) | MIT, with the parts its `COPYRIGHT` lists |
| dlmalloc | public domain / CC0 |
| the QBooster runtime | this repository's `LICENSE` and `THIRD_PARTY_NOTICES.md` |
| `@yowasp/clang` | the package says ISC; what it contains is LLVM, under LLVM's licence |

Before anything is published, THIRD_PARTY_NOTICES.md gets a section for it.

## Not decided

- The system interface of the LLVM build (Emscripten's or WASI), and one file for both tools or two: #729.
- The optimisation level the page uses, the number of workers, and whether objects are kept between visits: #731.
- How `$EMBED` data reaches the module without C text: #732.
- What to do about a function with more than 50,000 locals, the limit of WebAssembly's JavaScript interface. The IDE's C has one at `-O0`, by its position the main module: #734.
- Where the compiler and the kit are hosted, and how a page caches them. GitHub Pages' limits and its compression of `.wasm` files were not checked.
- Browsers without JSPI. An Asyncify kit would need the list of functions that unwind (ADR-1064) and `wasm-opt` in the page.
- Firefox, Safari and phones: only Chrome was run.

## Consequences

- An Emscripten update means a new LLVM build. Its cost is not known until #729 has run once.
- A module made with the kit is larger than a normal build's, since `wasm-opt` does not run: in the spike 256 KB against 208 KB for deepcable at `-O2`.
- A change in the runtime's imports, in Emscripten's libraries or in the headers qbooster's C includes needs no change to the kit's scripts; one that breaks an assumption above fails the `web-kit` job.
- The comparison with emcc's glue knows two simplifications emcc makes when a program does not use a feature (a keep-alive counter that stays 0, and the function table not being kept in a variable). An Emscripten update may add others; the test then fails and names the piece.
- The kit takes more from emcc than the spike did: the include directories `fakesdl` and `compat`, all of emcc's libraries, and the image's own compiler headers.

## Evidence

- The results comment in #318: programs, times, sizes, the IDE, the options looked at.
- `scripts/web-kit.sh`: 40 files, 6.35 MB (1.7 MB as `tar.gz`): 11 libraries 6.0 MB, glue 111 KB, 22 headers.
- `scripts/web-kit-test.sh`: every conformance case compiles at `-O0` with the kit's headers alone and links with the kit. For each program of its list, emcc's glue is contained in the kit's; the address range the module exports is the one emcc wrote; the memory limits and the stack are those of the normal build's module; and the arithmetic flags and the runtime are those of `make print-cflags` and `print-libs`. The same programs, and `apps/deepcable` translated in parts (ADR-1309) and linked from an object for each, pass their checks in headless Chrome like the normal build, with equal output, exit status and canvas where the program ends. The script makes a list of breaks in copies of the kit (glue, link and compile arguments, headers, libraries) and fails unless each is found.
