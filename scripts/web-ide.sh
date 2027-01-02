#!/usr/bin/env bash
# Build the QB64-PE IDE as a page in which Run (F5) builds the program in the editor and runs it, without a
# server (docs/adr/1711-*.md), and serve it on this host: open the address in Chrome or Edge, click, type a
# program, press F5.
#
# usage: scripts/web-ide.sh [--build-only] [--port N]
#
# It is published on this repository's Pages site, and nowhere else, by scripts/web-ide-publish.sh from CI
# (docs/adr/1767-*.md). build/web-ide also has the source, the C made from it and the logs, which are not
# published: scripts/apps-check.sh refuses them in the site, scripts/web-unpublished-test.sh in the workflows.
#
# The build runs where emcc is: here when it is on PATH, else in the dev image's emscripten stage through
# scripts/dev.sh, which always uses its own QB64-PE, the pinned one in /opt/qb64pe. Where emcc is on PATH,
# QBOOSTER_QB64PE_DIR names another install. The page's C compiler is our own (docs/adr/1728-*.md), fetched first
# (scripts/fetch-web-llvm.sh, which needs the network once). Then scripts/web-serve.py serves the page on
# http://127.0.0.1:N/ (default 8068) until Ctrl-C, unless --build-only. A first build took 6.5 minutes on an i7-6700, most of it for one part of the IDE, and a
# compile of it needs about 1 GB of memory. QBOOSTER_JOBS (default 2) is how many compiles run at a time. Objects are kept
# in build/web-ide/objects, so a build after a change of the page alone is short.
#
# Everything is in build/web-ide, which this script makes and marks with its file .made-by-web-ide. It
# removes nothing outside it, and refuses to touch a build/web-ide without that mark, behind a symbolic link
# or with one in place of a part of it. One build at a time.
#   tree/     the scratch copy of the source with the insertions (scripts/web-ide-source.mjs)
#   stage/    the files of the install that the IDE reads, its /app in the page
#   objects/  compiled parts (QBOOSTER_CC_CACHE)
#   page/     the page: the IDE as scripts/web-build.sh makes it, JSPI only (#724);
#             run/, a page of scripts/web-run.sh, with the Builder and the frame;
#             web-ide/, what serves the IDE's commands (tools/web-ide/); and
#             credits.html with licenses/, the notices of all that is in the page
#             The IDE's help files are not in it (scripts/web-ide-stage.sh)
#   build.log what scripts/web-build.sh and the compilers print. They quote the source, so of a failed build
#             only scripts/web-ide-log.mjs's part of it is shown: CI's logs are public
set -uo pipefail

ROOT=$(cd "$(dirname "$0")/.." && pwd -P)
DIR=$ROOT/build/web-ide MARK=$ROOT/build/web-ide/.made-by-web-ide
QB=${QBOOSTER_QB64PE_DIR:-/opt/qb64pe}
# more keys on the bar above a phone's keyboard (docs/adr/1779-*.md)
TOUCH='{ "keyboard": { "actions": [ { "label": "Run", "keys": ["F5"] }, { "label": "Save", "keys": ["ControlLeft", "KeyS"] },
    { "label": "Undo", "keys": ["ControlLeft", "KeyZ"] } ] } }'
die() { echo "web-ide: $*" >&2; exit 2; }

BUILD_ONLY=0 PORT=8068
while [ $# -gt 0 ]; do
    case "$1" in
    --build-only) BUILD_ONLY=1; shift ;;
    --port) [ $# -ge 2 ] || die "--port needs a number"; PORT=$2; shift 2 ;;
    *) die "usage: $0 [--build-only] [--port N]" ;;
    esac
done
case "$PORT" in '' | *[!0-9]*) die "--port needs a number, not '$PORT'" ;; esac
cd "$ROOT" || exit 2

for p in "$ROOT/build" "$DIR" "$MARK" "$DIR"/{tree,stage,new,new.obj,page,build.log,objects,objects/.used,objects/.stored}; do
    [ ! -L "$p" ] || die "$p is a symbolic link; nothing was changed"
done
[ ! -e "$DIR" ] || [ -f "$MARK" ] || die "$DIR is not this script's (it has no ${MARK##*/}); nothing was changed. Move it away"
if [ "$BUILD_ONLY" = 0 ]; then
    command -v python3 >/dev/null 2>&1 || die "serving needs python3"
    timeout 20 python3 -c 'import socket, sys
s = socket.socket()
s.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)
s.bind(("127.0.0.1", int(sys.argv[1])))' "$PORT" 2>/dev/null </dev/null ||
        die "cannot use port $PORT on 127.0.0.1; choose another one with --port N. Nothing was built"
fi

