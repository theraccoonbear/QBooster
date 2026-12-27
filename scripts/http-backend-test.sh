#!/usr/bin/env bash
# The HTTP backends against libcurl (#505, docs/adr/1505-*.md): tools/http-backend/
# http_backend_test.c talks to platform.h's HTTP calls directly, with a scripted HTTP/1.1
# server in the same process on 127.0.0.1. It is built with the libcurl backend
# (make HTTP=curl) and with the Mbed TLS backend (make HTTP=mbedtls), and the two outputs
# (the request the server received and the result, status, header lines and body the
# backend reported, for each case) must be equal. libcurl is the oracle, as for the QB
# probe of scripts/sss-http-test.sh; this one also reaches what SSS's calls never do, such
# as redirects that are followed. TLS is not in it: the HTTPS probe covers that.
#
# usage: scripts/http-backend-test.sh [--require]   (in the dev image: scripts/dev.sh scripts/http-backend-test.sh)
#
# Needs libcurl's headers (the dev image has them). Without them the script says so and
# exits 0, unless --require is given (CI gives it). Listens on 127.0.0.1 at
# QBOOSTER_HTTP_PORT+20 (default 18772) and the next port is left closed. Outputs go to
# build/http-backend/.
set -uo pipefail

ROOT=$(cd "$(dirname "$0")/.." && pwd -P)
CC=${CC:-cc}
PORT=$((${QBOOSTER_HTTP_PORT:-18752} + 20))
RUN_TIMEOUT=${QBOOSTER_RUN_TIMEOUT:-120}
OUT="$ROOT/build/http-backend"

die() { echo "http-backend-test: $*" >&2; exit 2; }

require=0
case "${1:-}" in
    "") ;;
    --require) require=1 ;;
    *) die "usage: scripts/http-backend-test.sh [--require]" ;;
esac

cd "$ROOT" || exit 2
if ! pkg-config --exists libcurl 2>/dev/null; then
    echo "http-backend-test: skipped, no libcurl headers (the dev image has them)"
    [ "$require" != 1 ] || exit 2
    exit 0
fi

rm -rf "$OUT"
mkdir -p "$OUT"
for b in curl mbedtls; do
    timeout 900 make --no-print-directory -s HTTP=$b all </dev/null >/dev/null 2>"$OUT/make-$b.log" ||
        { tail -n 20 "$OUT/make-$b.log" >&2; die "make HTTP=$b failed"; }
    LIBS=$(make --no-print-directory -s HTTP=$b print-libs)
    # shellcheck disable=SC2086
    timeout 300 "$CC" -std=c99 -Wall -Wextra -O1 -ffp-contract=off -o "$OUT/test-$b" \
        tools/http-backend/http_backend_test.c $LIBS </dev/null >"$OUT/cc-$b.log" 2>&1 ||
        { head -n 20 "$OUT/cc-$b.log" >&2; die "cc failed for HTTP=$b"; }
    if grep -q . "$OUT/cc-$b.log"; then
        head -n 20 "$OUT/cc-$b.log" >&2
        die "the C compile for HTTP=$b printed warnings"
    fi
    echo "==> HTTP=$b"
    (cd "$OUT" && timeout "$RUN_TIMEOUT" "./test-$b" "$PORT" </dev/null 2>&1 | head -c 4194304 >"$OUT/$b.out"
        exit "${PIPESTATUS[0]}") || die "the HTTP=$b test exited $?"
done

if diff "$OUT/curl.out" "$OUT/mbedtls.out" >"$OUT/diff.txt"; then
    echo "http-backend-test: PASS ($(grep -c '^--- ' "$OUT/curl.out") cases, libcurl and Mbed TLS backends print the same)"
else
    echo "http-backend-test: the backends differ (< libcurl, > mbedtls):"
    head -n 80 "$OUT/diff.txt"
    echo "http-backend-test: FAIL"
    exit 1
fi
