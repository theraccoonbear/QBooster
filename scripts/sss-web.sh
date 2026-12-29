#!/usr/bin/env bash
# Build SSS's game for the browser into build/web/, and serve it on this host
# (docs/adr/1066-*.md).
#
# usage: scripts/sss-web.sh [--build-only] [--out DIR] [--port N]
#
# --out DIR builds into DIR (an absolute path inside this checkout) instead of
# build/web; its launch tree is DIR-game. Telemetry credentials come from
# SSS_DB_URL and SSS_DB_KEY at build time, and each mode's page carries its own BUILD_TARGET
# (web-jspi, web-asyncify; docs/adr/1486-*.md).
#
# The build runs where emcc is: here when it is on PATH (the dev image's
# emscripten stage: make TARGET=wasm web), else in that image through
# QBOOSTER_DEV_TARGET=emscripten scripts/dev.sh. It makes SSS's launch tree
# (scripts/sss-game.sh --root-only, in build/sss-web/root) and runs
# scripts/web-build.sh on its sss.bas, with the tree's assets/ as the data
# package at /app/assets and the game at /app/sss, started with no arguments:
# the data notice and the callsign prompt appear as in the desktop build
# (the page's ?args= passes arguments, e.g. --no-telem; docs/adr/1067-*.md).
# It is started from /, which the page does not keep: its telemetry CSV, which
# grows with every session, goes to the directory it is started from.
#
# Then, unless --build-only, scripts/web-serve.py serves build/web on
# http://127.0.0.1:N/ (default 8066) until Ctrl-C: open that address in a
# browser on this machine. Serving needs python3 here; nothing else is
# installed or started.
#
# Environment: SSS_DIR (an SSS checkout instead of build/sss), QBOOSTER_ENGINE.
set -uo pipefail

ROOT=$(cd "$(dirname "$0")/.." && pwd -P)
OUT="$ROOT/build/web"
die() { echo "sss-web: $*" >&2; exit 2; }

GAME="$ROOT/build/sss-web"
BUILD_ONLY=0 PORT=8066
while [ $# -gt 0 ]; do
    case "$1" in
    --build-only) BUILD_ONLY=1; shift ;;
    --out) [ $# -ge 2 ] || die "--out needs a directory"; OUT=$2 GAME=$2-game; shift 2 ;;
    --port) [ $# -ge 2 ] || die "--port needs a number"; PORT=$2; shift 2 ;;
    *) die "usage: $0 [--build-only] [--out DIR] [--port N]" ;;
    esac
done

cd "$ROOT" || exit 2
SSS=$(scripts/fetch-sss.sh | tail -n 1) && [ -d "$SSS" ] || die "scripts/fetch-sss.sh failed"
SSS=$(cd "$SSS" && pwd -P)

if command -v emcc >/dev/null 2>&1; then
    # the pad, as the gallery's manifest has it: a page that names no touch controls gets the phone's keyboard
    touch=$(jq -ec '.apps[] | select(.name == "sss") | .touch' apps/apps.json) || die "apps/apps.json names no touch controls for sss"
    SSS_DIR="$SSS" SSS_GAME_OUT="$GAME" scripts/sss-game.sh --root-only || die "cannot make SSS's launch tree"
    scripts/web-build.sh --build-vars "$ROOT/tools/apps/sss/build-vars" --data "$GAME/root/assets@/app/assets" --program /app/sss --start-dir / \
        --title "Super Spaceguy Shooter" --touch "$touch" "$GAME/root/sss.bas" "$OUT" ||
        die "the build failed (see above)"
else
    case "$SSS" in "$ROOT"/*) ;; *) die "the SSS checkout must be inside $ROOT for the container to see it, not $SSS" ;; esac
    echo "sss-web: building in the dev container (emscripten stage)" >&2
    QBOOSTER_DEV_TARGET=emscripten SSS_DIR="$SSS" scripts/dev.sh scripts/sss-web.sh --build-only --out "$OUT" ||
        die "the build failed (see above)"
fi
[ -f "$OUT/index.html" ] || die "no $OUT/index.html"
[ "$BUILD_ONLY" = 1 ] && exit 0

command -v python3 >/dev/null 2>&1 || die "serving needs python3 (or any static server for $OUT)"
echo "sss-web: serving $OUT; open the address below in a browser, Ctrl-C to stop" >&2
exec python3 scripts/web-serve.py --port "$PORT" "$OUT"
