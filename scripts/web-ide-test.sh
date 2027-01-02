#!/usr/bin/env bash
# Tests of the page in which the QB64-PE IDE builds and runs a program by itself (scripts/web-ide.sh,
# docs/adr/1711-*.md).
#
# usage: scripts/web-ide-test.sh [--built] [--show] [NAME...]
#   --built   the page in build/web-ide/page as it is, not built again
#   --show    a failed check prints the IDE's screen; not in CI, whose logs are public (#708)
#   NAME      only these checks of scripts/web-ide-test.mjs, or self
#
# First the page's store of unsaved text and the scripts themselves (scripts/web-ide-unsaved-test.sh,
# web-ide-script-test.sh, web-ide-publish-test.sh), then the page is built, and every check passes in headless
# Chrome. Last, self: the page's Builder builds the IDE's own source (scripts/web-ide-self.mjs), and a page with the
# IDE that it made passes the check run. Nothing here keeps a screenshot, and CI uploads nothing of build/web-ide.
#
# build/web-llvm must be there already (scripts/fetch-web-llvm.sh, which needs a network). Then, where emcc,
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
timeout 60 scripts/web-ide-unsaved-test.sh </dev/null || failed=1
if [ "$BUILT" = 0 ]; then
    timeout 300 scripts/web-ide-script-test.sh </dev/null || failed=1
    timeout 300 scripts/web-ide-publish-test.sh </dev/null || failed=1
    start=$SECONDS
    scripts/web-ide.sh --build-only </dev/null || die "cannot build the page"
    echo "web-ide-test build: ok ($((SECONDS - start)) s)"
fi

serve() { # DIR: sets base
    [ -z "$server" ] || kill "$server"
    : >"$T/server.txt"
    python3 scripts/web-serve.py --port 0 "$1" >"$T/server.txt" 2>"$T/server.err" </dev/null &
    server=$!
    for _ in $(seq 100); do
        [ -s "$T/server.txt" ] && break
        sleep 0.1
    done
    base=$(head -n 1 "$T/server.txt")
    case "$base" in http://127.0.0.1:*) ;; *) die "the server did not start: $(cat "$T/server.txt" "$T/server.err")" ;; esac
}
serve build/web-ide/page
SELF=1 names=()
for n in "$@"; do [ "$n" = self ] || names+=("$n"); done
[ $# -eq 0 ] || [ ${#names[@]} -lt $# ] || SELF=0
if [ $# -eq 0 ] || [ ${#names[@]} -gt 0 ]; then
    timeout 1500 node scripts/web-ide-test.mjs --chrome "$CHROME" --url "$base" "${SHOW[@]}" "${names[@]}" </dev/null || failed=1
fi
mutant() { # NAME FILE REGEX TEXT CHECKS...
    echo "mutant $1"
    rm -rf "$T/mutant" && cp -r build/web-ide/page "$T/mutant"
    node scripts/web-mutant.mjs "$T/mutant/$2" "$3" "$4"
    serve "$T/mutant"
    timeout 300 node scripts/web-ide-test.mjs --chrome "$CHROME" --url "$base" "${@:5}" </dev/null | sed 's/^/mutant: /'
}
if [ $# -eq 0 ]; then
    mutant "no sizes" jspi/qb64pe.js 'resizes ?= ?mode ?> ?0' 'resizes=false' grid
    mutant "no size again" web-ide/commands.mjs 'Module\.qbrtResizeAgain\(\);' '' grid
    mutant "no button over a program" web-ide/panel.mjs 'SIZE\?\.cover\(' 'SIZE?.nothing?.(' size
    serve build/web-ide/page
fi
if [ "$SELF" = 1 ]; then
    if timeout 600 node scripts/web-ide-self.mjs --chrome "$CHROME" --url "$base" --tree build/web-ide/tree --out "$T/built" </dev/null; then
        cp -r build/web-ide/page "$T/page" && rm "$T"/page/jspi/* && cp "$T"/built/qb64pe.{js,wasm} "$T/page/jspi/" || exit 2
        serve "$T/page"
        timeout 300 node scripts/web-ide-test.mjs --chrome "$CHROME" --url "$base" "${SHOW[@]}" run </dev/null || failed=1
    else
        failed=1
    fi
fi
exit $failed
