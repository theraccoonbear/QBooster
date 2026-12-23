# ADR-1509: HTTP is on by default where the OS has a backend: macOS and Windows

- **Status:** Accepted
- **Date:** 2026-12-23
- **Related:** issues #509, #465, #505; ADR-1048, ADR-1059, ADR-1343, ADR-1462, ADR-1465, ADR-1486

## Context

SSS's telemetry and leaderboard need HTTP(S) in every shipped build, as a single file with no run-time dependency beyond the OS's own libraries (#465). ADR-1059 made HTTP an opt-in build (`make HTTP=curl`; item 2: the default is `HTTP=none`; item 4: without HTTP `curl_qb64` fails fast) and ADR-1343's HTTP row follows it. ADR-1462 shipped the macOS and Windows downloads with `HTTP=none`. ADR-1465 added the HTTPS loopback test, and per-target backends have since been checked against qb64pe's output by it:

- macOS: `qbrt_http_curl.c` linked with `-lcurl` against the SDK. The CI job `http-macos` printed `otool -L` of the probe as `/usr/lib/libcurl.4.dylib` and `/usr/lib/libSystem.B.dylib`, and the probe's 323 lines equalled qb64pe's.
- Windows: `qbrt_http_winhttp.c` (WinHTTP, Schannel). The CI job `http-windows` compares the probe with qb64pe's output, except for the two differences recorded in ADR-1465.

## Decision

1. **The default of `HTTP` follows the host, for `TARGET=native`:** `winhttp` where the compiler is MinGW-w64, `curl` on macOS, `none` elsewhere (Linux, until its backend lands: #505). Every other `TARGET` has `HTTP=none` as before; the browser has `fetch` (ADR-1067). `HTTP=none`, `HTTP=curl` and `HTTP=winhttp` given on the command line win. This supersedes ADR-1059 item 2 for macOS and Windows and ADR-1343's HTTP row (updated there).
2. **On macOS `HTTP=curl` links the SDK's libcurl** (`-lcurl`, no `pkg-config`), never a Homebrew one that `pkg-config` could name, so the program names `/usr/lib/libcurl.4.dylib` of the OS.
3. **Without HTTP, ADR-1059 item 4 stands:** the inits return 0 and the rest fails fast with `qbrt: not implemented: curl_qb64 curl_multi_perform (no network on this backend)`. `conformance/failfast/curl_no_network.bas` tests that path, so it is a case with `' requires: no-http`. `scripts/conformance.sh` adds the property `no-http` to the host's when the runtime it links (`make print-libs`) is not the curl or the winhttp one, and a failfast case honours `' requires:` as any case does (ADR-1036): on the Linux reference, which has no HTTP, every such case must run; on macOS and Windows it is skipped, because there the same program reaches a backend.
4. **A desktop download must have HTTP.** `scripts/single-binary-check.sh` still requires the OS's libraries only, with `winhttp.dll` added to the Windows list, and now also fails when the macOS download does not name `/usr/lib/libcurl.4.dylib` or the Windows download does not name `winhttp.dll`. Its listing goes to the step summary, so the libraries of each download are readable per CI run.
5. **The SSS downloads reach the Worker on `main` builds.** `macos-sss.sh` and `windows-sss.sh` build through `make sss-game`, which takes the default of item 1, and `ci.yml` gives those steps `SSS_DB_URL` and `SSS_DB_KEY` on every event but `pull_request` (ADR-1486). A person confirms it, on the artifact of a `main` run (`sss-macos-arm64`, `sss-windows-x86_64`):
   - `otool -L sss` on macOS names `/usr/lib/libcurl.4.dylib`; `objdump -p sss.exe` on Windows names `winhttp.dll` (also the step summary of `single-binary-check.sh`);
   - `strings` of the executable shows the Worker's URL (the `DB_URL` line of the embedded `assets/.env`), which a pull request's artifact does not hold;
   - run it, finish a game with telemetry on (no `--no-telem`), and the Worker's log or database shows the request, or the leaderboard screen shows the scores the Worker returns. This is a person's check; CI has no access to the Worker.

## Consequences

- Programs built on macOS and Windows link libcurl or WinHTTP by default. A program that never calls HTTP links neither archive member, though the macOS linker still records the dylib.
- The macOS and Windows jobs now build and test every case against a runtime with HTTP. Cases that make no HTTP call are unaffected.
- The Linux backend (#505) turns the Linux default on in its own change, together with the `no-http` case's reference-host handling.
- `HTTP=none` stays available on every host as an explicit opt-out.

## Evidence

- `http-macos` (run 51355684791 on `feat/https-macos-465`): `otool -L` of the probe as above; probe output equal to qb64pe's, 323 lines; the job took 81 s, with time limits on the trust commands.
- `scripts/conformance.sh` header and `case_failfast`; `Makefile` HTTP section.
