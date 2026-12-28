#!/usr/bin/env bash
# A trial (#729, #318), not for main: the QB64-PE IDE compiled, linked and started by the page's own tools in
# headless Chrome, with our own Clang and LLD.
#
# usage: scripts/ide-in-page.sh prepare             the pages and the inputs, into build/ide-in-page/site
#        scripts/ide-in-page.sh STEP [ARG...]       a step of scripts/ide-in-page.mjs
#        scripts/ide-in-page.sh use RUN             the IDE's page gets the module that the build step RUN made
#        scripts/ide-in-page.sh check [NAME...]     checks of scripts/web-ide-test.mjs with that page
#
# Runs where emcc, QB64-PE and Chrome's headless shell are (QBOOSTER_DEV_TARGET=emscripten scripts/dev.sh),
# with build/web-llvm and build/web-clang there. NOTHING OF IT MAY BE PUBLISHED (#708): all of it stays in
# build/, and what the tools print about the source goes through scripts/web-ide-log.mjs.
set -uo pipefail

ROOT=$(cd "$(dirname "$0")/.." && pwd -P)
OUT=$ROOT/build/ide-in-page SITE=$ROOT/build/ide-in-page/site
CHROME=${QBOOSTER_CHROME:-/opt/emsdk/chrome/chrome-headless-shell}
die() { echo "ide-in-page: $*" >&2; exit 2; }
cd "$ROOT" || exit 2
[ $# -ge 1 ] || die "usage: see the head of $0"
step=$1
shift

list() { # NAME: the paths of the files under SITE/NAME, as SITE/NAME.json
    (cd "$SITE/$1" && find . -type f -printf '%P\n' | sort | jq -Rn '[inputs]') >"$SITE/$1.json" || die "cannot list $1"
}

prepare() {
    # the page as it is today, with the interim compiler; then the run page with ours
    scripts/web-ide.sh --build-only || die "cannot build the IDE's page"
    scripts/web-run.sh --build-only --name ide-in-page --compiler own || die "cannot build the run page"
    rm -rf "$OUT" && mkdir -p "$SITE/native" || exit 2
    cp -r build/web-run-pages/ide-in-page "$SITE/run" && cp -r build/web-ide/page "$SITE/ide" && rm -rf "$SITE/ide/run" &&
        cp -r "$SITE/run" "$SITE/ide/run" && cp -r build/web-ide/tree "$SITE/tree" && cp -r build/web-ide/stage "$SITE/stage" || exit 2
    # an IDE that is started from the IDE finds the files of its /app (window.__given of ide-in-page.mjs)
    sed -i 's/wasm: wasm\.slice(), glue, args }/wasm: wasm.slice(), glue, args, files: window.__given }/' "$SITE/ide/web-ide/shell.mjs"
    [ "$(grep -c 'files: window.__given' "$SITE/ide/web-ide/shell.mjs")" = 1 ] || die "shell.mjs has changed"
    # a program's frame has no SHELL, without which the IDE does not start
    for p in "$SITE/run/program/program.js" "$SITE/ide/run/program/program.js"; do
        sed 's/^          var first = options.onFirstFrame,/          options.shell = window.trialShell;\n&/' tools/web-run/program.js | cat scripts/ide-in-page-frame.js - >"$p"
        [ "$(grep -c 'options.shell = window.trialShell' "$p")" = 1 ] || die "program.js has changed"
    done
    # as the page translates it (tools/web-run/build.mjs)
    local start=$EPOCHREALTIME
    (cd "$SITE/tree/source" && timeout 900 "$ROOT/build/qbooster" --watchdog qb64pe.bas -o "$SITE/native/program.c") \
        </dev/null >"$OUT/qbooster.log" 2>&1 || { node scripts/web-ide-log.mjs "$OUT/qbooster.log"; die "qbooster failed"; }
    echo "native qbooster: $(((${EPOCHREALTIME/./} - ${start/./}) / 1000)) ms, $(find "$SITE/native" -name '*.[0-9]*.c' | wc -l) parts, $(cat "$SITE"/native/* | wc -c) bytes of C"
    echo "module of the page as built today: $(stat -c %s "$SITE/ide/jspi/qb64pe.wasm") bytes"
    list native && list tree && list stage
    for l in tree stage; do echo "$l: $(jq length "$SITE/$l.json") files, $(du -sb "$SITE/$l" | cut -f1) bytes"; done
}

use() { # RUN
    [ -f "$OUT/$1/program.wasm" ] || die "no module of $1"
    rm -f "$SITE/ide/jspi/"* || exit 2
    cp "$OUT/$1/program.wasm" "$SITE/ide/jspi/program.wasm" && cp "$OUT/$1/program.js" "$SITE/ide/jspi/qb64pe.js" || exit 2
    echo "the IDE's page has the module of $1, $(stat -c %s "$OUT/$1/program.wasm") bytes"
}

case $step in
prepare) prepare; exit ;;
use) use "$@"; exit ;;
esac

server=
trap 'kill $server 2>/dev/null' EXIT
python3 scripts/web-serve.py --port 0 "$SITE" >"$OUT/server.txt" 2>"$OUT/server.err" </dev/null &
server=$!
for _ in $(seq 100); do
    [ -s "$OUT/server.txt" ] && break
    sleep 0.1
done
base=$(head -n 1 "$OUT/server.txt")
case "$base" in http://127.0.0.1:*) ;; *) die "the server did not start" ;; esac
if [ "$step" = check ]; then
    timeout 1500 node scripts/web-ide-test.mjs --chrome "$CHROME" --url "${base}ide/" "$@" </dev/null
else
    timeout 7200 node scripts/ide-in-page.mjs --chrome "$CHROME" --url "${base}ide/" --base "$base" --out "$OUT" --slow 30 "$step" "$@" </dev/null
fi
