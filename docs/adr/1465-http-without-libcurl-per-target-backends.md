# ADR-1465: HTTP(S) without libcurl: a loopback HTTPS test against qb64pe, and per-target backends

- **Status:** Accepted
- **Date:** 2026-12-17
- **Related:** issue #465; ADR-1048, ADR-1059, ADR-1067, ADR-1083, ADR-1343

## Context

The objective is that SSS plays everywhere as one file with no run-time dependencies other than the OS's own libraries. What SSS needs from the network is its REST calls over HTTP and HTTPS (telemetry and leaderboard through `curl_qb64`), not any particular library. ADR-1059 made HTTP a build option backed by libcurl, so no shipped native build had it. Issue #465 is the plan: one backend per target behind `platform.h` section 5, each checked against what qb64pe's libcurl gives.

## Decision: the HTTPS loopback test

`scripts/sss-http-test.sh` (CI job `sss-http`, dev image) gains an HTTPS half. Its expected output is never written by hand: it is the output of a qb64pe-built program, as for the plain-HTTP probe (ADR-1059 item 5).

1. **Test CA in the dev image.** `tools/container/install-test-ca.sh` generates a CA with the image's `openssl` and adds it to the system store with `update-ca-certificates`, so qb64pe's libcurl and every backend under test find it where they find the public roots on a user's machine. The CA key stays in `/opt/qbooster-test-ca`, readable by any uid, because the test signs its server certificates as the caller's uid. The key exists only inside the container image; the host's store is not touched. The image also gains `libssl-dev` for the relay.
2. **Per-run certificates.** `scripts/sss-https-certs.sh` writes four, with `openssl`: `good` (signed by the test CA, names `localhost` and `127.0.0.1`), `mismatch` (signed by it, name `other.invalid`), `expired` (signed by it, valid only on 2020-01-01), `untrusted` (signed by a second CA in no store).
3. **The relay.** `tools/sss-http/tls_relay.c`, linked against the image's OpenSSL, listens on one plain port and one TLS port per certificate. It is a test tool whose TLS is independent of every backend under test. It offers no ALPN, so both builds speak HTTP/1.1 and the known HTTP/2 difference of #465 is not exercised. It answers the scenario routes itself (`/echo`, `/redirect/N`, `/to-https/N`, `/chunked`, `/closedelim`, `/empty`, `/truncated`) and passes every other request to SSS's mock, whose answer returns unchanged, so `/fast`, `/fail`, `/slow/N` and the rest come from the mock.
4. **The probe.** `tools/sss-http/curl_qb64_https_probe.bas` makes SSS's POST and GET calls against those servers. Each shows the setup result, the CURLcode, the status, and the body and header buffers byte for byte, for: HTTPS POST and GET answered 200, 404, and 500 with fail-on-error (22); the request as sent; chunked and close-delimited bodies; a truncated body; redirects (a chain of 3, 30 and 31, `http` to `https`, a POST), which are all not followed, see the finding below; an empty reply (52); a timeout (28); an untrusted CA, a name mismatch and an expired certificate (60); TLS to a plain port (35); a closed port (7); a name that does not resolve (6).
5. **The check.** The qb64pe build and the qbooster build must print the same. The dev image runs it as the plain probe does.

## Consequences

- A backend is accepted when its probe output equals qb64pe's. The macOS and Windows jobs take the qb64pe output from the Linux job (it is the oracle); they cannot build qb64pe programs themselves.
- The dev image changes (a new layer and `libssl-dev`), so it rebuilds once.
- WinHTTP differs from libcurl in two ways no call can remove, so the Windows job (`scripts/sss-https-host-test.sh`) compares around them and says so: the request as WinHTTP writes it (the `/echo` cases are printed, not compared), and the order of a response's headers (WinHTTP's `WINHTTP_QUERY_RAW_HEADERS_CRLF` gives `Connection`, the framing headers, then the rest, not the received order, as the first CI run showed against the relay's `Content-Type`, `Content-Length`, `Connection`). The compared header lines are put in alphabetical order after the status line on both sides (`scripts/sss-https-echo-filter.awk`, `sort=1`). Every other line, including the CURLcodes, statuses and bodies, is compared byte for byte.
- Known differences stay documented, not tested byte for byte: HTTP/1.1 only where a backend lacks HTTP/2; proxy environment variables ignored; which pieces are dropped when a body overflows the 32 KiB buffer.

## Finding: SSS's GET never follows a redirect

The probe's redirect cases showed qb64pe's build returning the 302 itself, with status 302 and CURLcode 0, where the qbooster runtime followed the chain (and ended with 47 after 30 redirects). `src/sys/curl_qb64.h` in SSS sets option number 80 in `qb64_http_get` under the comment `CURLOPT_FOLLOWLOCATION`; 80 is `CURLOPT_HTTPGET`, and `CURLOPT_FOLLOWLOCATION` is 52. The qbooster runtime took the comment's meaning. `runtime/lib/qbrt_lib_curl.c` now matches the build: a GET sets no follow flag. Consequences:

- CURLcode 47 cannot occur through `curl_qb64`, and `follow_redirects` in `platform.h` section 5 is not exercised by SSS's calls, so no probe case can check a backend's redirect following. A backend still implements it as `platform.h` says.
- The call in SSS is a defect (it was meant to follow). Fixing it there changes SSS's behaviour and its oracle build; that is a separate change in SSS, tracked as its own issue.
