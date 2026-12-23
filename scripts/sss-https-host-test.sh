#!/usr/bin/env bash
# The HTTPS probe on a host that cannot build qb64pe programs (the macOS and
# Windows CI jobs, docs/adr/1465-*.md): tools/sss-http/curl_qb64_https_probe.bas
# built with qbooster and the host's HTTP backend (make HTTP=curl on macOS,
# HTTP=winhttp on Windows),
# against tools/sss-http/tls_relay.c with its built-in copy of the mock's
# routes. Its output must equal the file the Linux job's qb64pe build wrote
# (build/sss-http/https-probe-oracle.txt, the artifact sss-http-oracle).
#
# usage: scripts/sss-https-host-test.sh --oracle FILE
#
# The test CA is made here and must be trusted by the host's own store, as the
# public roots are: that changes the machine's trust, so it is done only when
# QBOOSTER_TRUST_TEST_CA=1 (CI sets it on a throwaway runner) and removed again
# at exit. Needs OpenSSL 3 or later with its headers (OPENSSL_PREFIX, else Homebrew's
# openssl@3), GNU timeout, and `make HTTP=curl` built (build/qbooster, build/libqbrt-curl.a).
# Every program runs under a time limit with stdin from /dev/null; outputs go
# under build/sss-https-host/. Same ports as scripts/sss-http-test.sh
# (QBOOSTER_HTTP_PORT, default 18752), because the request echo shows them.
set -uo pipefail

ROOT=$(cd "$(dirname "$0")/.." && pwd -P)
CC=${CC:-cc}
PORT=${QBOOSTER_HTTP_PORT:-18752}
RUN_TIMEOUT=${QBOOSTER_RUN_TIMEOUT:-60}
OUT="$ROOT/build/sss-https-host"

die() { echo "sss-https-host-test: $*" >&2; exit 2; }

[ "${1:-}" = --oracle ] && [ -n "${2:-}" ] || die "usage: scripts/sss-https-host-test.sh --oracle FILE"
ORACLE=$(cd "$(dirname "$2")" && pwd -P)/$(basename "$2")
[ -s "$ORACLE" ] || die "no oracle output in $ORACLE"
[ "${QBOOSTER_TRUST_TEST_CA:-}" = 1 ] || die "this trusts a throwaway CA in the host's store; set QBOOSTER_TRUST_TEST_CA=1 on a machine where that is fine (CI)"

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
OS=$(uname -s)
case $OS in
Darwin) HTTP=curl ;;
MINGW* | MSYS*) HTTP=winhttp ;;
*) die "no HTTP backend to test on $OS" ;;
esac
[ -x build/qbooster ] && [ -f "build/libqbrt-$HTTP.a" ] || die "run make HTTP=$HTTP first"
CFLAGS=$(make --no-print-directory -s print-cflags)
LIBS=$(make --no-print-directory -s HTTP=$HTTP print-libs)
RELAY_CC=$CC
case $OS in MINGW* | MSYS*) RELAY_CC=/usr/bin/gcc ;; esac

rm -rf "$OUT"
mkdir -p "$OUT/run"

relay_pid=
trusted=0
cleanup() {
    [ -z "$relay_pid" ] || kill "$relay_pid" 2>/dev/null
    [ -z "$relay_pid" ] || wait "$relay_pid" 2>/dev/null
    relay_pid=
    if [ "$trusted" -eq 1 ]; then
        case $OS in
        Darwin) timeout 30 sudo security remove-trusted-cert -d "$OUT/ca/ca.crt" </dev/null >/dev/null 2>&1 ;;
        MINGW* | MSYS*) timeout 30 certutil -delstore Root "qbooster test CA" </dev/null >/dev/null 2>&1 ;;
        esac
    fi
}
trap cleanup EXIT
trap 'exit 130' INT TERM

echo "==> test CA, certificates, relay"
tools/container/install-test-ca.sh --no-install "$OUT/ca" >/dev/null || die "CA generation failed"
QBOOSTER_TEST_CA_DIR="$OUT/ca" scripts/sss-https-certs.sh "$OUT/certs" >/dev/null || die "certificate generation failed"
# shellcheck disable=SC2086
timeout 120 "$RELAY_CC" -Wall -Wextra -O1 $SSL_FLAGS -o "$OUT/tls_relay" tools/sss-http/tls_relay.c -lssl -lcrypto \
    </dev/null >"$OUT/relay-build.log" 2>&1 || { head -n 20 "$OUT/relay-build.log" >&2; die "cc failed for tls_relay"; }
if grep -q . "$OUT/relay-build.log"; then
    head -n 20 "$OUT/relay-build.log" >&2
    die "tls_relay's C compile printed warnings"
