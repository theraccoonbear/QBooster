#!/usr/bin/env bash
# Tests of the page that compiles and runs BASIC by itself (scripts/web-run.sh, docs/adr/1731-*.md).
#
# usage: scripts/web-run-test.sh [--compiler own] [NAME...]
#
#   1. scripts/fetch-web-clang.sh refuses a package with another checksum and reports a failed
#      download, and leaves no compiler behind;
#   2. scripts/web-run.sh refuses a port in use before it builds anything, and replaces and removes only
#      what it made (scripts/web-run-pages-test.sh);
#   3. the page is built under a name of this test, so that a server of the default page is not
#      disturbed, and every check of scripts/web-run-test.mjs (or those NAMEd) passes in
#      headless Chrome: programs, errors of each kind, Stop, parts, isolation, downloads;
#   4. scripts/web-pack.mjs moves a copy's files to a shared directory, and the page builds from those (the
#      check packed).
# --compiler own: only 3. and 4., of the page with the compiler in build/web-llvm (scripts/web-llvm.sh, CI only).
#
# build/web-clang must be there already: scripts/fetch-web-clang.sh, on the host or the CI runner,
# which have a network. Then, where emcc and Chrome's headless shell are:
#   QBOOSTER_DEV_TARGET=emscripten scripts/dev.sh make TARGET=wasm web-run-test
set -uo pipefail

ROOT=$(cd "$(dirname "$0")/.." && pwd -P)
COMPILER=interim
if [ "${1:-}" = --compiler ] && [ "${2:-}" = own ]; then
    COMPILER=own
    shift 2
fi
OUT=$ROOT/build/web-run-test
[ "$COMPILER" = interim ] || OUT=$OUT-own
CHROME=${QBOOSTER_CHROME:-/opt/emsdk/chrome/chrome-headless-shell}
die() { echo "web-run-test: $*" >&2; exit 2; }
[ -x "$CHROME" ] || die "no Chrome at $CHROME (set QBOOSTER_CHROME; the emscripten stage of the dev image has one)"
for t in emcc node python3 curl; do command -v "$t" >/dev/null 2>&1 || die "no $t here"; done
[ "$COMPILER" = own ] || [ -f "$ROOT/build/web-clang/clang.mjs" ] || die "no build/web-clang: run scripts/fetch-web-clang.sh first, where there is a network"
cd "$ROOT" || exit 2
rm -rf "$OUT"
mkdir -p "$OUT/fetch/scripts" "$OUT/shots" || exit 2

server=
trap 'kill $server 2>/dev/null' EXIT
serve() { # DIR [OPTION...]: sets base
    kill $server 2>/dev/null
    : >"$OUT/server.txt"
    python3 scripts/web-serve.py --port 0 "${@:2}" "$1" >"$OUT/server.txt" 2>"$OUT/server.err" </dev/null &
    server=$!
    for _ in $(seq 100); do
        [ -s "$OUT/server.txt" ] && break
        sleep 0.1
    done
    base=$(head -n 1 "$OUT/server.txt")
    case "$base" in http://127.0.0.1:*) ;; *) die "the server did not start: $(cat "$OUT/server.txt" "$OUT/server.err")" ;; esac
}

failed=0
if [ "$COMPILER" = interim ]; then
    # the script in a tree of its own, so that it does not touch build/web-clang
    mkdir -p "$OUT/fetch/tools/web-run" && cp scripts/fetch-web-clang.sh "$OUT/fetch/scripts/" && cp -r tools/web-run/clang-licenses "$OUT/fetch/tools/web-run/" || exit 2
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
    before=$(ls -A build/web-run-pages 2>/dev/null)
    timeout 60 scripts/web-run.sh --port "$port" --name test-port </dev/null >"$OUT/port.log" 2>&1
    if [ $? -eq 2 ] && [ "$(wc -l <"$OUT/port.log")" = 1 ] && grep -q "port $port .*--port N" "$OUT/port.log" && [ "$(ls -A build/web-run-pages 2>/dev/null)" = "$before" ]; then
        echo "web-run-test port: ok"
    else
        echo "web-run-test port: FAIL a port in use was not refused at once"
        head -n 5 "$OUT/port.log"
        failed=1
    fi

    if timeout 300 scripts/web-run-pages-test.sh </dev/null >"$OUT/pages.log" 2>&1; then
        echo "web-run-test pages: ok ($(grep -c '^ok' "$OUT/pages.log") checks)"
    else
        echo "web-run-test pages: FAIL"
        grep -A5 FAIL "$OUT/pages.log" | head -n 30
        failed=1
    fi
fi

NAME="test"
[ "$COMPILER" = interim ] || NAME=test-own
PAGE=$ROOT/build/web-run-pages/$NAME
scripts/web-run.sh --build-only --name "$NAME" --compiler "$COMPILER" || die "cannot build the page"
if grep -q '__rodata_start' "$PAGE/kit/glue/program.js"; then
    echo "web-run-test glue: ok"
else
    echo "web-run-test glue: FAIL scripts/apps-check.sh knows the glue by __rodata_start, which this one lacks"
    failed=1
fi
serve "$PAGE"
names=()
for n in "$@"; do [ "$n" = packed ] || names+=("$n"); done
if [ $# -eq 0 ] || [ ${#names[@]} -gt 0 ]; then
    timeout 1500 node scripts/web-run-test.mjs --chrome "$CHROME" --url "$base" --shots "$OUT/shots" --compiler "$COMPILER" ${names[@]+"${names[@]}"} </dev/null || failed=1
fi
if [ $# -eq 0 ] || [ $# -gt ${#names[@]} ]; then
    mkdir -p "$OUT/packed" && cp -r "$PAGE" "$OUT/packed/page" || exit 2
    echo x >>"$OUT/packed/page/kit/manifest.json"
    if node scripts/web-pack.mjs "$OUT/packed/page" "$OUT/packed/none" ../files/ </dev/null >"$OUT/pack.log" 2>&1 || ! grep -q 'kit/manifest.json is not the file' "$OUT/pack.log"; then
        echo "web-run-test pack: FAIL a changed file was packed"
        failed=1
    fi
    cp "$PAGE/kit/manifest.json" "$OUT/packed/page/kit/" && node scripts/web-pack.mjs "$OUT/packed/page" "$OUT/packed/files" ../files/ </dev/null || exit 2
    # kept by the browser, but always old: the Builder uses it whatever its age
    serve "$OUT/packed" --max-age 0
    timeout 600 node scripts/web-run-test.mjs --chrome "$CHROME" --url "${base}page/" --files "$OUT/packed/files" --compiler "$COMPILER" packed </dev/null || failed=1
fi
exit $failed
