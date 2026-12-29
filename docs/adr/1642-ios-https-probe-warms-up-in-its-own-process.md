# ADR-1642: the iOS HTTPS probe warms up the trust evaluation in its own process, and records where a stall sits

- **Status:** Accepted
- **Date:** 2026-12-26
- **Related:** issue #642, #571; PR #572, #610; ADR-1521, ADR-1465

## Context

CI run 51949609529 (PR #631), job `ios`: `scripts/ios-https-test.sh` failed although its trust warm-up app had passed. The warm-up printed `warm good: attempts 1, seconds 0, curlcode 0` and each rejected chain answered 60 in its first attempt (warm-up 13 s). The probe then ended with `curlcode 28` and status 0 for exactly the first seven HTTPS transfers of the good port (`POST /fast`, `POST /fail`, `POST /nothing`, `GET /get_ok`, `GET /missing`, `POST /echo`, `GET /echo`: 5 + 5 + 5 + 10 + 10 + 5 + 10 s of limits), while every plain-HTTP transfer, and every HTTPS transfer from the eighth on (`GET https /chunked`, `/closedelim`, the redirects, the three 60 cases), matched the Linux output. The probe ran for 79 s; in the 30 passing runs of the job since #610 it ran for 12 to 30 s, and its warm-up app took 8 to 38 s.

What timed out, from that log and the per-transfer traces collected below:

- The transport was not at fault in general: plain HTTP to 127.0.0.1 and, after the stall, HTTPS to `localhost` through the same relay, worked at once.
- A 28 means the transfer's own deadline ended it (`qbrt_plat_http_poll`) while its worker thread was blocked in a call without a deadline. The two such calls of an HTTPS transfer are `getaddrinfo("localhost")` and `SecTrustEvaluateWithError` (ADR-1521). The failed run's log does not say which one: the probe printed no timing.
- The stall began after the warm-up had passed, in a different process (the warm-up is a second app), and ended by itself about 50 to 66 s later, between two transfers, with no transfer failing after it. Seven transfers in a row failing and the eighth passing is the pattern of one blocked call that the later calls of the same process queue behind, not of seven independent timeouts.

Frequency: the `ios` job ran the HTTPS test in 31 of the 52 `ci` runs from 51892605115 to 51959308212 (the others skipped the job on its path filter); 1 failed (51949609529, this one), 30 passed. The failures before the warm-up existed (#571) are recorded in ADR-1521. Run 51949609529 is the only failure since #610 merged.

Reproduction attempts (branch `diag/ios-https-642`, a macOS job that boots a device, runs the simulator tests as `ci` does and then repeats warm-up app and probe on that device, with `QBRT_HTTP_TRACE=1`): 20 repetitions in one job and 60 in each of 6 jobs; every repetition's probe output equalled the Linux output, none stalled. The per-phase times of the first 20 (400 HTTPS transfers) were: `getaddrinfo` at most 90 ms (mean 1.6 ms), handshake before the trust call at most 431 ms (the first transfer of a process; mean 21 ms), `SecTrustEvaluateWithError` at most 292 ms (mean 12.7 ms; the first evaluation of a process at most 26 ms). So the stall is a rare event of the job's device, not a per-transfer chance: the failure is not reproduced, and which of the two calls blocked is not established.

## Decision

1. **The probe warms up in its own process.** `tools/sss-http/curl_qb64_https_probe.bas` runs `WarmUp` first when given a seventh argument, `warm` (`scripts/ios-https-test.sh` gives it; the Android run of the same probe without a trusted test CA does not): a GET of `/get_ok` of the good, untrusted, mismatched and expired servers, each repeated (12 times at most, each ending at the GET's own 10 s limit) until its CURLcode is the one the probe expects (0, then 60). It prints nothing, so the output stays the Linux one; it ends the program with status 1 and `warm-up FAILED: <server>: curlcode N after 12 attempts, wanted M` when a CURLcode never comes. A blocked first evaluation of the process is then absorbed by the warm-up's attempts (up to 120 s) and not by cases of the probe, whose 5 and 10 s limits are the deadlines SSS's calls use and are not changed. The warm-up app (`ios_trust_warmup.bas`, #571) stays: it covers the stall of a just-booted device, in another process.
2. **A stall now names itself.** The backend writes one line per phase of a transfer (start, resolve, connect, TLS set-up, handshake, trust call) to stderr when `QBRT_HTTP_TRACE` is set (`runtime/backends/http/qbrt_http_mbedtls.c`, `trace`); it is unset in every program except the iOS probe. `scripts/ios-https-test.sh` sets it for the warm-up app and the probe and keeps the lines in `build/ios/https/warm.trace` and `probe.trace` (uploaded with `ios-results`). On every failure of the two it takes a stack sample of the simulator's `trustd` (`sample-trustd-*.txt`), prints the phases that took 1 s or more (`scripts/ios-trace-gaps.sh`, which also lists a call that never returned) and saves the simulator's `trustd`, `mDNSResponder` and `nsurlsessiond` log of the last 10 minutes as `simlog.txt` (its last 20,000 lines, since the stall is at the end). (Until 2026-12-29 it did so only when the output differed from the oracle, see the addendum.) The next occurrence therefore shows whether name resolution or the trust call blocked.

The hypothesis behind 1 (a blocked evaluation is per process, and the probe's process was the one that blocked) rests on the pattern above and on #571's records of evaluations that never returned; it is not proven, and 2 exists to prove or refute it.

## Consequences

- If the stall is in the probe's process and ends within the warm-up's 120 s, the job passes with the probe's time raised by the stall; if a stall outlasts 120 s, or sits in the path 1 does not cover, the job still fails, now with the trace.
- A broken HTTPS path still fails the job: the warm-up exits 1 when the good chain does not give 0 or a rejected chain does not give 60 (run against a closed port, the qbooster build of the probe printed `warm-up FAILED: good: curlcode 7 after 12 attempts, wanted 0` and exited 1), and the 323 lines of the probe, the four explicit 60 checks and the diff against qb64pe are unchanged.
- Only the iOS test gives the probe `warm`; every other run (qb64pe on Linux, the host backends, Android) is unchanged (`scripts/sss-http-test.sh`: 323 lines the same for qb64pe and qbooster, builtin mock included; an Android run with `warm` and no trusted test CA fails the warm-up, which the first push of this change did).
- No retry of the test and no change of a deadline was made: the transfer deadlines are the ones ADR-1521 measured (a stalled transfer ends within 100 ms of its limit).

## Evidence

- CI run 51949609529, job `ios`, artifact `ios-results` (`build/ios/https/probe.log`: seven consecutive `curlcode 28` on the good port, then matching output); 31 runs listed above, from `ci-log RUN --job ios --grep 'probe ran for|warm good'`.
- Diagnostic runs 51965698385 (script not executable, nothing run), 51966855928 and 51972322357 of `.github/workflows/diag-ios-642.yml` on `diag/ios-https-642`; the branch is deleted after the merge.
- `scripts/dev.sh scripts/sss-http-test.sh` with the new probe: PASS, probe output identical for qb64pe and qbooster.

## Addendum 2026-12-29: two more occurrences

- Run 52322766920, attempt 1: the warm-up app failed. The good chain got no answer in 12 attempts over 120 s. The app ran without the trace, so the blocking phase is not known.
- Run 52433324687, attempt 1: the probe failed after both warm-ups had passed. Its trace names the phase: in all four cases whose chain is to be rejected `SecTrustEvaluateWithError` had been called and did not return before the transfer's limit. Name lookup, connect and handshake were normal. The same process had 19 evaluations answered before, the same three rejected chains among them.
- So the hypothesis behind decision 1, a stall of the first evaluation of a process, does not hold for the third occurrence, and the warm-up cannot prevent it. Why the call blocks is open (#642).
- Neither run saved `trustd`'s log: the test ended at the failed warm-up and at the check of the four `(60)` cases before it came to that part. Both now leave the evidence of decision 2.
