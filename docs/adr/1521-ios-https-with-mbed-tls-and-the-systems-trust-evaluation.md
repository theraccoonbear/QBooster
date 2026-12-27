# ADR-1521: iOS HTTP and HTTPS from sockets and Mbed TLS, the server's chain judged by Security.framework

- **Status:** Accepted
- **Date:** 2026-12-24
- **Related:** issue #521, #465; ADR-1048, ADR-1059, ADR-1073, ADR-1465, ADR-1505, ADR-1509

## Context

#465 requires SSS's telemetry and leaderboard calls (REST over HTTPS) to work in every shipped build, as one file with no dependency beyond the OS's own libraries. The iOS app (ADR-1073) had `HTTP=none`: the Makefile rejected any other value for `TARGET=ios`. iOS offers no public libcurl, and no file of root certificates: the system's roots are reachable only through Security.framework, which evaluates a chain (`SecTrust`) and does not list them.

Two routes were weighed.

- **NSURLSession** (Foundation, Objective-C). It is the OS's own stack, with HTTP/2, proxies and the system's trust. Against it: it would be a second implementation of the five calls, in another language, that cannot be compiled or run outside macOS, so it could not share the probe's evidence with the Linux and Android backends. It adds headers the program did not ask for (`User-Agent`, `Accept-Language`, `Accept-Encoding`) that the request-echo cases of the probe would show, hands the program decoded and re-assembled responses (the header block is a dictionary, not the bytes the server sent, and redirects, `Content-Length` and chunking are not visible), and App Transport Security applies to it: the probe's plain-HTTP loopback cases would need an Info.plist exception, which a shipped app must not carry.
- **Mbed TLS with Security.framework trust** (chosen). The transport is ADR-1505's backend unchanged: its HTTP/1.1 client, its CURLcode results, its parser. Only the question "is this chain trusted for this host" differs, and on iOS it is answered by `SecTrustEvaluateWithError`, a C function. The same probe output as qb64pe's libcurl build is the test on every platform. Raw sockets are not subject to App Transport Security, so no Info.plist exception is needed in the shipped app or the probe.

## Decision

1. **`make TARGET=ios` builds `libqbrt-mbedtls.a` by default** (`HTTP=mbedtls`; `HTTP=none` stays available). The Mbed TLS objects and the backend are those of ADR-1505, compiled by Xcode's clang with the project's flags. A program that makes no HTTP call links none of them.
2. **The backend has one compile-time difference on iOS** (`SYSTEM_TRUST`, in `qbrt_http_mbedtls.c`): it reads no root file, and sets the verification mode of Mbed TLS to none, so the handshake proves only that the server holds the private key of the certificate it sent. Before a byte of the request is written, the chain the server sent (`mbedtls_ssl_get_peer_cert`, leaf first, at most 16 certificates) is handed to `qbrt_http_apple_trust` (`runtime/backends/http/qbrt_http_trust_apple.c`), which builds a `SecTrust` with `SecPolicyCreateSSL(true, host)` for the host name of the URL and evaluates it with `SecTrustEvaluateWithError`. A chain the OS does not trust ends the transfer with 60, as a failed verification does on Linux. The OS decides the roots, the dates, key usage and the host name, and a user's or an MDM's trust settings apply.
3. **Socket differences.** Darwin has no `MSG_NOSIGNAL`: each socket gets `SO_NOSIGPIPE`. The backend defines `_DARWIN_C_SOURCE` there.
4. **Link.** `-framework Security -framework CoreFoundation` are added to the program's libraries for `TARGET=ios`. Both are system frameworks (`scripts/ios-https-test.sh` checks that `otool -L` of the app names only `/usr/lib` and `/System/Library`, and Security.framework).
5. **Test.** `scripts/ios-https-test.sh --oracle FILE` (CI job `ios`, after `sss-http`) builds `tools/sss-http/curl_qb64_https_probe.bas` as a simulator app, trusts the throwaway test CA in the simulator device's own keychain (`xcrun simctl keychain UDID add-root-cert`), runs the probe against `tools/sss-http/tls_relay.c` with its built-in mock on the host's loopback, and requires output identical to the file the Linux job's qb64pe build wrote (ADR-1465). It covers untrusted CA, name mismatch and expiry (all 60).
6. **No App Transport Security exception** is in any Info.plist (`scripts/ios-build.sh` writes none).

## Differences from libcurl, inherent or accepted

