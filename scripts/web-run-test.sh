#!/usr/bin/env bash
# Tests of the page that compiles and runs BASIC by itself (scripts/web-run.sh, docs/adr/1731-*.md).
#
# usage: scripts/web-run-test.sh [NAME...]
#
#   1. scripts/fetch-web-clang.sh refuses a package with another checksum and reports a failed
#      download, and leaves no compiler behind;
#   2. scripts/web-run.sh refuses a port in use before it builds anything, and a directory with
#      something else in it, and a page that is there stays until the new one is complete;
#   3. the page is built in a directory of this test, so that a server of build/web-run is not
#      disturbed, and every check of scripts/web-run-test.mjs (or those NAMEd) passes in
#      headless Chrome: programs, errors of each kind, Stop, parts, isolation, downloads.
#
# build/web-clang must be there already: scripts/fetch-web-clang.sh, on the host or the CI runner,
# which have a network. Then, where emcc and Chrome's headless shell are:
#   QBOOSTER_DEV_TARGET=emscripten scripts/dev.sh make TARGET=wasm web-run-test
set -uo pipefail

ROOT=$(cd "$(dirname "$0")/.." && pwd -P)
OUT=$ROOT/build/web-run-test
CHROME=${QBOOSTER_CHROME:-/opt/emsdk/chrome/chrome-headless-shell}
die() { echo "web-run-test: $*" >&2; exit 2; }
[ -x "$CHROME" ] || die "no Chrome at $CHROME (set QBOOSTER_CHROME; the emscripten stage of the dev image has one)"
for t in emcc node python3 curl; do command -v "$t" >/dev/null 2>&1 || die "no $t here"; done
[ -f "$ROOT/build/web-clang/clang.mjs" ] || die "no build/web-clang: run scripts/fetch-web-clang.sh first, where there is a network"
cd "$ROOT" || exit 2
rm -rf "$OUT"
mkdir -p "$OUT/fetch/scripts" "$OUT/shots" || exit 2

server=
trap 'kill $server 2>/dev/null' EXIT
serve() { # DIR: sets base
    kill $server 2>/dev/null
    : >"$OUT/server.txt"
    python3 scripts/web-serve.py --port 0 "$1" >"$OUT/server.txt" 2>"$OUT/server.err" </dev/null &
    server=$!
    for _ in $(seq 100); do
        [ -s "$OUT/server.txt" ] && break
        sleep 0.1
    done
    base=$(head -n 1 "$OUT/server.txt")
    case "$base" in http://127.0.0.1:*) ;; *) die "the server did not start: $(cat "$OUT/server.txt" "$OUT/server.err")" ;; esac
}

failed=0
# the script in a tree of its own, so that it does not touch build/web-clang
cp scripts/fetch-web-clang.sh "$OUT/fetch/scripts/" || exit 2
echo "another package" >"$OUT/fetch/other.tgz"
serve "$OUT/fetch"
refuses() { # FILE MESSAGE
    if QBOOSTER_WEB_CLANG_URL=$base$1 timeout 120 "$OUT/fetch/scripts/fetch-web-clang.sh" </dev/null >"$OUT/fetch.log" 2>&1 ||
        ! grep -q "$2" "$OUT/fetch.log" || [ -n "$(ls "$OUT/fetch/build" 2>/dev/null)" ]; then
        echo "web-run-test fetch: FAIL $1: expected '$2' and no files"
        head -n 5 "$OUT/fetch.log"
        failed=1
    else
        echo "web-run-test fetch: ok ($2)"
    fi
}
refuses other.tgz "not the pinned"
refuses missing.tgz "cannot download"

port=${base%/}
port=${port##*:}
timeout 60 scripts/web-run.sh --port "$port" --out "$OUT/none" </dev/null >"$OUT/port.log" 2>&1
if [ $? -eq 2 ] && [ "$(wc -l <"$OUT/port.log")" = 1 ] && grep -q "port $port .*--port N" "$OUT/port.log" && [ ! -e "$OUT/none" ] && [ ! -e "$OUT/none.new" ]; then
    echo "web-run-test port: ok"
else
    echo "web-run-test port: FAIL a port in use was not refused at once"
    head -n 5 "$OUT/port.log"
    failed=1
fi

timeout 60 scripts/web-run.sh --build-only --out "$OUT/fetch" </dev/null >"$OUT/out.log" 2>&1
if [ $? -eq 2 ] && grep -q "is not a page of this script" "$OUT/out.log" && [ -f "$OUT/fetch/other.tgz" ]; then
    echo "web-run-test out: ok"
else
    echo "web-run-test out: FAIL a directory with other files was not refused"
    failed=1
fi

# an emcc that fails, over a page that is there
mkdir -p "$OUT/page" "$OUT/bin" || exit 2
echo old >"$OUT/page/files.json"
printf '#!/bin/sh\nexit 1\n' >"$OUT/bin/emcc"
chmod +x "$OUT/bin/emcc"
if ! PATH=$OUT/bin:$PATH timeout 300 scripts/web-run.sh --build-only --out "$OUT/page" </dev/null >"$OUT/out.log" 2>&1 && [ "$(cat "$OUT/page/files.json")" = old ]; then
    echo "web-run-test replace: ok"
else
    echo "web-run-test replace: FAIL a build that fails took the page away"
    failed=1
fi

scripts/web-run.sh --build-only --out "$OUT/page" || die "cannot build the page"
if grep -q '__rodata_start' "$OUT/page/kit/glue/program.js"; then
    echo "web-run-test glue: ok"
else
    echo "web-run-test glue: FAIL scripts/apps-check.sh knows the glue by __rodata_start, which this one lacks"
    failed=1
fi
serve "$OUT/page"
timeout 1500 node scripts/web-run-test.mjs --chrome "$CHROME" --url "$base" --shots "$OUT/shots" "$@" </dev/null || failed=1
exit $failed
