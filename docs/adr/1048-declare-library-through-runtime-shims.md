# ADR-1048: DECLARE LIBRARY names a runtime shim; curl_qb64 reports no network

- **Status:** Accepted
- **Date:** 2026-12-15
- **Related:** issues #48, #59, #172; ADR-0007, ADR-0016

## Context

SSS's `src/sys/http.bas` binds libcurl through `DECLARE LIBRARY "curl_qb64"`: 15 SUBs and FUNCTIONs with `ALIAS` C names, `BYVAL` numbers, by-reference numbers and STRINGs, and `_OFFSET` results. qb64pe finds `curl_qb64.h` next to the source file (after its own install and `/usr/include`), includes it into the C++ it generates and calls the C functions directly: a `BYVAL` argument is passed as a value, any other number as a pointer to the variable (a parenthesised or converted argument as a pointer to a copy), a STRING as a pointer to its bytes, which the function may overwrite in place. The call has no `is_error_pending()` guard, unlike a BASIC SUB. That header is C++ that needs libcurl, and qbooster's output is C99 that reaches the host only through `runtime/platform.h`, so the header cannot be compiled into the program.

The game needs the network only for opt-in telemetry and the leaderboard; with an empty `assets/.env` it never queues a request, and `HTTP_StartNext` gives up when `curl_multi_init` or `curl_easy_init` returns 0.

## Decision

- A `DECLARE LIBRARY "name"` block is accepted only for a library the runtime provides as a shim: `compiler/src/libshim.c` lists each library's C names with their signatures (result and parameter types, BYVAL or by reference). An unknown library, a C name the shim does not have, or parameters that differ from the shim's are compile errors (`conformance/errors/declare_library_*`). `DECLARE DYNAMIC`, `CUSTOMTYPE` and `STATIC LIBRARY` are rejected.
- Each declared SUB or FUNCTION becomes a C function with the signature of a BASIC procedure (arguments by reference, as qbooster passes them) whose body calls `qbrt_lib_<C name>` with `BYVAL` parameters dereferenced, a pointer for other numbers and the string itself for a STRING; it has no error-pending check. The shims live in `runtime/lib/` (`qbrt_lib.h`).
- The calling convention is pinned through qb64pe by `conformance/declare_library.bas`, whose library `declare_library_shim` is a small C header next to the case for qb64pe and a shim in `runtime/lib/qbrt_lib.c` that does the same: SUB and FUNCTION, with and without `ALIAS`, `BYVAL` LONG, _INTEGER64, DOUBLE and SINGLE, by-reference LONG and INTEGER (variable, array element, parenthesised copy), a STRING written in place, an `_OFFSET` result, state kept between calls.
- `curl_qb64`: `curl_easy_init` and `curl_multi_init` return 0, the "no network" SSS already handles. Every other function needs a handle from them, so it is never reached in that state; if it is, it fails fast through `qbrt_unimplemented()` (ADR-0016) instead of inventing a transfer result (`conformance/failfast/curl_no_network.bas`). `_OPENCLIENT`, which SSS uses only in a SUB it never calls, fails fast the same way (`failfast/openclient.bas`). A real HTTP implementation behind `platform.h` is #59: ADR-1059 keeps this behaviour for the default build and adds `make HTTP=curl`.

## Consequences

A program can only name libraries qbooster knows; each new one is a shim and a table entry, never a C header compiled into the program. The `curl_qb64` behaviour is a headless decision with no qb64pe oracle (qb64pe's build links the real libcurl, whose handles are non-zero), like the audio queue of ADR-0005; #59 replaces it. The oracle check's changed-only selection (ADR-1113) follows a case's `.bas`, `$INCLUDE` and `$EMBED` inputs, not the C header of `declare_library`, so a change to `conformance/declare_library_shim.h` alone needs a full `scripts/bless.sh --check declare_library`.

## Evidence

`conformance/declare_library.bas` and `conformance/declare_library_shim.h` (blessed with qb64pe 4.5.0), `conformance/errors/declare_library_*.bas`, `conformance/failfast/curl_no_network.bas`, `conformance/failfast/openclient.bas`; qb64pe's header search in `source/qb64pe.bas` (the `DECLARE LIBRARY` branch: install path, `/usr/include`, then the source file's directory); SSS `src/sys/http.bas` and `src/sys/curl_qb64.h` at `sss.ref`.
