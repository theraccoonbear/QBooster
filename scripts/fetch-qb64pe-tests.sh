#!/usr/bin/env bash
# Fetch QB64-PE's tests/compile_tests at the commit pinned in qb64pe-tests.ref
# into build/qb64pe-tests/src (a sparse checkout holding only tests/compile_tests
# and source/, which tests/compile_tests/qb64pe/ includes), and check both
# against the pinned SHA-256. Idempotent. Nothing from it is
# committed to this repository (ADR-1374); scripts only read the checkout.
#
# Environment:
#   QB64PE_TESTS_DIR   use this existing QB64-PE checkout instead (checked
#                      against the pinned SHA-256 too; never modified)
#   QB64PE_TESTS_URL   repository URL (default https://github.com/QB64-Phoenix-Edition/QB64pe)
#   QB64PE_TESTS_TOKEN optional GitHub token, sent as fetch-sss.sh sends SSS_TOKEN
#
# A fetch that fails with HTTP 403, 429 or 5xx, a network error or a timeout
# is retried after 10, 30 and 60 s; any other failure stops at once.
#
# usage: scripts/fetch-qb64pe-tests.sh [--sum DIR]
#   --sum DIR  print the checksum of DIR's tests/compile_tests and source/, and exit
#
# Prints the checkout directory (the one holding tests/ and source/) on its last
# stdout line.
set -euo pipefail

ROOT=$(cd "$(dirname "$0")/.." && pwd -P)
URL=${QB64PE_TESTS_URL:-https://github.com/QB64-Phoenix-Edition/QB64pe}
SHA=$(awk '$1 == "commit" { print $2 }' "$ROOT/qb64pe-tests.ref")
SUM=$(awk '$1 == "sha256" { print $2 }' "$ROOT/qb64pe-tests.ref")
[[ $SHA =~ ^[0-9a-f]{40}$ ]] || { echo "fetch-qb64pe-tests: qb64pe-tests.ref needs a 40-digit commit" >&2; exit 2; }
[[ $SUM =~ ^[0-9a-f]{64}$ ]] || { echo "fetch-qb64pe-tests: qb64pe-tests.ref needs a 64-digit sha256" >&2; exit 2; }

tree_sum() { # DIR
    (cd "$1" && find tests/compile_tests source -type f -print0 | LC_ALL=C sort -z | xargs -0 sha256sum | sha256sum | cut -d' ' -f1)
}

if [ "${1:-}" = --sum ]; then
    tree_sum "$2"
    exit 0
fi

check_sum() { # DIR
    local got
    got=$(tree_sum "$1")
    if [ "$got" != "$SUM" ]; then
        echo "fetch-qb64pe-tests: $1 (tests/compile_tests, source) has sha256 $got, pinned is $SUM" >&2
        exit 1
    fi
}

if [ -n "${QB64PE_TESTS_DIR:-}" ]; then
    check_sum "$QB64PE_TESTS_DIR"
    echo "$QB64PE_TESTS_DIR"
    exit 0
fi

DIR="$ROOT/build/qb64pe-tests/src"
if [ ! -d "$DIR/.git" ]; then
    mkdir -p "$DIR"
    git -C "$DIR" init -q
    git -C "$DIR" remote add origin "$URL"
fi
git -C "$DIR" sparse-checkout set --no-cone /tests/compile_tests/ /source/
fetch_once() (
    if [ -n "${QB64PE_TESTS_TOKEN:-}" ]; then
        export GIT_CONFIG_COUNT=1 GIT_CONFIG_KEY_0=http.https://github.com/.extraheader
        GIT_CONFIG_VALUE_0="AUTHORIZATION: basic $(printf 'x-access-token:%s' "$QB64PE_TESTS_TOKEN" | base64 | tr -d '\n')"
        export GIT_CONFIG_VALUE_0
    fi
    timeout 600 git -C "$DIR" fetch -q --depth 1 origin "$SHA" </dev/null
)

if [ "$(git -C "$DIR" rev-parse HEAD 2>/dev/null || true)" != "$SHA" ]; then
    err=$(mktemp)
    trap 'rm -f "$err"' EXIT
    for delay in 10 30 60 none; do
        status=0
        fetch_once 2>"$err" || status=$?
        [ "$status" -eq 0 ] && break
        cat "$err" >&2
        if [ "$delay" = none ] || { [ "$status" -ne 124 ] &&
            ! grep -qE 'returned error: (403|429|5[0-9][0-9])|Could not resolve host|Failed to connect|timed out|RPC failed|early EOF|Connection reset' "$err"; }; then
            exit "$status"
        fi
        echo "fetch-qb64pe-tests: fetch failed (exit $status); retrying in ${delay}s" >&2
        sleep "$delay"
    done
    git -C "$DIR" checkout -q --force --detach "$SHA"
fi
[ "$(git -C "$DIR" rev-parse HEAD)" = "$SHA" ] || { echo "fetch-qb64pe-tests: checkout is not at $SHA" >&2; exit 1; }
if [ -n "$(git -C "$DIR" status --porcelain)" ]; then
    echo "fetch-qb64pe-tests: $DIR has local changes" >&2
    exit 1
fi
check_sum "$DIR"
echo "$DIR"
