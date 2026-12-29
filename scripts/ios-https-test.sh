#!/usr/bin/env bash
# The HTTPS probe in the iOS Simulator (docs/adr/1521-*.md): tools/sss-http/curl_qb64_https_probe.bas
# built by scripts/ios-build.sh with the Mbed TLS backend and the system's trust evaluation
# (Security.framework), installed on the booted simulator device and run by scripts/ios-run.sh
# against tools/sss-http/tls_relay.c with its built-in copy of the mock's routes, on the host's
# loopback (the simulator shares the host's network). Its output must equal the file the Linux
# job's qb64pe build wrote (build/sss-http/https-probe-oracle.txt, the artifact sss-http-oracle).
# Before the probe, tools/sss-http/ios_trust_warmup.bas runs as a second app until the simulator's
# trust daemon answers a good and each rejected chain as expected (#571, docs/adr/1521-*.md).
#
# The probe warms up the trust evaluation in its own process too, and runs with QBRT_HTTP_TRACE=1:
# its per-phase trace is kept as probe.trace, as the warm-up app's is as warm.trace. Every failure of the
# two prints the long phases, takes a stack sample of the simulator's trustd (sample-*.txt) and saves the
# simulator's trust-related log as simlog.txt (docs/adr/1642-*.md, #642).
#
# usage: QBOOSTER_IOS_DEVICE=UDID scripts/ios-https-test.sh --oracle FILE
#
# The test CA is made here and added to the simulator device's trusted roots
# (`xcrun simctl keychain UDID add-root-cert`, the simulator's own keychain, not the Mac's), as a
# public root is trusted. Needs OpenSSL 3 or later with its headers (OPENSSL_PREFIX, else
# Homebrew's openssl@3), GNU timeout, and `make` built (build/qbooster). Every program runs under
# a time limit with stdin from /dev/null; outputs go under build/ios/https/. Same ports as
# scripts/sss-http-test.sh (QBOOSTER_HTTP_PORT, default 18752), because the request echo shows them.
set -uo pipefail

ROOT=$(cd "$(dirname "$0")/.." && pwd -P)
CC=${CC:-cc}
PORT=${QBOOSTER_HTTP_PORT:-18752}
RUN_TIMEOUT=${QBOOSTER_RUN_TIMEOUT:-600}
OUT="$ROOT/build/ios/https"

die() { echo "ios-https-test: $*" >&2; exit 2; }

[ "${1:-}" = --oracle ] && [ -n "${2:-}" ] || die "usage: scripts/ios-https-test.sh --oracle FILE"
ORACLE=$(cd "$(dirname "$2")" && pwd -P)/$(basename "$2")
[ -s "$ORACLE" ] || die "no oracle output in $ORACLE"
DEV=${QBOOSTER_IOS_DEVICE:-}
[ -n "$DEV" ] || die "QBOOSTER_IOS_DEVICE must name a booted simulator device"

cd "$ROOT" || exit 2
if [ -z "${OPENSSL_PREFIX:-}" ] && command -v brew >/dev/null 2>&1; then
    OPENSSL_PREFIX=$(brew --prefix openssl@3 2>/dev/null || true)
fi
if [ -n "${OPENSSL_PREFIX:-}" ]; then
    export PATH="$OPENSSL_PREFIX/bin:$PATH"
    SSL_FLAGS="-I$OPENSSL_PREFIX/include -L$OPENSSL_PREFIX/lib"
else
    SSL_FLAGS=
fi
openssl version | grep -q -E '^OpenSSL [3-9]\.|^OpenSSL [1-9][0-9]+\.' || die "OpenSSL 3 or later is needed: $(openssl version)"

rm -rf "$OUT"
mkdir -p "$OUT"

relay_pid=
cleanup() {
    [ -z "$relay_pid" ] || kill "$relay_pid" 2>/dev/null
    [ -z "$relay_pid" ] || wait "$relay_pid" 2>/dev/null
    relay_pid=
}
trap cleanup EXIT
trap 'exit 130' INT TERM