# PAGE/credits.html and PAGE/licenses/: QB64-PE's from the install, the kit's, and those that the compiler in
# use brings with it (scripts/web-run.sh)
notices() { # PAGE
    local page=$1 f about
    mkdir -p "$page/licenses" && cp "$QB/licenses/license_qb64.txt" "$page/licenses/QB64-PE.txt" &&
        cp -r "$page/run/kit/licenses" "$page/licenses/kit" && cp -r "$page/run/clang/licenses" "$page/licenses/compiler" || return 1
    about=$(cat "$page/licenses/compiler/SOURCE.txt" 2>/dev/null) || about='Clang and LLD of the LLVM project, compiled to WebAssembly.'
    links() { for f in "$page/licenses/$1"/*; do f=${f##*/}; printf '<li><a href="licenses/%s/%s">%s</a></li>\n' "$1" "$f" "${f%.*}"; done; }
    while IFS= read -r line; do
        case "$line" in
        @KIT@) links kit ;;
        @COMPILER@) links compiler ;;
        @ABOUT-COMPILER@) printf '%s\n' "$about" | sed -e 's/&/\&amp;/g' -e 's/</\&lt;/g' -e 's/>/\&gt;/g' ;;
        *) printf '%s\n' "$line" ;;
        esac
    done <tools/web-ide/credits.html >"$page/credits.html"
}

build() {
    mkdir -p "$DIR" && : >>"$MARK" || exit 2
    exec 9<"$MARK"
    flock -n 9 || die "another build is running in $DIR"
    rm -rf -- "$DIR/tree" "$DIR/stage" "$DIR/new" "$DIR/new.obj" || exit 2
    mkdir -p "$DIR/tree/internal" "$DIR/objects" || exit 2

    scripts/web-run.sh --build-only --name web-ide --compiler own || die "cannot build the run page"

    mkdir -p build/places && sed 's/"line":1447,/"line":1447,"inside":true,/' tools/web-ide/source.json >build/places/source.json && node scripts/web-ide-source.mjs --data build/places --places "$QB/source"
    # the source refers to files of internal/support
    node scripts/web-ide-source.mjs "$QB/source" "$DIR/tree/source" || die "the source in $QB is not the pinned one, see above"
    cp -r "$QB/internal/support" "$DIR/tree/internal/" || exit 2

    scripts/web-ide-stage.sh "$QB" "$DIR/stage" || die "cannot take the IDE's files from $QB"

    : >"$DIR/objects/.used"
    QBOOSTER_JOBS=${QBOOSTER_JOBS:-2} QBOOSTER_CC_CACHE=$DIR/objects scripts/web-build.sh --jspi-only --shell web-ide/shell.mjs --touch "$TOUCH" \
        --fixed-args --credits \
        --title 'QB64-PE IDE' --program /app/qb64pe --data "$DIR/stage@/app" "$DIR/tree/source/qb64pe.bas" "$DIR/new" >"$DIR/build.log" 2>&1 </dev/null || {
        node scripts/web-ide-log.mjs "$DIR/build.log" >&2
        die "cannot build the IDE"
    }
    # objects of older versions
    for o in "$DIR"/objects/*.o; do
        o=${o##*/}
        grep -qx "${o%.o}" "$DIR/objects/.used" || rm -f -- "$DIR/objects/$o"
    done

    mkdir -p "$DIR/new/web-ide" && cp tools/web-ide/{shell,commands,panel,files,help,inside,own,own-files,own-places,standins,unsaved}.mjs tools/web-ide/insert.bas "$DIR/new/web-ide/" && cp -r build/web-run-pages/web-ide "$DIR/new/run" || exit 2
    notices "$DIR/new" || die "cannot make the credits"
    rm -rf -- "$DIR/page" && mv "$DIR/new" "$DIR/page" || exit 2
    echo "web-ide: $DIR/page: $(du -sb "$DIR/page" | cut -f1) bytes"
}

if command -v emcc >/dev/null 2>&1; then
    [ -f build/web-llvm/clang.wasm ] || die "no build/web-llvm: run scripts/fetch-web-llvm.sh first, where there is a network"
    [ -f "$QB/source/qb64pe.bas" ] || die "no QB64-PE source in $QB"
    build
else
    [ -z "${QBOOSTER_QB64PE_DIR:-}" ] || die "QBOOSTER_QB64PE_DIR works only where emcc is on PATH: the dev image uses its own QB64-PE"
    scripts/fetch-web-llvm.sh || die "cannot fetch the compiler"
    QBOOSTER_DEV_TARGET=emscripten scripts/dev.sh scripts/web-ide.sh --build-only || die "the build failed (see above)"
fi
[ "$BUILD_ONLY" = 1 ] && exit 0

echo "web-ide: open the address below in Chrome or Edge on this machine, Ctrl-C to stop" >&2
exec python3 scripts/web-serve.py --port "$PORT" "$DIR/page"
