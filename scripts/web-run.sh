#!/usr/bin/env bash
# Build the page that compiles and runs BASIC programs by itself (docs/adr/1731-*.md) into
# build/web-run, and serve it on this host: open the address, type a program, press Run. The server
# only hands out files; the compiler runs in the browser.
#
# usage: scripts/web-run.sh [--build-only] [--port N] [--out DIR]
#
# The build runs where emcc is: here when it is on PATH, else in the dev image's emscripten stage
# through scripts/dev.sh. The interim compiler is fetched first (scripts/fetch-web-clang.sh, which
# needs the network once). Then scripts/web-serve.py serves build/web-run on http://127.0.0.1:N/
# (default 8067) until Ctrl-C, unless --build-only. A port in use is reported before anything is built.
#
# The build goes to DIR.new, which then takes the place of DIR (inside the repository; default
# build/web-run). With another port a second instance can run beside a first one, but both serve the same
# directory: the first then hands out the new files too, and a page opened from it before should be
# reloaded. --out keeps them apart. A DIR with something else in it is refused.
#
# build/web-run gets:
#   index.html, page.mjs, build.mjs, worker.mjs   the page, the part that builds programs, its worker
#                     (tools/web-run/)
#   program/          the frame a program runs in: the browser page code (runtime/backends/browser/)
#                     unchanged, started by program.js
#   kit/              the kit (scripts/web-kit.sh)
#   clang/            the interim compiler, and rodata.o for its linker (tools/web-run/rodata.c)
#   qbooster/         qbooster as WebAssembly
#   files.json        the size and SHA-256 of each file build.mjs downloads, and an id over all of them
#
# None of this is published: no release, package, Pages site or CI artifact may hold it without an
# explicit go-ahead (docs/adr/1728-*.md). scripts/apps-check.sh refuses it in the site, and
# scripts/web-unpublished-test.sh in the workflows' uploads.
set -uo pipefail

ROOT=$(cd "$(dirname "$0")/.." && pwd -P)
DEST=$ROOT/build/web-run CLANG=$ROOT/build/web-clang KIT=$ROOT/build/web-kit
die() { echo "web-run: $*" >&2; exit 2; }

BUILD_ONLY=0 PORT=8067
while [ $# -gt 0 ]; do
    case "$1" in
    --build-only) BUILD_ONLY=1; shift ;;
    --port) [ $# -ge 2 ] || die "--port needs a number"; PORT=$2; shift 2 ;;
    --out) [ $# -ge 2 ] || die "--out needs a directory"; DEST=$2; shift 2 ;;
    *) die "usage: $0 [--build-only] [--port N] [--out DIR]" ;;
    esac
