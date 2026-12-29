#!/usr/bin/env bash
# Build the page that compiles and runs BASIC programs by itself (docs/adr/1731-*.md) into
# build/web-run-pages/page, and serve it on this host: open the address, type a program, press Run. The
# server only hands out files; the compiler runs in the browser.
#
# usage: scripts/web-run.sh [--build-only] [--port N] [--name NAME] [--compiler interim|own]
#
# The build runs where emcc is: here when it is on PATH, else in the dev image's emscripten stage
# through scripts/dev.sh. --compiler says which Clang and LLD the page gets (docs/adr/1728-*.md): the
# interim package, the default, which is fetched first (scripts/fetch-web-clang.sh, which needs the network
# once), or our own build of LLVM (scripts/fetch-web-llvm.sh, the same). Then
# scripts/web-serve.py serves the page on http://127.0.0.1:N/ (default 8067) until Ctrl-C, unless
# --build-only. A port in use is reported before anything is built.
#
# Pages are in build/web-run-pages, which only this script uses, each in the directory NAME: lower-case
# letters, digits and hyphens, default page. A page is built in a new directory beside them (.work.*,
# from mktemp) and then takes the place of the old one. Nothing is removed but that directory and a page
# that this script made, known by its file .made-by-web-run; anything else at NAME is refused, and so is
# a symbolic link at build, build/web-kit, build/web-run-pages or NAME. A build that is killed can leave its .work.*.
#
# With another port a second instance can run beside a first one. With the same name both serve the same
# directory: the first then hands out the new files too, and a page opened from it before should be
# reloaded. Another name keeps them apart.
#
# A page has:
#   index.html, page.mjs, frame.mjs, build.mjs, worker.mjs   the page, the part that shows a program's
#                     frame, the part that builds programs, its worker (tools/web-run/)
#   program/          the frame a program runs in: the browser page code (runtime/backends/browser/)
#                     unchanged, started by program.js
#   kit/              the kit (scripts/web-kit.sh)
#   clang/            the compiler: the interim one with its headers, and rodata.o for its linker
#                     (tools/web-run/rodata.c), or our own, which uses the kit's headers. Its licenses/, with what
#                     it was built from, and the kit's are not downloaded by build.mjs
#   qbooster/         qbooster as WebAssembly
#   files.json        the size and SHA-256 of each file build.mjs downloads, and an id over all of them
#
# This page is not published. Its Builder, compiler and kit are, only as a part of the browser IDE on the
# Pages site (docs/adr/1767-*.md); scripts/apps-check.sh refuses them anywhere else in the site, and
# scripts/web-unpublished-test.sh in the workflows' uploads.
set -uo pipefail

ROOT=$(cd "$(dirname "$0")/.." && pwd -P)
PAGES=$ROOT/build/web-run-pages CLANG=$ROOT/build/web-clang LLVM=$ROOT/build/web-llvm KIT=$ROOT/build/web-kit
MARK=.made-by-web-run WORK=
trap '[ -z "$WORK" ] || rm -rf -- "$WORK"' EXIT
die() { echo "web-run: $*" >&2; exit 2; }

BUILD_ONLY=0 PORT=8067 NAME=page COMPILER=interim
while [ $# -gt 0 ]; do
    case "$1" in
    --build-only) BUILD_ONLY=1; shift ;;
    --port) [ $# -ge 2 ] || die "--port needs a number"; PORT=$2; shift 2 ;;
    --name) [ $# -ge 2 ] || die "--name needs a name"; NAME=$2; shift 2 ;;
    --compiler) [ $# -ge 2 ] || die "--compiler needs interim or own"; COMPILER=$2; shift 2 ;;
    *) die "usage: $0 [--build-only] [--port N] [--name NAME] [--compiler interim|own]" ;;
    esac
done
# each letter by itself: a range such as a-z can take in others, depending on the locale
case "$NAME" in '' | *[!abcdefghijklmnopqrstuvwxyz0123456789-]*) die "--name takes lower-case letters, digits and hyphens, not '$NAME'" ;; esac
case "$COMPILER" in
interim | own) ;;
*) die "--compiler is interim or own, not '$COMPILER'" ;;
esac
DEST=$PAGES/$NAME
cd "$ROOT" || exit 2

