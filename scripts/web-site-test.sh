#!/usr/bin/env bash
# The assembled Pages site in headless Chrome (docs/adr/1550-*.md).
#
# usage: scripts/web-site-test.sh
#
# Serves build/ on 127.0.0.1 with scripts/web-serve.py, so the site (build/site,
# made by scripts/web-site.sh) is under the sub-path /site/, as a preview is
# under pr-N/. Then scripts/web-test.mjs checks:
#   - gallery: the front page stays at /site/, lists SSS as the hero, and its
#     link and the shared runtime load; its screenshot is build/site-test/gallery.png;
#   - redirect, with each of the JSPI and the Asyncify build: an old-style link
#     (/site/?args=--no-telem, the harness adding ?wasm=) ends at /site/apps/sss/
#     with both parameters, the page starts, its saves keep the databases they had
#     when SSS's page was the root, and a link with only a fragment reaches SSS;
#   - sss, with each build: /site/apps/sss/ runs SSS for 600 frames with audio;
#   - each in-repo or pinned app of apps/apps.json, with each build, through the web-test.mjs
#     check of its name (deepcable: keys on the title and the splash, keeps running with the
#     cave's colours; artillery: Space on the title and a shot, keeps running
#     with the sky's colours; qtrek and mars-rescue, the third-party games: their screens by colour from
#     the title to leaving the game, Mars-Rescue's END waiting for a key); the gallery's grid
#     links resolve and a third-party card's credit, licence text and credits page are served.
#
# Runs in the dev image's emscripten stage, which has node, python3 and Chrome's
# headless shell (QBOOSTER_CHROME):
#   QBOOSTER_DEV_TARGET=emscripten scripts/dev.sh scripts/web-site-test.sh
# Every program runs under a time limit; the server is stopped by its process id.
set -uo pipefail

ROOT=$(cd "$(dirname "$0")/.." && pwd -P)
OUT=$ROOT/build/site-test
CHROME=${QBOOSTER_CHROME:-/opt/emsdk/chrome/chrome-headless-shell}
die() { echo "web-site-test: $*" >&2; exit 2; }

[ -x "$CHROME" ] || die "no Chrome at $CHROME (set QBOOSTER_CHROME; the emscripten stage of the dev image has one)"
for t in node python3; do command -v "$t" >/dev/null 2>&1 || die "no $t here"; done
[ -f "$ROOT/build/site/index.html" ] || die "no build/site: run scripts/web-site.sh first"
cd "$ROOT" || exit 2
rm -rf "$OUT"
mkdir -p "$OUT" || exit 2

server=
trap 'kill $server 2>/dev/null' EXIT
python3 scripts/web-serve.py --port 0 "$ROOT/build" >"$OUT/server.txt" 2>&1 </dev/null &
server=$!
for _ in $(seq 100); do
    [ -s "$OUT/server.txt" ] && break
    sleep 0.1
done
base=$(head -n 1 "$OUT/server.txt")
case "$base" in http://127.0.0.1:*) ;; *) die "the server did not start: $(cat "$OUT/server.txt")" ;; esac

failed=0 passed=0
check() { # SECONDS ARGS...
    local limit=$1
    shift
    if timeout "$limit" node scripts/web-test.mjs --chrome "$CHROME" "$@" </dev/null; then
        passed=$((passed + 1))
    else
        failed=$((failed + 1))
    fi
}
check 120 --url "${base}site/" --wasm jspi --check gallery --shot "$OUT/gallery.png"
for mech in jspi asyncify; do
    check 300 --url "${base}site/?args=--no-telem" --wasm "$mech" --check redirect --name "old link"
    check 300 --url "${base}site/apps/sss/?args=--no-telem" --wasm "$mech" --check sss --shot "$OUT/sss-$mech.png"
    # every in-repo and pinned app of the manifest, with the check of its name in web-test.mjs
    for app in $(jq -r '.apps[] | select(.source.kind == "in-repo" or .source.kind == "pin") | .name' "$ROOT/apps/apps.json"); do
        check 180 --url "${base}site/apps/$app/" --wasm "$mech" --check "$app" --shot "$OUT/$app-$mech.png"
    done
done
echo "web-site-test: $passed passed, $failed failed"
[ "$failed" -eq 0 ]