echo "==> test CA, certificates, relay"
tools/container/install-test-ca.sh --no-install "$OUT/ca" >/dev/null || die "CA generation failed"
QBOOSTER_TEST_CA_DIR="$OUT/ca" scripts/sss-https-certs.sh "$OUT/certs" >/dev/null || die "certificate generation failed"
# shellcheck disable=SC2086
timeout 120 "$CC" -Wall -Wextra -O1 $SSL_FLAGS -o "$OUT/tls_relay" tools/sss-http/tls_relay.c -lssl -lcrypto \
    </dev/null >"$OUT/relay-build.log" 2>&1 || { head -n 20 "$OUT/relay-build.log" >&2; die "cc failed for tls_relay"; }
if grep -q . "$OUT/relay-build.log"; then
    head -n 20 "$OUT/relay-build.log" >&2
    die "tls_relay's C compile printed warnings"
fi
# the simulator's security daemons may still be starting (#571): retry before giving up
trusted_ca=0
for _ in 1 2 3 4; do
    timeout 120 xcrun simctl keychain "$DEV" add-root-cert "$OUT/ca/ca.crt" </dev/null && { trusted_ca=1; break; }
done
[ "$trusted_ca" -eq 1 ] || die "could not trust the test CA in the simulator"

echo "==> probe app: qbooster, the Mbed TLS backend and Security.framework"
app=$(scripts/ios-build.sh --name httpsprobe -o "$OUT/httpsprobe.app" tools/sss-http/curl_qb64_https_probe.bas | tail -n 1) ||
    die "scripts/ios-build.sh failed"
timeout 300 xcrun simctl install "$DEV" "$app" </dev/null || die "simctl install failed"
echo "==> trust warm-up app"
warm=$(scripts/ios-build.sh --name trustwarm -o "$OUT/trustwarm.app" tools/sss-http/ios_trust_warmup.bas | tail -n 1) ||
    die "scripts/ios-build.sh failed for the warm-up"
timeout 300 xcrun simctl install "$DEV" "$warm" </dev/null || die "simctl install failed for the warm-up"

# the libraries and frameworks the app names: the OS's own only (#465), Security.framework among them
otool -L "$app/httpsprobe" | tail -n +2 | awk '{print $1}' >"$OUT/otool.txt"
echo "    otool -L:"
sed 's/^/      /' "$OUT/otool.txt"
if grep -v -e '^/usr/lib/' -e '^/System/Library/' "$OUT/otool.txt" | grep -q .; then
    die "the app names a library that is not the OS's: $(grep -v -e '^/usr/lib/' -e '^/System/Library/' "$OUT/otool.txt" | head -n 3 | tr '\n' ' ')"
fi
grep -q '/Security.framework/' "$OUT/otool.txt" || die "the app does not link Security.framework"

P0=$((PORT + 2)) PG=$((PORT + 3)) PU=$((PORT + 4)) PM=$((PORT + 5)) PE=$((PORT + 6))
timeout 600 "$OUT/tls_relay" --builtin-mock --good-port "$PG" --max-secs 580 \
    --listen "plain:$P0" \
    --listen "tls:$PG:$OUT/certs/good.crt:$OUT/certs/good.key" \
    --listen "tls:$PU:$OUT/certs/untrusted.crt:$OUT/certs/untrusted.key" \
    --listen "tls:$PM:$OUT/certs/mismatch.crt:$OUT/certs/mismatch.key" \
    --listen "tls:$PE:$OUT/certs/expired.crt:$OUT/certs/expired.key" \
    </dev/null >"$OUT/relay.out" 2>"$OUT/relay.err" &
relay_pid=$!
ready=0
for _ in $(seq 1 50); do
    grep -q ready "$OUT/relay.out" 2>/dev/null && { ready=1; break; }
    kill -0 "$relay_pid" 2>/dev/null || break
    sleep 0.1
done
[ "$ready" -eq 1 ] || { head -n 5 "$OUT/relay.out" "$OUT/relay.err" >&2; die "tls_relay not ready"; }