As ADR-1505 (HTTP/1.1 only, no proxy variables, no connection reuse). Additionally, a host name that is an IP literal is judged by the OS's rules for it. The evaluation runs with `SecTrustSetNetworkFetchAllowed(trust, false)` (#571): `SecTrustEvaluateWithError` is a blocking call into trustd that the transfer's deadline cannot interrupt, and when it waited on external data (missing intermediates, revocation data) it stalled consecutive HTTPS transfers of the simulator probe until their timeouts (curlcode 28; CI runs 51792684876 and 51808526656, where the job's HTTPS step took 79 s against 35 s in the passing run 51797397725). A server must therefore send every intermediate of its chain, as for libcurl on Linux with Mbed TLS or OpenSSL, which fetch nothing either. That setting did not remove the stalls (run 51860620518, #596 closed as a duplicate of #571); the cause found afterwards is in the next section.

## The simulator's trust daemon stalls after a boot (#571)

Evidence, from the diagnostic branch `diag/ios-https-571` (instrumentation around connect, handshake and `SecTrustEvaluateWithError`; the probe repeated on freshly created and booted simulator devices within one job):

- A rejected chain is judged in 1 to 100 ms once trustd answers (runs 51864160441, 51865649826, 51871729248). Rejection itself is not slow, and the transfers do not wait on a network of their own.
- On a freshly booted device the first evaluations block: the first one to three HTTPS transfers of the probe ended at their 5 s limit (curlcode 28) in 3 of 4 runs of 51865649826, and the first evaluation of an untrusted chain took up to 4.8 s in 51864160441.
- In run 1 of 51871729248 the evaluations of all four rejected chains began and none returned during the probe, so each ended with 28 where the probe requires 60: the failure of run 51860620518 (PR #593), reproduced. The evaluation is a blocking call into trustd, so the transfer's deadline ends the transfer (28) while the evaluation is still pending.
- trustd's log shows it setting up its networking background session (`com.apple.trustd.networking.background`, `validupdate`) through nsurlsessiond after the first request. The window of its log for the stalled evaluations was not captured, so this is the likely cause, not a proven one.
- With the warm-up below, in run 51881363088 (5 fresh devices) the good chain needed 1 to 14 s and 1 to 2 attempts to answer, and each rejected chain then answered 60 at once, in the first attempt; the probe's four 60 cases passed every time.

The transfer's deadline is honoured while the evaluation blocks: `qbrt_plat_http_poll` ends a transfer with 28 once its deadline has passed whatever the worker thread is doing, and the worker's later result is dropped. The timings of the stalled runs: in run 1 of 51871729248 the evaluations of the four rejected chains never returned, and the probe's next transfer started 10005 ms after the GET with a 10000 ms limit, 5005 ms after the POST with 5000 ms, 10001 ms after the next GET; the first two stalled transfers of run 3 of 51865649826 (limits 4898 and 4983 ms from their start) were followed by the next ones 4988 and 4988 ms after, 90 and 5 ms past their limits. No stalled transfer ended more than 100 ms past its limit, the probe's own polling and set-up of the next transfer included. A stalled worker thread stays blocked in trustd until it answers (detached, holding its transfer's buffers), so a program is told 28 on time and the resources are freed later. `ios_trust_warmup.bas` fails when an attempt of its GET (10 s limit) takes over 12 s.

On a device trustd runs long before an app asks; the stall belongs to a just-booted simulator. A program on a device that makes its first HTTPS call within seconds of a boot may still see a timeout, which is the transfer's own deadline working as documented.

Fix: `scripts/ios-https-test.sh` runs `tools/sss-http/ios_trust_warmup.bas` as a second app before the probe. It fetches a good chain and each rejected chain (12 attempts at most each) until each ends as the probe expects (0, then 60), prints the attempts and seconds, and fails the job when trustd never answers, which is the check that catches a persistent stall. The `simctl keychain add-root-cert` call is retried for the same reason (one run of 51881363088 stopped there, with a single attempt of 60 s).

## Consequences

- The iOS app can make HTTPS calls to any server whose chain the device trusts, with no file of roots in the app, and its roots follow the OS's updates.
- Size and evidence: see below.
- The device is not exercised in CI: the simulator uses the same Security.framework on the host. A person's check on a device is on #360.

## Evidence

- CI run 51627579098, job `ios` (macOS runner, Xcode's clang, `-Werror`): the backend, Mbed TLS and `qbrt_http_trust_apple.c` compile for the simulator and the device with no warning (the first run stopped on a redefined `_DARWIN_C_SOURCE`, fixed). `scripts/ios-https-test.sh`: the probe app's `otool -L` names only `/usr/lib` and `/System/Library` libraries, with Security.framework and CoreFoundation among them; its 323 lines are identical to qb64pe's build on Linux, including 60 for the untrusted CA, the name mismatch and the expired certificate, which the script also checks by name. SSS's playthrough and tutorial runs in the simulator still give the qb64pe milestones.
- Security properties, in the code: the policy is `SecPolicyCreateSSL(true, name)` with the URL's host, so a certificate valid for another name gives 60 (the mismatch case); `system_trusts` is called in `tls_handshake` after the handshake and before `build_request`, and a redirect to another host goes through connect and `tls_handshake` again with that host; no chain, a chain cut at 16, an empty host or any error from `SecTrustEvaluateWithError` is not trusted. No test follows a redirect to a different host: SSS's GET never follows redirects.
- Size: the `sss-ios-unsigned-ipa` artifact is 4,884,246 bytes against 4,712,920 on `main`'s run 51621860642: +171,326 (+3.6%).
