# ADR-1520: Android HTTP and HTTPS from sockets and the vendored Mbed TLS, roots from Android's system store

- **Status:** Accepted
- **Date:** 2026-12-24
- **Related:** issue #520, #465; ADR-1048, ADR-1059, ADR-1072, ADR-1465, ADR-1505, ADR-1509

## Context

#465 requires SSS's telemetry and leaderboard calls (REST over HTTPS) to work in every shipped build, as one file with no dependency beyond the OS. The Android APK (ADR-1072) was built against `libqbrt.a` with `qbrt_http_none.c`, and its manifest had no `INTERNET` permission, so `curl_qb64` failed fast. Android has no public libcurl for apps. Its Java stack (`HttpURLConnection`, over JNI) would be a second implementation of the five calls. ADR-1505's backend is plain C over sockets, bionic provides `getaddrinfo`, `poll` and pthreads, and Android keeps its roots as PEM files, so the backend needs only the right places to look.

## Decision

1. **Android builds link `libqbrt-mbedtls.a`.** `scripts/android-build.sh` builds it per ABI with the NDK's clang and the project's flags (`HTTP=mbedtls`), and links it in place of `libqbrt.a`. `--http none` keeps the old build. No new dependency: Mbed TLS is ADR-1505's vendored copy. A program that makes no HTTP call links none of it.
2. **Root certificates** (`runtime/backends/http/qbrt_http_mbedtls.c`, `__ANDROID__`): `SSL_CERT_FILE` and `SSL_CERT_DIR` replace the defaults as on Linux; otherwise the first of the directories `/apex/com.android.conscrypt/cacerts` (Android 14 and later, updated with the system's conscrypt module) and `/system/etc/security/cacerts` that yields a certificate is read, every file in it. Android's files are named `HASH.0` and are PEM (followed by a text dump, which the parser skips); they are not c_rehash links, so the Linux rule that skips hash-named entries does not apply there. There is no file bundle. With none found the result is 77, as on Linux. User-installed CAs are not read (an app targeting API 24 or later does not trust them by default either).
3. **The manifest** asks for `android.permission.INTERNET` (`@INTERNET@` in `AndroidManifest.xml`, filled by the script unless `--http none`). Android's cleartext-traffic policy governs the Java stack only; sockets are not subject to it.
4. **Test.** `scripts/android-emu-test.sh --https` (CI job `android`) builds the HTTPS probe of ADR-1465 as an APK and runs it in the emulator against `tools/sss-http/tls_relay.c` on the host, reached through `adb reverse`, with qb64pe's build of the same probe against the same relay as the oracle. The output must be identical (a) with the test CA given by `SSL_CERT_FILE`, (b) with it given by `SSL_CERT_DIR` in Android's layout (`HASH.0`, certificate then text dump), and (c) with neither override the system store of the image must load: the transfer to the trusted server ends with 60, never 77.

## Differences from libcurl

As ADR-1505. Android's own system proxy and its network security configuration are not consulted.

## Consequences

- The APK grows by Mbed TLS's share (see Evidence); a program without HTTP is unchanged.
- A person confirms on a real phone: install the nightly APK (a `main` build, which embeds `SSS_DB_URL` and `SSS_DB_KEY`), finish a game with telemetry on and look for the session, with the Android target, in the Worker's database; or open the leaderboard screen.

## Evidence

- CI run 51614669126, job `android` (emulator: AOSP android-34 x86_64, KVM, no upstream network): the NDK builds Mbed TLS and the backend for both ABIs with no warning; the HTTPS probe's 323-line output differs from qb64pe's in two lines only, in the two unresolved-host cases, where the emulator's resolver times out (28) instead of answering "no such host" (6); every other line, including 60 for untrusted CA, name mismatch and expiry, 22, 28 for the slow case, 35, 52, 7, is equal, with `SSL_CERT_FILE` and with `SSL_CERT_DIR` in Android's layout. With neither override the system store of the image loaded: the trusted-CA transfer ended with 60, not 77 (so Mbed TLS parses the image's `HASH.0` files). SSS's playthrough still gives the qb64pe milestones (58 lines).
- Because the CI emulator has no DNS upstream, `scripts/android-emu-test.sh --https` reads curlcode 28 in the two unresolved-host cases as 6 and compares everything else exactly. On a device with a network the result is 6 from bionic's resolver; that is the one case this test cannot show.
- Size: the `sss-apk` artifact (both ABIs, zipped) is 10,534,856 bytes against 10,136,530 on `main`'s run 51604095012: +398,326 (+3.9%).
