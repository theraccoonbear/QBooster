#!/usr/bin/env bash
# Milestone M4 HTTP oracle (#59): SSS's tests/http_queue_test.bas, built with
# qbooster and the HTTP backend named by the argument (make HTTP=mbedtls, the
# default, or HTTP=curl), must pass against SSS's
# mock server, tools/http_mock_server.bas built with qb64pe (it uses _OPENHOST,
# which qbooster does not implement). This is the check SSS's own CI makes on
# its qb64pe build (.github/scripts/qb64test.sh, run_http_test). Then
# tools/sss-http/curl_qb64_probe.bas, which prints the result of every curl_qb64
# call SSS makes, is built with qb64pe (next to a copy of SSS's curl_qb64.h, in
# build/) and with qbooster, and both builds must print the same against the
# mock. See docs/adr/1059-*.md.
#
# usage: scripts/sss-http-test.sh [mbedtls|curl]   (in the dev image: scripts/dev.sh scripts/sss-http-test.sh)
#
# Needs libcurl's headers, qb64pe and the curl command, all in the dev image
# (docs/adr/1083-*.md); no network beyond 127.0.0.1. The mock listens on
# 127.0.0.1:QBOOSTER_HTTP_PORT (default 18752, the port SSS's CI uses), runs
# under a time limit of its own (--max-secs and timeout) and is stopped by its
# process id when the script exits. Outputs go under build/sss-http/; the SSS
# tree is never written.
#
# Environment: SSS_DIR (default: scripts/fetch-sss.sh), CC, QB64PE,
# QBOOSTER_HTTP_PORT, QBOOSTER_COMPILE_TIMEOUT (seconds per qb64pe compile,
# default 300), QBOOSTER_RUN_TIMEOUT (seconds for the test, default 60).
set -uo pipefail

ROOT=$(cd "$(dirname "$0")/.." && pwd -P)
CC=${CC:-cc}
PORT=${QBOOSTER_HTTP_PORT:-18752}
COMPILE_TIMEOUT=${QBOOSTER_COMPILE_TIMEOUT:-300}
RUN_TIMEOUT=${QBOOSTER_RUN_TIMEOUT:-60}
BACKEND=${1:-mbedtls}
case "$BACKEND" in mbedtls|curl) ;; *) echo "usage: sss-http-test.sh [mbedtls|curl]" >&2; exit 2 ;; esac
OUT="$ROOT/build/sss-http"
URL="http://127.0.0.1:$PORT"

die() { echo "sss-http-test: $*" >&2; exit 2; }

cd "$ROOT" || exit 2
SSS=${SSS_DIR:+$(SSS_DIR=$SSS_DIR scripts/fetch-sss.sh | tail -n 1)}
[ -n "$SSS" ] || SSS=$(scripts/fetch-sss.sh | tail -n 1)
[ -f "$SSS/tests/http_queue_test.bas" ] || die "no tests/http_queue_test.bas in $SSS"
SSS=$(cd "$SSS" && pwd -P)
QB64PE=${QB64PE:-$(command -v qb64pe || true)}
[ -n "$QB64PE" ] && [ -x "$QB64PE" ] || die "qb64pe not found; set QB64PE=/path/to/qb64pe"
export QB64PE
command -v curl >/dev/null 2>&1 || die "the curl command is needed to wait for the mock server"

timeout 600 make --no-print-directory -s HTTP=$BACKEND all </dev/null >/dev/null 2>"$ROOT/build/sss-http-make.log" ||
    { tail -n 20 "$ROOT/build/sss-http-make.log" >&2; die "make HTTP=$BACKEND failed"; }
CFLAGS=$(make --no-print-directory -s print-cflags)
LIBS=$(make --no-print-directory -s HTTP=$BACKEND print-libs)

rm -rf "$OUT"
mkdir -p "$OUT/run"

mock_pid=
stop_mock() {
    [ -z "$mock_pid" ] || kill "$mock_pid" 2>/dev/null
    [ -z "$mock_pid" ] || wait "$mock_pid" 2>/dev/null
    mock_pid=
}
trap stop_mock EXIT
trap 'exit 130' INT TERM