cd "$OUT" || exit 2
# Where a stall sits, for the artifact (#642). The sample comes first: it is worth something only while the
# stall lasts. The device's daemons are processes of the host, started from the runtime's root.
stall_evidence() { # TRACE
    local pid pids
    # the path of the runtime can have a space in it
    pids=$(ps -axo pid=,command= | awk '/\/RuntimeRoot\/.*\/trustd( |$)/ { print $1 }')
    [ -n "$pids" ] || echo "ios-https-test: no trustd of a simulator is running"
    for pid in $pids; do
        timeout 60 sudo -n sample "$pid" 2 -file "$OUT/sample-trustd-$pid.txt" </dev/null >/dev/null 2>&1 ||
            echo "ios-https-test: no stack sample of trustd ($pid)"
    done
    echo "ios-https-test: phases of the transfers that took 1 s or more ($1):"
    "$ROOT/scripts/ios-trace-gaps.sh" "$1" | head -n 40
    # the last lines, not the first: the stall is at the end, and one busy client of trustd fills thousands
    timeout 120 xcrun simctl spawn "$DEV" log show --last 10m --style compact \
        --predicate 'process == "trustd" OR process == "mDNSResponder" OR process == "nsurlsessiond"' \
        </dev/null 2>&1 | tail -n 20000 >simlog.txt
}
# trustd answers nothing for a while after a simulator boots (#571), and a SecTrust evaluation cannot
# be interrupted: the probe's transfers that wait on it end with 28 where 60 is expected. Fetch a good
# chain and each rejected one first, until each ends as the probe expects (the app's own limit: 12 tries).
warm_start=$SECONDS
QBRT_HTTP_TRACE=1 QBOOSTER_IOS_BUNDLE_ID=org.qbooster.trustwarm QBOOSTER_IOS_TIMEOUT=$RUN_TIMEOUT \
    "$ROOT/scripts/ios-run.sh" "$PG" "$PU" "$PM" "$PE" >warm.log 2>warm.err
warm_status=$?
grep -E '^qbrt-http-trace ' warm.log >warm.trace || true
grep -v -E '^qbrt-http-trace ' warm.log | sed 's/^/    /' | head -n 10
echo "    trust warm-up took $((SECONDS - warm_start)) s"
if [ "$warm_status" -ne 0 ] || ! grep -q '^trust warm-up ok' warm.log; then
    echo "ios-https-test: the simulator's trust evaluation did not answer as expected (exit $warm_status)" >&2
    head -n 5 warm.err >&2
    stall_evidence warm.trace
    exit 1
fi
probe_start=$SECONDS
QBRT_HTTP_TRACE=1 QBOOSTER_IOS_BUNDLE_ID=org.qbooster.httpsprobe QBOOSTER_IOS_TIMEOUT=$RUN_TIMEOUT \
    "$ROOT/scripts/ios-run.sh" "$P0" "$PG" "$PU" "$PM" "$PE" "$((PORT + 1))" warm >probe.log 2>probe.err
status=$?
grep -E '^qbrt-http-trace ' probe.log >probe.trace || true
# each stalled transfer adds its 5 or 10 s timeout to this time (#571); the app's launch adds a
# variable part of its own, so the time is reported and not bounded
echo "    probe ran for $((SECONDS - probe_start)) s"
# the app's own console lines only: the simulator adds os_log lines with a time stamp and the process name
grep -v -E -e '^[0-9]{4}-[0-9]{2}-[0-9]{2} [0-9:.]+ httpsprobe\[' -e '^qbrt-http-trace ' probe.log >probe.out
if grep -q -e 'Continue?' -e 'y/n' probe.out; then
    echo "ios-https-test: the probe stopped at a runtime error prompt" >&2
    status=1
fi
[ "$status" -eq 0 ] || { echo "ios-https-test: the probe exited $status" >&2; head -n 5 probe.err; head -n 10 probe.out; stall_evidence probe.trace; exit 1; }
# the cases that rely on the OS's judgement alone: a certificate valid for another name, one from a CA
# the device does not trust, and an expired one must each end with 60 (and never reach the request)
for c in "GET https untrusted CA (60)" "POST https untrusted CA (60)" "GET https name mismatch (60)" "GET https expired (60)"; do
    got=$(awk -v c="--- $c" '$0==c{f=1;next} f&&/^curlcode /{print $2;exit}' probe.out)
    [ "$got" = 60 ] || { echo "ios-https-test: '$c' ended with curlcode '$got', not 60" >&2; stall_evidence probe.trace; exit 1; }
done
if diff "$ORACLE" probe.out >diff.txt; then
    echo "    same output as qb64pe's build: $(wc -l <"$ORACLE" | tr -d ' ') lines"
    echo "ios-https-test: PASS"
else
    echo "ios-https-test: the probe's output differs (< qb64pe on Linux, > the simulator), first lines:"
    cut -c1-300 diff.txt | head -n 200
    stall_evidence probe.trace
    echo "ios-https-test: FAIL"
    exit 1
fi