fi

case $OS in
Darwin)
    timeout 60 sudo security add-trusted-cert -d -r trustRoot -k /Library/Keychains/System.keychain "$OUT/ca/ca.crt" </dev/null ||
        die "could not trust the test CA"
    trusted=1
    ;;
MINGW* | MSYS*)
    timeout 60 certutil -addstore -f Root "$(cygpath -w "$OUT/ca/ca.crt")" >"$OUT/certutil.log" 2>&1 ||
        { cat "$OUT/certutil.log" >&2; die "could not trust the test CA"; }
    trusted=1
    ;;
*) die "no way to trust the test CA on $OS" ;;
esac

echo "==> probe: qbooster and the host's HTTP backend ($HTTP)"
timeout 60 build/qbooster tools/sss-http/curl_qb64_https_probe.bas -o "$OUT/probe.c" </dev/null \
    >"$OUT/probe.log" 2>&1 || { head -n 5 "$OUT/probe.log" >&2; die "qbooster rejected the probe"; }
# shellcheck disable=SC2086
timeout 300 "$CC" $CFLAGS -Iruntime/core -o "$OUT/probe" "$OUT/probe.c" $LIBS \
    </dev/null >>"$OUT/probe.log" 2>&1 || { head -n 20 "$OUT/probe.log" >&2; die "cc failed for the probe"; }
if grep -q . "$OUT/probe.log"; then
    head -n 20 "$OUT/probe.log" >&2
    die "the probe's C compile printed warnings"
fi

if [ "$OS" = Darwin ]; then
    # the libraries the probe names: the OS's own only, libcurl being /usr/lib/libcurl.4.dylib (#465)
    otool -L "$OUT/probe" | tail -n +2 | awk '{print $1}' >"$OUT/otool.txt"
    echo "    otool -L:"
    sed 's/^/      /' "$OUT/otool.txt"
    if grep -v -e '^/usr/lib/' -e '^/System/Library/' "$OUT/otool.txt" | grep -q .; then
        die "the probe names a library that is not the OS's: $(grep -v -e '^/usr/lib/' -e '^/System/Library/' "$OUT/otool.txt" | head -n 3 | tr '\n' ' ')"
    fi
    grep -qx '/usr/lib/libcurl.4.dylib' "$OUT/otool.txt" || die "libcurl does not resolve to /usr/lib/libcurl.4.dylib"
fi

P0=$((PORT + 2)) PG=$((PORT + 3)) PU=$((PORT + 4)) PM=$((PORT + 5)) PE=$((PORT + 6))
timeout 180 "$OUT/tls_relay" --builtin-mock --good-port "$PG" --max-secs 150 \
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

(cd "$OUT/run" && timeout "$RUN_TIMEOUT" "$OUT/probe" "$P0" "$PG" "$PU" "$PM" "$PE" "$((PORT + 1))" </dev/null 2>&1 |
    head -c 1048576 >"$OUT/probe.out"; exit "${PIPESTATUS[0]}")
status=$?
if grep -q -e 'Continue?' -e 'y/n' "$OUT/probe.out"; then
    echo "sss-https-host-test: the probe stopped at a runtime error prompt" >&2
    status=1
fi
[ "$status" -eq 0 ] || { echo "sss-https-host-test: the probe exited $status" >&2; exit 1; }
case $OS in
MINGW* | MSYS*)
    echo "--- probe output of the echo cases on this host (not compared) ---"
    awk -f scripts/sss-https-echo-filter.awk -v keep=1 "$OUT/probe.out" | cut -c1-400
    awk -v sort=1 -f scripts/sss-https-echo-filter.awk "$ORACLE" >"$OUT/oracle.filtered"
    awk -v sort=1 -f scripts/sss-https-echo-filter.awk "$OUT/probe.out" >"$OUT/probe.filtered"
    ORACLE=$OUT/oracle.filtered
    cmp_out=$OUT/probe.filtered
    ;;
*) cmp_out=$OUT/probe.out ;;
esac
if diff "$ORACLE" "$cmp_out" >"$OUT/diff.txt"; then
    echo "    same output as qb64pe's build: $(wc -l <"$ORACLE" | tr -d ' ') lines"
    echo "sss-https-host-test: PASS"
else
    echo "sss-https-host-test: the probe's output differs (< qb64pe on Linux, > this host), first lines:"
    cut -c1-300 "$OUT/diff.txt" | head -n 200
    cp "$OUT/probe.out" "$OUT/probe.out.keep"
    echo "sss-https-host-test: FAIL"
    exit 1
fi
