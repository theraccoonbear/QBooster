#!/usr/bin/env bash
# Tests of the page in which the QB64-PE IDE builds and runs a program by itself (scripts/web-ide.sh,
# docs/adr/1711-*.md).
#
# usage: scripts/web-ide-test.sh [--built] [--show] [NAME...]
#   --built   the page in build/web-ide/page as it is, not built again
#   --show    a failed check prints the IDE's screen; not in CI, whose logs are public (#708)
#   NAME      only these checks of scripts/web-ide-test.mjs
#
# First the scripts themselves (scripts/web-ide-script-test.sh, web-ide-publish-test.sh), then the page is built, and every check
# passes in headless Chrome. Nothing here keeps a screenshot, and CI uploads nothing of build/web-ide.
#
# build/web-clang must be there already (scripts/fetch-web-clang.sh, which needs a network). Then, where emcc,
# QB64-PE and Chrome's headless shell are:
#   QBOOSTER_DEV_TARGET=emscripten scripts/dev.sh make TARGET=wasm web-ide-test
set -uo pipefail

ROOT=$(cd "$(dirname "$0")/.." && pwd -P)
CHROME=${QBOOSTER_CHROME:-/opt/emsdk/chrome/chrome-headless-shell}
die() { echo "web-ide-test: $*" >&2; exit 2; }
BUILT=0 SHOW=()
while :; do
    case "${1:-}" in
    --built) BUILT=1; shift ;;
    --show) SHOW=(--show 1); shift ;;
    --*) die "usage: $0 [--built] [--show] [NAME...]" ;;
    *) break ;;
    esac
done
[ -x "$CHROME" ] || die "no Chrome at $CHROME (set QBOOSTER_CHROME; the emscripten stage of the dev image has one)"
for t in emcc node python3; do command -v "$t" >/dev/null 2>&1 || die "no $t here"; done
cd "$ROOT" || exit 2
mkdir -p build || exit 2
T=$(mktemp -d "$ROOT/build/web-ide-test.XXXXXX") || exit 2
server=
trap 'kill $server 2>/dev/null; rm -rf "$T"' EXIT

failed=0
if [ "$BUILT" = 0 ]; then
    timeout 300 scripts/web-ide-script-test.sh </dev/null || failed=1
    timeout 300 scripts/web-ide-publish-test.sh </dev/null || failed=1
    start=$SECONDS
    scripts/web-ide.sh --build-only </dev/null || die "cannot build the page"
    echo "web-ide-test build: ok ($((SECONDS - start)) s)"
fi

python3 scripts/web-serve.py --port 0 build/web-ide/page >"$T/server.txt" 2>"$T/server.err" </dev/null &
server=$!
for _ in $(seq 100); do
    [ -s "$T/server.txt" ] && break
    sleep 0.1
done
base=$(head -n 1 "$T/server.txt")
case "$base" in http://127.0.0.1:*) ;; *) die "the server did not start: $(cat "$T/server.txt" "$T/server.err")" ;; esac
timeout 1500 node scripts/web-ide-test.mjs --chrome "$CHROME" --url "$base" "${SHOW[@]}" "$@" </dev/null || failed=1
exit $failed
