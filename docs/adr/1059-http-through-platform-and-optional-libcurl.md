# ADR-1059: curl_qb64 runs over platform.h's HTTP calls; libcurl is an optional build (make HTTP=curl)

- **Status:** Accepted; items 2 and 4 superseded for native Linux by ADR-1505 (HTTP=mbedtls is the default there) and for macOS and Windows by ADR-1509 (the OS's own backend)
- **Date:** 2026-12-15
- **Related:** issues #59, #39, #48; ADR-1048, ADR-1083, ADR-0016

## Context

SSS's telemetry and leaderboard go through `src/sys/http.bas`, which binds SSS's own C helper `src/sys/curl_qb64.h` with `DECLARE LIBRARY "curl_qb64"` (ADR-1048). The library has two parts:

- libcurl calls declared with integer handles: `curl_easy_init`, `curl_easy_cleanup`, `curl_multi_init`, `curl_multi_perform` and `curl_multi_remove_handle`.
- Helpers defined in the header:
  - `qb64_http_post` and `qb64_http_get` validate the lengths (-1, -2, -3), copy the strings, build the header list and set the options. POST gets a 5 s timeout and FAILONERROR, GET a 10 s timeout and FOLLOWLOCATION. Both reset the shared response buffers and return `curl_multi_add_handle`'s code.
  - Write callbacks fill one shared 32 KB body buffer and one 8 KB header buffer. A piece that does not fit is dropped whole.
  - Readers of the status, the buffers, the CURLcode of the oldest `curl_multi_info_read` message (-1 when none waits), and `curl_easy_strerror` text.

ADR-1048 left the library answering "no network": both inits return 0 and every other call fails fast. The issue's oracle is SSS's `tests/http_queue_test.bas` against `tools/http_mock_server.bas`, the check SSS's CI makes on its qb64pe build (`.github/scripts/qb64test.sh`, `run_http_test`). The mock uses `_OPENHOST`, which qbooster does not implement, so it is built with qb64pe.

There are two constraints:

- The default toolchain needs only a C compiler (ADR-0001).
- Runtime code reaches the host only through `runtime/platform.h`. A backend may depend on its platform library behind that interface.

libcurl's headers are in the dev image (ADR-1083), and not on the development host.

## Decision

1. **The platform interface carries HTTP.** `platform.h` section 5 is a small non-blocking request API:
   - `qbrt_plat_http_available`, `_start`, `_poll`, `_end` and `_strerror`.
   - A request holds the URL, header lines, an optional POST body, a timeout, follow-redirects, fail-on-error, and two sinks that receive body pieces and header lines as they arrive.
   - Results use libcurl's CURLcode numbering, which is what the program sees through `curl_qb64`.
   - The old `qbrt_plat_http_start`/`_poll` signatures, which no code called, are replaced.
2. **HTTP is chosen at build time, apart from the video backend.** The two implementations live in `runtime/backends/http/`:
   - `qbrt_http_none.c` is the default. It is not available, and it is in `build/libqbrt.a`.
   - `qbrt_http_curl.c` uses one libcurl multi handle, polled with `curl_multi_perform`, which does not block. `make HTTP=curl` builds `build/libqbrt-curl.a` with it, from the same objects otherwise.
   - `make print-libs` prints what a program links: `build/libqbrt.a -lm`, or with `HTTP=curl`, `build/libqbrt-curl.a`, libcurl's libraries and `-lm`.
   - Each archive is rebuilt from scratch, so the two never mix.
3. **`runtime/lib/qbrt_lib_curl.c` is `curl_qb64` over those calls.** It reproduces the library call for call:
   - Easy and multi handles are non-zero table indexes in two ranges.
   - Easy options persist between setups, as in libcurl.
   - A transfer starts at the next `curl_multi_perform`, which reports how many are still running and queues a done message per finished transfer.
   - `qb64_curl_last_curlcode` takes the oldest message.
   - The setup helpers keep the header's validation, header lines, timeouts and flags. A handle that is already added returns `CURLM_ADDED_ALREADY` (7) and keeps the options it started with.
   - The shared buffers use the header's limits and its drop-whole-piece rule.
   - The readers copy at most the STRING's length.
   - `qb64_curl_error_str` writes the text and its NUL, as the header does.
   - Two places differ from the header, neither visible to a program that uses one transfer at a time, as SSS does:
     - Each easy handle keeps its own copies of the URL, body and header lines, where the header keeps one shared set. So `qb64_http_cleanup_slist` has nothing to free.
     - A string argument shorter than its length argument is padded with zero bytes, where qb64pe would read past it.
4. **Without HTTP the ADR-1048 behaviour stays:** the inits return 0 and the rest fails fast with the same messages (`failfast/curl_no_network`).
5. **The check is `scripts/sss-http-test.sh`, in the dev image.** It builds the mock and `tools/sss-http/curl_qb64_probe.bas` with qb64pe; the probe is compiled next to a copy of SSS's `curl_qb64.h` in `build/`. It then:
   - builds `http_queue_test` and the probe with qbooster and `make HTTP=curl`;
   - starts the mock on 127.0.0.1 under a time limit, and stops it by its process id;
   - requires `http_queue_test` to pass;
   - requires the qb64pe and qbooster probes to print the same output.

   The probe prints every call's result for: setups that fail validation, a POST answered 200, 500 (FAILONERROR) and 404, GETs answered 200 and 404, a refused connection, an unsupported scheme, a second add of one handle, and `qb64_curl_error_str` for codes -1 to 100. It prints the shared buffers byte for byte.
6. **CI runs it in the job `sss-http`** of `ci.yml`, which is under "All checks pass".
   - The job builds `make WERROR=1 HTTP=curl` and fetches SSS with the network. The test step runs with none: the mock and the programs talk over the container's loopback.
   - The job is Linux x86-64 only. It needs libcurl's headers and qb64pe for the mock and the probe, and only the dev image has both.
   - The portability jobs keep building and testing the default runtime, which has no HTTP.

## Consequences

- The default build, its tests and the SSS ratchet are unchanged: they link `build/libqbrt.a`, whose `curl_qb64` reports no network.
- SSS's telemetry and leaderboard work only in a build linked with `libqbrt-curl.a`, and only when SSS's `assets/.env` configures them.
- Another HTTP implementation (Emscripten's fetch, a mobile platform) implements the five calls and reports CURLcode numbers, without touching `curl_qb64`. The browser backend's, through the page's `fetch`, is ADR-1067.
- The probe compares against qb64pe on every run, so a libcurl change in the image shows up on both sides at once.
- With several transfers in flight at once, the shared response buffers interleave as in SSS's header. Of SSS's code, only `HTTP_Pump`'s single transfer reads them.
- The test uses fixed ports: 18752 for the mock, as SSS's CI does, and 18753 for the refused connection. `QBOOSTER_HTTP_PORT` moves both.

## Evidence

- `scripts/dev.sh scripts/sss-http-test.sh` at `sss.ref` f360ad9:
  - `http_queue_test` reports 18 of 18 passed. T3's longest pump took 0 ms against a 300 ms server delay.
  - The probe's 190 lines are the same from the qb64pe 4.5.0 build and the qbooster build.
- `scripts/dev.sh make WERROR=1 HTTP=curl` builds with no warnings.
- `conformance/failfast/curl_no_network.bas` still passes.
- Sources: SSS `src/sys/curl_qb64.h`, `src/sys/http.bas`, `tests/http_queue_test.bas`, `tools/http_mock_server.bas` and `.github/scripts/qb64test.sh` at `sss.ref`; libcurl 8.5.0 (the dev image).