done
cd "$ROOT" || exit 2
case "$DEST" in /*) ;; *) DEST=$ROOT/$DEST ;; esac
DEST=${DEST%/}
case "$DEST/" in *//* | */../* | */./*) die "--out must be a plain path, not $DEST" ;; "$ROOT"/build/?*) ;; *) die "--out must be a directory under $ROOT/build, not $DEST" ;; esac
[ ! -e "$DEST" ] || [ -f "$DEST/files.json" ] || die "$DEST is there and is not a page of this script"
OUT=$DEST.new

if [ "$BUILD_ONLY" = 0 ]; then
    command -v python3 >/dev/null 2>&1 || die "serving needs python3 (or --build-only and any static server for $DEST)"
    case "$PORT" in '' | *[!0-9]*) die "--port needs a number, not '$PORT'" ;; esac
    timeout 20 python3 -c 'import socket, sys
s = socket.socket()
s.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)
s.bind(("127.0.0.1", int(sys.argv[1])))' "$PORT" 2>/dev/null </dev/null ||
        die "cannot use port $PORT on 127.0.0.1. If another run of this script has it, http://127.0.0.1:$PORT/ is the page. Choose another port with --port N; nothing was built"
fi

build() {
    rm -rf "$OUT"
    mkdir -p "$OUT/program" "$OUT/kit" "$OUT/clang" "$OUT/qbooster" || exit 2
    scripts/web-kit.sh "$KIT" || die "cannot build the kit"
    cp -r "$KIT"/{manifest.json,glue,lib,runtime,sys,clang,licenses} "$OUT/kit/" || exit 2
    cp -r "$CLANG"/{clang.mjs,include} "$CLANG"/*.wasm "$OUT/clang/" || exit 2
    local llvm
    llvm=$(cd "$(dirname "$(command -v emcc)")/../bin" && pwd -P)
    quiet "$llvm/clang" -target wasm32-unknown-emscripten -std=c99 -Wall -Wextra -O2 -c tools/web-run/rodata.c -o "$OUT/clang/rodata.o"
    # the compiler's own command line, over files in memory; the stack is a native program's
    quiet emcc -std=c99 -O2 -Wall -Wextra compiler/src/*.c -o "$OUT/qbooster/qbooster.mjs" -sMODULARIZE=1 -sEXPORT_ES6=1 \
        -sENVIRONMENT=web,worker -sINVOKE_RUN=0 -sEXIT_RUNTIME=1 -sALLOW_MEMORY_GROWTH=1 -sSTACK_SIZE=8388608 \
        -sFORCE_FILESYSTEM=1 -sEXPORTED_RUNTIME_METHODS=FS,callMain,HEAPU8

    cp tools/web-run/{index.html,page.mjs,build.mjs,worker.mjs} "$OUT/" || exit 2
    cp tools/web-run/program.js runtime/backends/browser/page.js "$OUT/program/" || exit 2
    # the page of every browser program, with program.js in place of its two scripts
    sed -e '/<script src="config.js"><\/script>/d' -e 's|<script src="page.js"></script>|<script src="program.js"></script>|' \
        runtime/backends/browser/index.html >"$OUT/program/index.html" || exit 2
    [ "$(grep -c '<script' "$OUT/program/index.html")" = 1 ] && grep -q '<script src="program.js">' "$OUT/program/index.html" ||
        die "runtime/backends/browser/index.html has other scripts than config.js and page.js"

    (cd "$OUT" && find kit clang qbooster -type f ! -path 'kit/licenses/*' -print0 | sort -z | xargs -0 sha256sum) >"$OUT.sums" || exit 2
    (cd "$OUT" && while read -r sum path; do printf '%s\t%s\t%s\n' "$path" "$(stat -c %s "$path")" "$sum"; done) <"$OUT.sums" |
        jq -Rn --arg id "$(sha256sum <"$OUT.sums" | cut -d' ' -f1)" \
            '{$id, files: ([inputs / "\t" | {(.[0]): {size: (.[1] | tonumber), sha256: .[2]}}] | add)}' >"$OUT/files.json" || die "cannot write files.json"
    rm "$OUT.sums"
    rm -rf "$DEST.old"
    [ ! -e "$DEST" ] || mv "$DEST" "$DEST.old" || exit 2
    mv "$OUT" "$DEST" || exit 2
    rm -rf "$DEST.old"
    echo "web-run: $DEST: $(jq -r '"\(.files | length) files to download, \([.files[].size] | add) bytes"' "$DEST/files.json")"
}
quiet() { # CMD...: must succeed and print nothing
    local said
    said=$(timeout 900 "$@" </dev/null 2>&1) && [ -z "$said" ] || die "$1 failed or printed output: ${said:0:4000}"
}

if command -v emcc >/dev/null 2>&1; then
    [ -f "$CLANG/clang.mjs" ] || die "no $CLANG: run scripts/fetch-web-clang.sh first, where there is a network"
    build
else
    scripts/fetch-web-clang.sh || die "cannot fetch the compiler"
    QBOOSTER_DEV_TARGET=emscripten scripts/dev.sh scripts/web-run.sh --build-only --out "$DEST" || die "the build failed (see above)"
fi
[ "$BUILD_ONLY" = 1 ] && exit 0

echo "web-run: open the address below in Chrome or Edge on this machine, Ctrl-C to stop" >&2
exec python3 scripts/web-serve.py --port "$PORT" "$DEST"
