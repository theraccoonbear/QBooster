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

As ADR-1505 (HTTP/1.1 only, no proxy variables, no connection reuse). Additionally, a host name that is an IP literal is judged by the OS's rules for it. The evaluation runs with `SecTrustSetNetworkFetchAllowed(trust, false)` (#571): `SecTrustEvaluateWithError` is a blocking call into trustd that the transfer's deadline cannot interrupt, and when it waited on external data (missing intermediates, revocation data) it stalled consecutive HTTPS transfers of the simulator probe until their timeouts (curlcode 28; CI runs 51792684876 and 51808526656, where the job's HTTPS step took 79 s against 35 s in the passing run 51797397725). A server must therefore send every intermediate of its chain, as for libcurl on Linux with Mbed TLS or OpenSSL, which fetch nothing either. The probe's stalls were not reproduced outside CI: the evidence is the pattern of the failures, and the change is judged by the `ios` job's step time and the absence of further 28s.

## Consequences

- The iOS app can make HTTPS calls to any server whose chain the device trusts, with no file of roots in the app, and its roots follow the OS's updates.
- Size and evidence: see below.
- The device is not exercised in CI: the simulator uses the same Security.framework on the host. A person's check on a device is on #360.

## Evidence

- CI run 51627579098, job `ios` (macOS runner, Xcode's clang, `-Werror`): the backend, Mbed TLS and `qbrt_http_trust_apple.c` compile for the simulator and the device with no warning (the first run stopped on a redefined `_DARWIN_C_SOURCE`, fixed). `scripts/ios-https-test.sh`: the probe app's `otool -L` names only `/usr/lib` and `/System/Library` libraries, with Security.framework and CoreFoundation among them; its 323 lines are identical to qb64pe's build on Linux, including 60 for the untrusted CA, the name mismatch and the expired certificate, which the script also checks by name. SSS's playthrough and tutorial runs in the simulator still give the qb64pe milestones.
- Security properties, in the code: the policy is `SecPolicyCreateSSL(true, name)` with the URL's host, so a certificate valid for another name gives 60 (the mismatch case); `system_trusts` is called in `tls_handshake` after the handshake and before `build_request`, and a redirect to another host goes through connect and `tls_handshake` again with that host; no chain, a chain cut at 16, an empty host or any error from `SecTrustEvaluateWithError` is not trusted. No test follows a redirect to a different host: SSS's GET never follows redirects.
- Size: the `sss-ios-unsigned-ipa` artifact is 4,884,246 bytes against 4,712,920 on `main`'s run 51621860642: +171,326 (+3.6%).
