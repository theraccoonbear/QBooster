#!/usr/bin/env bash
# Compares the two compilers of the page that compiles BASIC, our own (scripts/web-llvm.sh) and the interim
# one (scripts/fetch-web-clang.sh), in headless Chrome (docs/adr/1728-*.md): the same results, the page's
# limits, and a table of times, memory and download sizes (scripts/web-llvm-test.mjs says what is checked).
#
# usage: scripts/web-llvm-test.sh [NAME...]     hello deepcable sss large (default: all; sss only with build/sss)
#
# build/web-llvm and build/web-clang must be there already, and build/sss for SSS (scripts/fetch-sss.sh).
# Then, where emcc and Chrome's headless shell are:
#   QBOOSTER_DEV_TARGET=emscripten scripts/dev.sh scripts/web-llvm-test.sh
set -uo pipefail

ROOT=$(cd "$(dirname "$0")/.." && pwd -P)
PAGES=$ROOT/build/web-run-pages LOG=$ROOT/build/web-llvm-test.server
CHROME=${QBOOSTER_CHROME:-/opt/emsdk/chrome/chrome-headless-shell}
die() { echo "web-llvm-test: $*" >&2; exit 2; }
[ -x "$CHROME" ] || die "no Chrome at $CHROME (set QBOOSTER_CHROME; the emscripten stage of the dev image has one)"
for t in emcc node python3; do command -v "$t" >/dev/null 2>&1 || die "no $t here"; done
cd "$ROOT" || exit 2

# for the normal build of a program
timeout 900 make --no-print-directory -s -j "$(nproc)" HTTP=none all </dev/null || die "cannot build the runtime for this machine"
scripts/web-run.sh --build-only --name compare-own --compiler own &&
    scripts/web-run.sh --build-only --name compare-interim --compiler interim || die "cannot build the pages"
sss=()
if [ -f build/sss/sss.bas ]; then
    SSS_DIR=$ROOT/build/sss SSS_GAME_OUT=$ROOT/build/web-llvm-sss scripts/sss-game.sh --root-only || die "cannot make SSS's launch tree"
    sss=(--sss build/web-llvm-sss/root)
fi

server=
trap 'kill $server 2>/dev/null' EXIT
python3 scripts/web-serve.py --port 0 "$PAGES" >"$LOG" 2>&1 </dev/null &
server=$!
for _ in $(seq 100); do
    [ -s "$LOG" ] && break
    sleep 0.1
done
base=$(head -n 1 "$LOG")
case "$base" in http://127.0.0.1:*) ;; *) die "the server did not start: $(cat "$LOG")" ;; esac
timeout 5000 node scripts/web-llvm-test.mjs --chrome "$CHROME" --own "${base}compare-own/" --interim "${base}compare-interim/" \
    --kit build/web-kit ${sss[@]+"${sss[@]}"} "$@" </dev/null
