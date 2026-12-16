# ADR-1067: The browser page keeps $HOME across visits in IndexedDB (IDBFS, written back at the program's yields) and makes HTTP requests with fetch

- **Status:** Accepted
- **Date:** 2026-12-16
- **Related:** #67 (this decision), #40 (M5), #66; ADR-0009, ADR-1059, ADR-1062, ADR-1064, ADR-1066

## Context

ADR-1066 put a program on a web page. Its files lived in Emscripten's in-memory file system and were gone when the page closed, and its HTTP was the default build's none, so SSS's `curl_qb64` reported no network. #67 asks for files that survive a reload, for SSS's `sss_settings.ini` above all, and for HTTP through the browser where the browser allows it.

What SSS does (at `sss.ref` f360ad9):

- It keeps its settings in `SETTINGS_DirFor$`: `$XDG_CONFIG_HOME/sss`, else `$HOME/.config/sss` on Linux (`src/sys/settingsio.bas`). In the page `$HOME` is Emscripten's `/home/web_user` and `XDG_CONFIG_HOME` is unset, so `/home/web_user/.config/sss`. Its other files are the telemetry CSV in the launch folder, written at the end of a session, and debugging logs.
- Its HTTP is `curl_qb64` (ADR-1059): telemetry and score POSTs and the leaderboard GET, each with the headers `apikey`, `Authorization: Bearer`, `Content-Type: application/json` and `Prefer: return=minimal`. Its server (`server/`, a Worker) sends no `Access-Control-*` headers.

Facts established while building it (Emscripten 7.0.5, Chrome for Testing 159.0.8154.107 headless shell, node 26.15.0, in the dev image's emscripten stage):

- **IDBFS has an automatic write-back.** `src/lib/libidbfs.js` in the pinned release: mounted with `{ autoPersist: true }`, IDBFS queues a sync of the mount after a file that was written to is closed and after a node is made, removed or renamed. The sync starts on a `setTimeout(0)`, so the changes of one turn of the event loop are written together, and one more sync follows if changes come while one runs. `syncfs` compares modification times between the in-memory tree and the database.
- **IDBFS names each database after its mount point** (`getDB(mount.mountpoint)`). IndexedDB is per origin, and every project page of a GitHub account shares the origin `<owner>.github.io` (ADR-1066), so without more two pages, or `main`'s page and a preview, would share `/home/web_user`.
- **The page's program yields between platform calls only** (ADR-1062), and a JavaScript timer runs only between the host's steps. A write-back therefore never sees a file between two of the program's writes: the headless backend's `qbrt_plat_file_write` ends with `fflush`, so the in-memory file is whole at every yield.
- **fetch's view of a response is not libcurl's.** The status line's protocol is not exposed. `Headers` lowercases names, sorts them and joins repeated ones with ", " (checked under node, whose `Headers` follows the same standard; in Chrome through the probe's output below). `Set-Cookie` is never shown, and for another origin only the CORS-safelisted headers and those the server exposes. A redirect that is not followed is an opaque response with neither status nor headers. A refused connection, an unreachable host, a CORS refusal and mixed content (an `http:` URL from an `https:` page) all reject the same way, with a `TypeError`.
- **SSS's requests need a CORS preflight on another origin.** `apikey`, `Authorization`, `Prefer` and a JSON `Content-Type` are not CORS-safelisted request headers (Fetch standard; recalled, not verified this session). A server that answers neither the preflight nor the request with `Access-Control-Allow-*` headers, as SSS's does not, is unreachable from a page on another origin.

## Decision

1. **Kept directories.** `scripts/web-build.sh` writes `persist` into `config.js`: `/home/web_user`, the program's `$HOME`, always, and each `--persist DIR`. When the program starts, after the AudioContext (which needs the user's gesture), `browser.js` mounts IDBFS with `autoPersist` on each and fills it from IndexedDB (`FS.syncfs(true)`), then makes the program's directory and starts it. From then on IDBFS writes each mount back after the changes above, at the program's yields. `Module.qbrtState().storage.state` is `persistent`, or `unavailable` with the error when the page has no IndexedDB or it refuses; then the directories stay in memory and the program runs the same. `Module.qbrtStorageIdle()` is true when no write-back waits or runs.
2. **One set of databases per page directory.** `browser.js` wraps `IDBFS.getDB` so that a database's name is `qbooster:` + the page's directory (`new URL('.', location.href).pathname`) + `:` + the mount point. `main`'s page at `/QBooster/` and a preview at `/QBooster/pr-N/` keep separate files.
3. **What may be kept.** A kept directory is mounted over what is there when the program starts, so `web-build.sh` refuses a `--data` path inside a kept directory or one that contains it, and a kept directory inside another. A program that keeps its files beside itself is built with `--program` under `/home/web_user` or with `--persist` on its directory.
4. **HTTP through fetch in the browser backend.** `make TARGET=wasm BACKEND=browser` links `runtime/backends/http/qbrt_http_fetch.c` and its JS half `qbrt_http_fetch.js` in place of `qbrt_http_none.c`; `HTTP=` stays native only. The five calls of `platform.h` section 5 keep their meaning, so `curl_qb64` (ADR-1059) is unchanged:
   - available when the page has `fetch` and `AbortController`;
   - a request is `fetch` with the header lines as given, the POST body, `redirect: 'follow'` or `'manual'` from `follow_redirects`, `cache: 'no-store'`, and an abort after `timeout_s`; a POST with no `Content-Type` gets libcurl's `application/x-www-form-urlencoded`;
   - results in libcurl's numbering: 0 done; 1 a scheme other than `http` and `https` (no scheme means `http`, as libcurl); 3 a URL that does not parse; 7 no response (see above); 22 a status of 400 or more with `fail_on_error`, after the headers, without the body, as libcurl; 28 the time limit; 56 the body failed while arriving;
   - the header sink gets `HTTP/1.1 STATUS TEXT`, then each header as `Headers` gives it, then an empty line; the body arrives in pieces of at most 16384 bytes, libcurl's `CURL_MAX_WRITE_SIZE`; a poll hands over everything that has arrived;
   - `qbrt_plat_http_strerror` is libcurl's `curl_easy_strerror` text, a table generated from the dev image's libcurl 8.5.0 by `scripts/curl-strerror-table.c` into `runtime/backends/http/qbrt_http_strerror.c`.