echo "==> qb64pe: tools/http_mock_server.bas"
scripts/with-qb64pe-lock.sh timeout "$COMPILE_TIMEOUT" "$QB64PE" -x -q -m "$SSS/tools/http_mock_server.bas" \
    -o "$OUT/http_mock_server" </dev/null >"$OUT/http_mock_server.log" 2>&1
[ -x "$OUT/http_mock_server" ] || { tail -n 20 "$OUT/http_mock_server.log" >&2; die "qb64pe failed for the mock server"; }

echo "==> qbooster: tests/http_queue_test.bas ($LIBS)"
# from the SSS root, as scripts/sss-tests.sh does (ADR-0015)
(cd "$SSS" && timeout 60 "$ROOT/build/qbooster" tests/http_queue_test.bas -o "$OUT/http_queue_test.c") \
    </dev/null >"$OUT/http_queue_test.log" 2>&1 || { head -n 5 "$OUT/http_queue_test.log" >&2; die "qbooster rejected the test"; }
# shellcheck disable=SC2086
timeout 300 scripts/cc-program.sh "$OUT/http_queue_test" "$OUT/http_queue_test.c" "$CC" $CFLAGS -Iruntime/core -- $LIBS \
    </dev/null >>"$OUT/http_queue_test.log" 2>&1 || { head -n 20 "$OUT/http_queue_test.log" >&2; die "cc failed"; }
if grep -q . "$OUT/http_queue_test.log"; then
    head -n 20 "$OUT/http_queue_test.log" >&2
    die "the C compile printed warnings"
fi

echo "==> mock server on $URL"
timeout 180 "$OUT/http_mock_server" --port "$PORT" --max-secs 150 </dev/null >"$OUT/mock.out" 2>"$OUT/mock.err" &
mock_pid=$!
ready=0
for _ in $(seq 1 150); do
    if curl -sf --max-time 1 "$URL/requests" >/dev/null 2>&1; then
        ready=1
        break
    fi
    kill -0 "$mock_pid" 2>/dev/null || break
    sleep 0.1
done
if [ "$ready" -ne 1 ]; then
    head -n 5 "$OUT/mock.out" "$OUT/mock.err" >&2
    die "mock server not reachable on $URL"
fi

# Runs one program against the mock: run PROGRAM OUTFILE ARGS...; sets status.
run() {
    local prog=$1 out=$2
    shift 2
    (cd "$OUT/run" && timeout "$RUN_TIMEOUT" "$prog" "$@" </dev/null 2>&1 | head -c 1048576 >"$out"
        exit "${PIPESTATUS[0]}")
    status=$?
    if grep -q -e 'Continue?' -e 'y/n' "$out"; then
        echo "sss-http-test: $(basename "$prog") stopped at a runtime error prompt" >&2
        status=1
    fi
}

failed=0
echo "==> http_queue_test $URL"
run "$OUT/http_queue_test" "$OUT/test.out" "$URL"
cat "$OUT/test.out"
if [ "$status" -ne 0 ]; then
    echo "--- requests received by the mock server ---"
    curl -sf --max-time 2 "$URL/requests" | head -c 8192
    echo
    echo "sss-http-test: http_queue_test FAIL (exit $status)"
    failed=1
fi

# tools/sss-http/curl_qb64_probe.bas: every curl_qb64 call and result, built with
# qb64pe next to SSS's curl_qb64.h and with qbooster; the outputs must be equal.
echo "==> curl_qb64_probe, qb64pe and qbooster builds"
mkdir -p "$OUT/probe"
cp tools/sss-http/curl_qb64_probe.bas "$SSS/src/sys/curl_qb64.h" "$OUT/probe/"
scripts/with-qb64pe-lock.sh timeout "$COMPILE_TIMEOUT" "$QB64PE" -x -q -m "$OUT/probe/curl_qb64_probe.bas" \
    -o "$OUT/probe/qb64pe" </dev/null >"$OUT/probe/qb64pe.log" 2>&1
[ -x "$OUT/probe/qb64pe" ] || { tail -n 20 "$OUT/probe/qb64pe.log" >&2; die "qb64pe failed for the probe"; }
timeout 60 build/qbooster tools/sss-http/curl_qb64_probe.bas -o "$OUT/probe/qbooster.c" </dev/null \
    >"$OUT/probe/qbooster.log" 2>&1 || { head -n 5 "$OUT/probe/qbooster.log" >&2; die "qbooster rejected the probe"; }
