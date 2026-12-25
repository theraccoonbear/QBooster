#!/usr/bin/env bash
# The HTTPS probe in the iOS Simulator (docs/adr/1521-*.md): tools/sss-http/curl_qb64_https_probe.bas
# built by scripts/ios-build.sh with the Mbed TLS backend and the system's trust evaluation
# (Security.framework), installed on the booted simulator device and run by scripts/ios-run.sh
# against tools/sss-http/tls_relay.c with its built-in copy of the mock's routes, on the host's
# loopback (the simulator shares the host's network). Its output must equal the file the Linux
# job's qb64pe build wrote (build/sss-http/https-probe-oracle.txt, the artifact sss-http-oracle).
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
timeout 60 xcrun simctl keychain "$DEV" add-root-cert "$OUT/ca/ca.crt" </dev/null || die "could not trust the test CA in the simulator"

echo "==> probe app: qbooster, the Mbed TLS backend and Security.framework"
app=$(scripts/ios-build.sh --name httpsprobe -o "$OUT/httpsprobe.app" tools/sss-http/curl_qb64_https_probe.bas | tail -n 1) ||
    die "scripts/ios-build.sh failed"
timeout 300 xcrun simctl install "$DEV" "$app" </dev/null || die "simctl install failed"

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
probe_start=$SECONDS
QBOOSTER_IOS_BUNDLE_ID=org.qbooster.httpsprobe QBOOSTER_IOS_TIMEOUT=$RUN_TIMEOUT \
    "$ROOT/scripts/ios-run.sh" "$P0" "$PG" "$PU" "$PM" "$PE" "$((PORT + 1))" >probe.log 2>probe.err
status=$?
# each stalled transfer adds its 5 or 10 s timeout to this time (#571)
echo "    probe ran for $((SECONDS - probe_start)) s"
# the app's own console lines only: the simulator adds os_log lines with a time stamp and the process name
grep -v -E '^[0-9]{4}-[0-9]{2}-[0-9]{2} [0-9:.]+ httpsprobe\[' probe.log >probe.out
if grep -q -e 'Continue?' -e 'y/n' probe.out; then
    echo "ios-https-test: the probe stopped at a runtime error prompt" >&2
    status=1
fi
[ "$status" -eq 0 ] || { echo "ios-https-test: the probe exited $status" >&2; head -n 5 probe.err; head -n 10 probe.out; exit 1; }
# the cases that rely on the OS's judgement alone: a certificate valid for another name, one from a CA
# the device does not trust, and an expired one must each end with 60 (and never reach the request)
for c in "GET https untrusted CA (60)" "POST https untrusted CA (60)" "GET https name mismatch (60)" "GET https expired (60)"; do
    got=$(awk -v c="--- $c" '$0==c{f=1;next} f&&/^curlcode /{print $2;exit}' probe.out)
    [ "$got" = 60 ] || { echo "ios-https-test: '$c' ended with curlcode '$got', not 60" >&2; exit 1; }
done
if diff "$ORACLE" probe.out >diff.txt; then
    echo "    same output as qb64pe's build: $(wc -l <"$ORACLE" | tr -d ' ') lines"
    echo "ios-https-test: PASS"
else
    echo "ios-https-test: the probe's output differs (< qb64pe on Linux, > the simulator), first lines:"
    cut -c1-300 diff.txt | head -n 200
    echo "ios-https-test: FAIL"
    exit 1
fi