5. **Audio stays as ADR-1066 built it.** #67's text names an AudioWorklet. The page schedules each block as an `AudioBuffer` right after the one before, which already gives `_SNDRATE` as the context's rate, `_SNDRAWLEN`'s queue from the context's own clock, and a start on the first gesture. An AudioWorklet without `SharedArrayBuffer` (no COOP/COEP on a static host, ADR-1066) would take the same blocks by message and report what it has played by message too, later than `currentTime` does. It is not adopted.
6. **Tests** (`scripts/web-test.sh`, in `make TARGET=wasm web-test` and the CI job `web`, with the JSPI and the Asyncify build each):
   - `conformance/files_persist.bas` runs three times in one program and prints a `--- run N` header before each run; with the argument `once` it runs once. Built with its directory under `/home/web_user` and `--args once`, its page is loaded three times in one browser profile, reloaded in between, each load after the last write-back ended: load N must print the blessed run N, which qb64pe printed over the files the runs before left (a counter, an appended log, every byte value, a directory made, a file and a directory made and removed on alternate runs).
   - SSS's check also requires `/home/web_user/.config/sss` in a kept directory.
   - SSS's mock server, built with qb64pe, listens on the container's loopback; `scripts/web-serve.py --proxy /mock/=URL` forwards the page's `/mock/` to it, so the page reaches it as its own origin. `tools/sss-http/curl_qb64_probe.bas` built for the browser must print what its qb64pe build prints against the mock, except the lines `hdrs ...` (the header buffer); those are printed in the log. `tests/http_queue_test.bas` must pass in the page.

## Consequences

- SSS in the browser keeps its settings across reloads. Its telemetry CSV, written to the launch folder `/app`, is not kept; the page starts it with `--no-telem`.
- A write-back that has not finished when the tab closes is lost: the last change made within a moment of closing may not be there next time. There is no write-back on `pagehide`, as IndexedDB's writes are asynchronous and need not finish during an unload.
- Two tabs of one page each keep their own copy in memory; whichever writes back last decides each file, and a file one tab made can be removed by the other's write-back. IDBFS compares modification times in milliseconds, so a file changed twice within one millisecond, a write-back between, keeps the first change only.
- A quota error in a write-back is not reported to the program, which sees its files in memory as usual.
- HTTP in a page differs from qb64pe's libcurl where the browser decides: another origin needs CORS (SSS's server sends none, so its telemetry and leaderboard do not reach it from a page on another origin; a CORS-enabled server or a same-origin path would), an `https:` page cannot reach `http:` URLs, every failure to get a response is 7 (libcurl tells 6, 7, 35 and others apart), the header buffer holds the browser's view of the headers (lowercase names, sorted, an `HTTP/1.1` status line whatever the protocol), and a redirect not followed ends with result 0, status 0, no headers and no body, where libcurl reports the 3xx response.
- `curl_qb64` built for the browser no longer reports "no network": its inits return handles, as in qb64pe's build with libcurl.
- The table of `curl_easy_strerror` texts follows libcurl 8.5.0. A libcurl change in the image shows in `web-test`, where the probe prints the text of codes -1 to 100 from both builds.

## Evidence

- `QBOOSTER_DEV_TARGET=emscripten scripts/dev.sh scripts/web-test.sh` (Chrome for Testing 159.0.8154.107), with JSPI and with Asyncify: `files_persist` "3 loads, each printed its run"; SSS ran 601 frames with its settings directory kept; `curl_qb64_probe` printed the qb64pe build's 190 lines but the header lines; `http_queue_test` "18 tests: 18 passed, 0 failed" (T3's longest pump 0 ms against the mock's 300 ms delay).
- `scripts/dev.sh scripts/bless.sh files_persist` (qb64pe 4.5.0); `scripts/conformance.sh files_persist` passes natively and under node.
- Sources: Emscripten 7.0.5 `src/lib/libidbfs.js` (`queuePersist`, `mount`, `getDB`, `reconcile`) and `src/lib/libfs.js` (`FS.mount` returns the mount's root); SSS `src/sys/settingsio.bas`, `sss.bas` (the settings directory), `src/sys/curl_qb64.h` (the headers), `server/` (no CORS headers) at `sss.ref`; libcurl 8.5.0 in the dev image (`curl_easy_strerror`).