# shellcheck disable=SC2086
timeout 300 "$CC" $CFLAGS -Iruntime/core -o "$OUT/probe/qbooster" "$OUT/probe/qbooster.c" $LIBS \
    </dev/null >>"$OUT/probe/qbooster.log" 2>&1 || { head -n 20 "$OUT/probe/qbooster.log" >&2; die "cc failed for the probe"; }
if grep -q . "$OUT/probe/qbooster.log"; then
    head -n 20 "$OUT/probe/qbooster.log" >&2
    die "the probe's C compile printed warnings"
fi
for b in qb64pe qbooster; do
    run "$OUT/probe/$b" "$OUT/probe/$b.out" "$URL" "$((PORT + 1))"
    if [ "$status" -ne 0 ]; then
        echo "sss-http-test: the $b probe exited $status" >&2
        failed=1
    fi
done
if diff "$OUT/probe/qb64pe.out" "$OUT/probe/qbooster.out" >"$OUT/probe/diff.txt"; then
    echo "    same output: $(wc -l <"$OUT/probe/qb64pe.out" | tr -d ' ') lines"
else
    echo "sss-http-test: the probe's output differs (< qb64pe, > qbooster):"
    head -n 60 "$OUT/probe/diff.txt"
    failed=1
fi

# tools/sss-http/curl_qb64_https_probe.bas: the same over HTTPS and the scenarios
# of tools/sss-http/tls_relay.c, which stands in front of the mock. The test CA
# is in the dev image's system store (tools/container/install-test-ca.sh), so
# both builds find it as they would the public roots (ADR-1465).
CADIR=${QBOOSTER_TEST_CA_DIR:-/opt/qbooster-test-ca}
if [ ! -r "$CADIR/ca.key" ]; then
    echo "==> https probe: skipped, no test CA in $CADIR (it is part of the dev image)"
    [ "${QBOOSTER_HTTPS:-}" != 1 ] || { echo "sss-http-test: QBOOSTER_HTTPS=1 and no test CA" >&2; failed=1; }