own() { # the place of the page is free, or holds a page of this script
    local p
    for p in "$ROOT/build" "$KIT" "$PAGES" "$DEST" "$DEST/$MARK"; do
        [ ! -L "$p" ] || die "$p is a symbolic link; nothing was changed. Remove the link and run this again"
    done
    [ ! -e "$DEST" ] || { [ -d "$DEST" ] && [ -f "$DEST/$MARK" ]; } ||
        die "$DEST is not a page of this script (it has no $MARK); nothing was changed. Move it away, or choose another --name"
}
own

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
    mkdir -p "$PAGES" && WORK=$(mktemp -d "$PAGES/.work.XXXXXX") || exit 2
    local OUT=$WORK/new
    mkdir -p "$OUT/program" "$OUT/kit" "$OUT/clang" "$OUT/qbooster" || exit 2
    scripts/web-kit.sh "$KIT" || die "cannot build the kit"
    cp -r "$KIT"/{manifest.json,glue,lib,runtime,sys,clang,licenses} "$OUT/kit/" || exit 2
    if [ "$COMPILER" = own ]; then
        cp -r "$LLVM"/{clang.mjs,clang.wasm,licenses} "$OUT/clang/" && cp "$LLVM/manifest.json" "$OUT/clang/licenses/" || exit 2
        jq -r '"Clang and LLD of the LLVM project, compiled to WebAssembly by QBooster from commit \(.llvm.commit) of https://github.com/llvm/llvm-project, whose files were not changed, with Emscripten \(.emscripten). The manifest has the options of the build and the SHA-256 of each file."' \
            "$LLVM/manifest.json" >"$OUT/clang/licenses/SOURCE.txt" || exit 2
    else
        cp -r "$CLANG"/{clang.mjs,include,licenses} "$CLANG"/*.wasm "$OUT/clang/" || exit 2
        local llvm
        llvm=$(cd "$(dirname "$(command -v emcc)")/../bin" && pwd -P)
        quiet "$llvm/clang" -target wasm32-unknown-emscripten -std=c99 -Wall -Wextra -O2 -c tools/web-run/rodata.c -o "$OUT/clang/rodata.o"
    fi
    # the compiler's own command line, over files in memory; the stack is a native program's
    quiet emcc -std=c99 -O2 -Wall -Wextra compiler/src/*.c -o "$OUT/qbooster/qbooster.mjs" -sMODULARIZE=1 -sEXPORT_ES6=1 \
        -sENVIRONMENT=web,worker -sINVOKE_RUN=0 -sEXIT_RUNTIME=1 -sALLOW_MEMORY_GROWTH=1 -sSTACK_SIZE=8388608 \
        -sFORCE_FILESYSTEM=1 -sEXPORTED_RUNTIME_METHODS=FS,callMain,HEAPU8

    cp tools/web-run/{index.html,page.mjs,frame.mjs,build.mjs,worker.mjs} "$OUT/" || exit 2
    cp tools/web-run/program.js runtime/backends/browser/page.js "$OUT/program/" || exit 2
    # the page of every browser program, with program.js in place of its two scripts and their loader
    sed -e '/<!-- run in this order/d' -e '/<template id="scripts">/,/<\/template>/d' -e 's|^<script>$|<script src="program.js"></script>\n&|' \
        runtime/backends/browser/index.html | sed '/^<script>$/,/^<\/script>$/d' >"$OUT/program/index.html" || exit 2
    [ "$(grep -c '<script' "$OUT/program/index.html")" = 1 ] && grep -q '<script src="program.js">' "$OUT/program/index.html" && ! grep -q qbrtLoad "$OUT/program/index.html" ||
        die "runtime/backends/browser/index.html has other scripts than config.js, page.js and their loader"

    (cd "$OUT" && find kit clang qbooster -type f ! -path 'kit/licenses/*' ! -path 'clang/licenses/*' -print0 | sort -z | xargs -0 sha256sum) >"$WORK/sums" || exit 2
    (cd "$OUT" && while read -r sum path; do printf '%s\t%s\t%s\n' "$path" "$(stat -c %s "$path")" "$sum"; done) <"$WORK/sums" |
        jq -Rn --arg id "$(sha256sum <"$WORK/sums" | cut -d' ' -f1)" \
            '{$id, files: ([inputs / "\t" | {(.[0]): {size: (.[1] | tonumber), sha256: .[2]}}] | add)}' >"$OUT/files.json" || die "cannot write files.json"
    echo "scripts/web-run.sh made this directory and may replace it" >"$OUT/$MARK"
    own
    [ ! -e "$DEST" ] || mv "$DEST" "$WORK/old" || exit 2
    if ! mv "$OUT" "$DEST"; then
        [ ! -e "$WORK/old" ] || mv "$WORK/old" "$DEST" || { echo "web-run: the page from before is in $WORK/old" >&2; WORK=; }
        exit 2
    fi
    rm -rf -- "$WORK"
    WORK=
    echo "web-run: $DEST: $(jq -r '"\(.files | length) files to download, \([.files[].size] | add) bytes"' "$DEST/files.json")"
}
quiet() { # CMD...: must succeed and print nothing
    local said
    said=$(timeout 900 "$@" </dev/null 2>&1) && [ -z "$said" ] || die "$1 failed or printed output: ${said:0:4000}"
}

if command -v emcc >/dev/null 2>&1; then
    if [ "$COMPILER" = own ]; then
        [ -f "$LLVM/clang.wasm" ] || die "no $LLVM: run scripts/fetch-web-llvm.sh first, where there is a network"
    else
        [ -f "$CLANG/clang.mjs" ] || die "no $CLANG: run scripts/fetch-web-clang.sh first, where there is a network"
    fi
    build
else
    fetch=scripts/fetch-web-clang.sh
    [ "$COMPILER" = interim ] || fetch=scripts/fetch-web-llvm.sh
    "$fetch" || die "cannot fetch the compiler"
    QBOOSTER_DEV_TARGET=emscripten scripts/dev.sh scripts/web-run.sh --build-only --name "$NAME" --compiler "$COMPILER" || die "the build failed (see above)"
fi
[ "$BUILD_ONLY" = 1 ] && exit 0

echo "web-run: open the address below in Chrome or Edge on this machine, Ctrl-C to stop" >&2
exec python3 scripts/web-serve.py --port "$PORT" "$DEST"
