#!/usr/bin/env bash
# Build SSS's game with qbooster and the SDL2 backend, and play it in a window.
#
# usage: scripts/sss-play.sh [--check] [SSS ARGS...]
#
# The build runs in the dev container (scripts/dev.sh), which has SDL2's
# development files: scripts/sss-game.sh with BACKEND=sdl2 and
# SSS_GAME_OUT=build/sss-play, so the harnesses' build/sss-game is left alone.
# The game then runs on this host, which needs only SDL2's runtime library
# (libSDL2-2.0.so.0) and a display. It runs from build/sss-play/root, the
# launch tree sss-game.sh makes (links to the SSS checkout's entries), so the
# files SSS reads at run time resolve as in the checkout; a qbooster program
# makes its executable's directory current, so the binary is copied there.
#
# With no SSS ARGS the game starts with --no-telem, which skips the telemetry
# consent screen. Any SSS ARGS replace that default (sss --help lists them).
# Keys come from SDL key events (ADR-1055) and game controllers from SDL's
# joystick API (ADR-1056); the mouse is not wired yet (#55); sound plays on
# SDL's default device (ADR-1057).
#
# --check builds, checks that ldd finds every library, and runs 180 frames with
# SDL's dummy video and audio drivers instead of opening a window.
#
# Environment: SSS_PLAY_TIMEOUT (seconds the game may run, default 14400),
# SSS_DIR (an SSS checkout instead of build/sss), QBOOSTER_ENGINE (see dev.sh).
set -uo pipefail

ROOT=$(cd "$(dirname "$0")/.." && pwd -P)
OUT="$ROOT/build/sss-play"
LIMIT=${SSS_PLAY_TIMEOUT:-14400}

die() { echo "sss-play: $*" >&2; exit 2; }

CHECK=0
if [ "${1:-}" = --check ]; then
    CHECK=1
    shift
fi

cd "$ROOT" || exit 2
# fetched on this host: the container has no network
SSS=$(scripts/fetch-sss.sh | tail -n 1) && [ -d "$SSS" ] || die "scripts/fetch-sss.sh failed"
SSS=$(cd "$SSS" && pwd -P)
case "$SSS" in "$ROOT"/*) ;; *) die "the SSS checkout must be inside $ROOT for the container to see it, not $SSS" ;; esac

echo "sss-play: building sss.bas with BACKEND=sdl2 in the dev container" >&2
scripts/dev.sh env BACKEND=sdl2 SSS_DIR="$SSS" SSS_GAME_OUT="$OUT" scripts/sss-game.sh sss.bas ||
    die "the build failed (see above)"
[ -x "$OUT/sss" ] && [ -d "$OUT/root" ] || die "no $OUT/sss or $OUT/root"
cp -f "$OUT/sss" "$OUT/root/sss" || die "cannot copy the game into $OUT/root"

missing=$(timeout 20 ldd "$OUT/root/sss" </dev/null 2>&1 | grep 'not found')
[ -z "$missing" ] || die "libraries missing on this host (SDL2's runtime, libSDL2-2.0.so.0, is the one to install):
$missing"

cd "$OUT/root" || exit 2
if [ "$CHECK" = 1 ]; then
    settings=$(mktemp -d)
    timeout 20 env SDL_VIDEODRIVER=dummy SDL_AUDIODRIVER=dummy QBRT_WINDOW_REQUIRED=1 \
        ./sss --frames 180 --no-telem --settings-dir "$settings" </dev/null >"$OUT/check.log" 2>&1
    status=$?
    rm -rf "$settings"
    [ "$status" -eq 0 ] || { tail -n 20 "$OUT/check.log" >&2; die "the check run failed (status $status)"; }
    echo "sss-play: $OUT/root/sss runs here: 180 frames under SDL's dummy drivers, exit 0"
    exit 0
fi

[ -n "${DISPLAY:-}${WAYLAND_DISPLAY:-}" ] || die "no display (neither DISPLAY nor WAYLAND_DISPLAY is set)"
[ $# -gt 0 ] || set -- --no-telem
echo "sss-play: starting $OUT/root/sss $* (close the window to quit)" >&2
exec timeout "$LIMIT" ./sss "$@" </dev/null