else
    echo "==> https probe: certificates, relay, qb64pe and qbooster builds"
    H="$OUT/https"
    mkdir -p "$H"
    scripts/sss-https-certs.sh "$H/certs" >/dev/null || die "certificate generation failed"
    timeout 120 "$CC" -Wall -Wextra -O1 -o "$H/tls_relay" tools/sss-http/tls_relay.c -lssl -lcrypto \
        </dev/null >"$H/relay-build.log" 2>&1 || { head -n 20 "$H/relay-build.log" >&2; die "cc failed for tls_relay"; }
    if grep -q . "$H/relay-build.log"; then
        head -n 20 "$H/relay-build.log" >&2
        die "tls_relay's C compile printed warnings"
    fi
    P0=$((PORT + 2)) PG=$((PORT + 3)) PU=$((PORT + 4)) PM=$((PORT + 5)) PE=$((PORT + 6))
    cp tools/sss-http/curl_qb64_https_probe.bas "$SSS/src/sys/curl_qb64.h" "$H/"
    scripts/with-qb64pe-lock.sh timeout "$COMPILE_TIMEOUT" "$QB64PE" -x -q -m "$H/curl_qb64_https_probe.bas" \
        -o "$H/qb64pe" </dev/null >"$H/qb64pe.log" 2>&1
    [ -x "$H/qb64pe" ] || { tail -n 20 "$H/qb64pe.log" >&2; die "qb64pe failed for the https probe"; }
    timeout 60 build/qbooster tools/sss-http/curl_qb64_https_probe.bas -o "$H/qbooster.c" </dev/null \
        >"$H/qbooster.log" 2>&1 || { head -n 5 "$H/qbooster.log" >&2; die "qbooster rejected the https probe"; }
    # shellcheck disable=SC2086
    timeout 300 "$CC" $CFLAGS -Iruntime/core -o "$H/qbooster" "$H/qbooster.c" $LIBS \
        </dev/null >>"$H/qbooster.log" 2>&1 || { head -n 20 "$H/qbooster.log" >&2; die "cc failed for the https probe"; }
    if grep -q . "$H/qbooster.log"; then
        head -n 20 "$H/qbooster.log" >&2
        die "the https probe's C compile printed warnings"
    fi
    timeout 180 "$H/tls_relay" --mock "$PORT" --good-port "$PG" --max-secs 150 \
        --listen "plain:$P0" \
        --listen "tls:$PG:$H/certs/good.crt:$H/certs/good.key" \
        --listen "tls:$PU:$H/certs/untrusted.crt:$H/certs/untrusted.key" \
        --listen "tls:$PM:$H/certs/mismatch.crt:$H/certs/mismatch.key" \
        --listen "tls:$PE:$H/certs/expired.crt:$H/certs/expired.key" \
        </dev/null >"$H/relay.out" 2>"$H/relay.err" &
    relay_pid=$!
    stop_relay() {
        [ -z "$relay_pid" ] || kill "$relay_pid" 2>/dev/null
        [ -z "$relay_pid" ] || wait "$relay_pid" 2>/dev/null
        relay_pid=
    }
    trap 'stop_relay; stop_mock' EXIT
    ready=0
    for _ in $(seq 1 50); do
        grep -q ready "$H/relay.out" 2>/dev/null && { ready=1; break; }
        kill -0 "$relay_pid" 2>/dev/null || break
        sleep 0.1
    done
    [ "$ready" -eq 1 ] || { head -n 5 "$H/relay.out" "$H/relay.err" >&2; die "tls_relay not ready"; }
    for b in qb64pe qbooster; do
        run "$H/$b" "$H/$b.out" "$P0" "$PG" "$PU" "$PM" "$PE" "$((PORT + 1))"
        if [ "$status" -ne 0 ]; then
            echo "sss-http-test: the $b https probe exited $status" >&2
            failed=1
        fi
    done
    stop_relay
    if diff "$H/qb64pe.out" "$H/qbooster.out" >"$H/diff.txt"; then
        echo "    same output: $(wc -l <"$H/qb64pe.out" | tr -d ' ') lines"
    else
        echo "sss-http-test: the https probe's output differs (< qb64pe, > qbooster):"
        head -n 60 "$H/diff.txt"
        failed=1
    fi
    cp "$H/qb64pe.out" "$OUT/https-probe-oracle.txt"

    # the relay's own copy of the mock's routes (--builtin-mock), which the macOS and
    # Windows jobs use where qb64pe cannot build the mock: the same output again
    timeout 180 "$H/tls_relay" --builtin-mock --good-port "$PG" --max-secs 150 \
        --listen "plain:$P0" \
        --listen "tls:$PG:$H/certs/good.crt:$H/certs/good.key" \
        --listen "tls:$PU:$H/certs/untrusted.crt:$H/certs/untrusted.key" \
        --listen "tls:$PM:$H/certs/mismatch.crt:$H/certs/mismatch.key" \
        --listen "tls:$PE:$H/certs/expired.crt:$H/certs/expired.key" \
        </dev/null >"$H/relay2.out" 2>"$H/relay2.err" &
    relay_pid=$!
    ready=0
    for _ in $(seq 1 50); do
        grep -q ready "$H/relay2.out" 2>/dev/null && { ready=1; break; }
        kill -0 "$relay_pid" 2>/dev/null || break
        sleep 0.1
    done
    [ "$ready" -eq 1 ] || { head -n 5 "$H/relay2.out" "$H/relay2.err" >&2; die "tls_relay --builtin-mock not ready"; }
    run "$H/qbooster" "$H/qbooster-builtin.out" "$P0" "$PG" "$PU" "$PM" "$PE" "$((PORT + 1))"
    [ "$status" -eq 0 ] || { echo "sss-http-test: the https probe against --builtin-mock exited $status" >&2; failed=1; }
    stop_relay
    if diff "$H/qb64pe.out" "$H/qbooster-builtin.out" >"$H/diff-builtin.txt"; then
        echo "    same output against --builtin-mock"
    else
        echo "sss-http-test: the https probe against --builtin-mock differs (< qb64pe, > qbooster):"
        head -n 60 "$H/diff-builtin.txt"
        failed=1
    fi
fi

if [ "$failed" -ne 0 ]; then
    echo "sss-http-test: FAIL"
    exit 1
fi
echo "sss-http-test: PASS"
