#!/usr/bin/env bash
# The assembled Pages site in headless Chrome (docs/adr/1550-*.md).
#
# usage: scripts/web-site-test.sh               build/site, every check below
#        scripts/web-site-test.sh --sss NAME    build/NAME: the gallery, the redirect and SSS alone, for a
#                                               site that differs from a tested one in SSS's page
#                                               (scripts/sss-publish.sh, docs/adr/1773-*.md; the job site
#                                               after a merge, docs/adr/1802-*.md, addendum)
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
#   - the saves that earlier published versions left in the browser (runtime/tests/browser/sss-saves) are there and
#     read by the game (scripts/web-test-saves.mjs), with each build, with --sss the JSPI one;
#   - each in-repo or pinned app of apps/apps.json, with each build, through the web-test.mjs
#     check of its name (deepcable: keys on the title and the splash, keeps running with the
#     cave's colours; artillery: Space on the title and a shot, keeps running
#     with the sky's colours; qtrek and mars-rescue, the third-party games: their screens by colour from
#     the title to leaving the game, qtrek's high score after a reload, Mars-Rescue's END
#     waiting for a key; revolution: the silence and the length of its opening, its tune, an answer and
#     E, which ends it); the gallery's grid
#     links resolve and a third-party card's credit, licence text and credits page are served;
#   - the buttons for the display size on SSS's page and on deepcable's, by touch too (scripts/web-test-size.mjs, and
#     without a browser scripts/web-test-size-places.mjs; docs/adr/1959-*.md);
#   - each of those apps that has a touch layout in the manifest, with each build, on a phone's
#     screen (--touch 1): played by touch on its on-screen keys, in landscape and portrait, with the
#     controls clear of the canvas (scripts/web-test-touch-keys.mjs; docs/adr/1668-*.md), or, for revolution, by the
#     phone's keyboard in capitals (scripts/web-test-revolution.mjs); on-screen keys also with
#     a wrong mapping, which must fail; and ?touch=0, which must show no controls;
#   - the browser IDE, when the site has it: scripts/web-ide-site-test.sh.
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
SITE=site APPS=1
if [ "${1:-}" = --sss ] && [[ ${2:-} =~ ^[a-z][a-z-]*$ ]]; then
    SITE=$2 APPS=0 OUT=$OUT/$2
    shift 2
fi
[ $# -eq 0 ] || die "usage: $0 [--sss NAME]"
[ -f "$ROOT/build/$SITE/index.html" ] || die "no build/$SITE: run scripts/web-site.sh first"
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
run() { # SECONDS SCRIPT ARGS...
    local limit=$1
    shift
    if timeout "$limit" node "$1" --chrome "$CHROME" "${@:2}" </dev/null; then
        passed=$((passed + 1))
    else
        failed=$((failed + 1))
    fi
}
check() { run "$1" scripts/web-test.mjs "${@:2}"; } # SECONDS ARGS...
# where the screen and the buttons for its size go, without a browser (docs/adr/1959-*.md)
[ "$APPS" = 0 ] || run 60 scripts/web-test-size-places.mjs
check 120 --url "${base}$SITE/" --wasm jspi --check gallery --shot "$OUT/gallery.png"
for mech in jspi asyncify; do
    check 300 --url "${base}$SITE/?args=--no-telem" --wasm "$mech" --check redirect --name "old link"
    check 300 --url "${base}$SITE/apps/sss/?args=--no-telem" --wasm "$mech" --check sss --shot "$OUT/sss-$mech.png"
    if [ "$APPS" = 1 ] || [ "$mech" = jspi ]; then
        run 300 scripts/web-test-saves.mjs --url "${base}$SITE/apps/sss/" --wasm "$mech" runtime/tests/browser/sss-saves/*.json
    fi
    [ "$APPS" = 1 ] || continue
    # the buttons for the display size on a game with a pad and on one with keys (docs/adr/1959-*.md): the page's own
    # work, which is the same with each build
    [ "$mech" != jspi ] || for app in "sss/?args=--no-telem" "sss/?args=--no-telem --touch 1" "deepcable/ --touch 1"; do
        # shellcheck disable=SC2086
        run 240 scripts/web-test-size.mjs --wasm "$mech" --url "${base}site/apps/"$app
    done
    [ "$mech" != jspi ] || for broken in "wake --touch 1 --taps 1" "held --touch 1 --taps 1" "delay"; do
        # shellcheck disable=SC2086
        run 240 scripts/web-test-size.mjs --wasm "$mech" --url "${base}site/apps/sss/?args=--no-telem" --name "broken-${broken%% *}" --broken $broken
    done
    # every in-repo and pinned app of the manifest, with the check of its name in web-test.mjs
    for app in $(jq -r '.apps[] | select(.source.kind == "in-repo" or .source.kind == "pin") | .name' "$ROOT/apps/apps.json"); do
        check 180 --url "${base}site/apps/$app/" --wasm "$mech" --check "$app" --shot "$OUT/$app-$mech.png"
    done
    # the games with a touch layout, played on a phone's screen by their on-screen keys (docs/adr/1668-*.md)
    for app in $(jq -r '.apps[] | select(.touch != null and (.source.kind == "in-repo" or .source.kind == "pin")) | .name' "$ROOT/apps/apps.json"); do
        check 300 --url "${base}site/apps/$app/" --wasm "$mech" --check "$app" --touch 1 --shot "$OUT/$app-touch-$mech.png"
    done
done
if [ "$APPS" = 0 ]; then
    echo "web-site-test: build/$SITE: $passed passed, $failed failed"
    [ "$failed" -eq 0 ]
    exit
fi
# a wrong mapping must be found: the same play with the buttons' codes rotated and the d-pad's directions
# swapped fails (one build is enough), and ?touch=0 gives a touch screen no controls
for app in $(jq -r '.apps[] | select((.touch | type == "object" and has("buttons")) and (.source.kind == "in-repo" or .source.kind == "pin")) | .name' "$ROOT/apps/apps.json"); do
    check 300 --url "${base}site/apps/$app/" --wasm jspi --check "$app" --touch 1 --mutate 1 --expect-fail 1 --name "$app wrong mapping"
done
touchapp=$(jq -r '[.apps[] | select(.touch != null and .source.kind == "in-repo") | .name][0]' "$ROOT/apps/apps.json")
check 120 --url "${base}site/apps/$touchapp/?touch=0" --wasm jspi --check touchoff --touch 1 --name "$touchapp touch=0"
# the browser IDE: its page, its files and two versions of it (docs/adr/1767-*.md)
if [ -d "$ROOT/build/site/ide" ]; then
    if timeout 2400 scripts/web-ide-site-test.sh "$CHROME" "$ROOT/build/site" "$OUT/ide" </dev/null; then passed=$((passed + 1)); else failed=$((failed + 1)); fi
fi
echo "web-site-test: $passed passed, $failed failed"
[ "$failed" -eq 0 ]
