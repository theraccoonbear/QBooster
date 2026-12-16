#!/usr/bin/env bash
# The browser page in headless Chrome, with both builds (docs/adr/1066-*.md).
#
# usage: scripts/web-test.sh [--no-sss] [NAME...]
#
# Builds each input case NAME (default: the list below) for the browser with
# scripts/web-build.sh into build/web-test/NAME, and SSS's game into build/web
# (scripts/sss-web.sh --build-only) unless --no-sss; serves build/ on
# 127.0.0.1 with scripts/web-serve.py, so every page is under a sub-path as on
# a project site; then, for the JSPI and the Asyncify build each, runs
# scripts/web-test.mjs in headless Chrome: every case must print its blessed
# output with its input script played as Chrome key and mouse events, and SSS
# must run 600 frames with audio and no error. On an emulated touch screen
# (docs/adr/1071-*.md): win_mouse_touch with its mouse input as touches, the
# touch controls' pad (runtime/tests/pads/touch.bas, built into
# build/web-test/touch-pad) against runtime/tests/pads/touch.txt, and SSS on a
# phone's screen in landscape and portrait with the controls clear of the game.
#
# The cases: those whose input the browser can give as a person would. Not
# run here: the cases that press Caps Lock or Num Lock (the lock state
# headless Chrome reports with DevTools key events does not follow the
# script's lock presses: win_keys_caps saw Caps Lock still on after its second
# press; keys.js follows the browser's lock state, and
# scripts/browser-keys-test.sh checks it with every lock case), the
# cases on text screens (no backend draws a text page in a window yet), and
# the cases whose window behaviour a page does not have (a close button for
# _EXIT, full screen without a user's gesture).
#
# Runs in the dev image's emscripten stage, which has emcc, node, python3 and
# Chrome's headless shell (QBOOSTER_CHROME):
#   QBOOSTER_DEV_TARGET=emscripten scripts/dev.sh make TARGET=wasm web-test
# Every program runs under a time limit; the server and the browsers it starts
# are stopped by their process ids.
set -uo pipefail

ROOT=$(cd "$(dirname "$0")/.." && pwd -P)
OUT="$ROOT/build/web-test"
CHROME=${QBOOSTER_CHROME:-/opt/emsdk/chrome/chrome-headless-shell}
die() { echo "web-test: $*" >&2; exit 2; }

SSS=1
if [ "${1:-}" = --no-sss ]; then
    SSS=0
    shift
fi
CASES=("$@")
if [ ${#CASES[@]} -eq 0 ]; then
    CASES=(win_keys_hit win_keys_shift win_keys_ctrl_alt win_keydown win_keyclear win_sleep_key win_alt_enter
        win_mouse win_mouse_device win_mouse_touch win_exit_mouse win_resize_stretch)
    for f in "$ROOT"/conformance/win_keyboard_*.bas; do
        [ -f "$f" ] || continue
        grep -q "^'> .*\(Caps_Lock\|Num_Lock\)" "$f" || CASES+=("$(basename "$f" .bas)")
    done
fi
# the cases also played as touches; with any of them, the touch controls' pad
TOUCH=()
for name in "${CASES[@]}"; do
    case $name in win_mouse_touch) TOUCH+=("$name") ;; esac
done

[ -x "$CHROME" ] || die "no Chrome at $CHROME (set QBOOSTER_CHROME; the emscripten stage of the dev image has one)"
for t in emcc node python3; do command -v "$t" >/dev/null 2>&1 || die "no $t here"; done
cd "$ROOT" || exit 2

rm -rf "$OUT"
mkdir -p "$OUT" || exit 2
for name in "${CASES[@]}"; do
    [ -f "conformance/$name.bas" ] || die "no conformance/$name.bas"
    scripts/web-build.sh "conformance/$name.bas" "$OUT/$name" >/dev/null || die "cannot build $name for the browser"
done
if [ ${#TOUCH[@]} -gt 0 ]; then
    scripts/web-build.sh runtime/tests/pads/touch.bas "$OUT/touch-pad" >/dev/null || die "cannot build touch.bas for the browser"
fi
if [ "$SSS" = 1 ]; then
    scripts/sss-web.sh --build-only || die "cannot build SSS for the browser"
fi

python3 scripts/web-serve.py --port 0 "$ROOT/build" >"$OUT/server.txt" 2>&1 </dev/null &
server=$!
trap 'kill "$server" 2>/dev/null' EXIT
for _ in $(seq 100); do
    [ -s "$OUT/server.txt" ] && break
    sleep 0.1
done
base=$(head -n 1 "$OUT/server.txt")
case "$base" in http://127.0.0.1:*) ;; *) die "the server did not start: $(cat "$OUT/server.txt")" ;; esac

failed=0 passed=0
check() { # SECONDS ARGS...: one run of web-test.mjs, counted
    local limit=$1
    shift
    if timeout "$limit" node scripts/web-test.mjs --chrome "$CHROME" "$@" </dev/null; then
        passed=$((passed + 1))
    else
        failed=$((failed + 1))
    fi
}
for mech in jspi asyncify; do
    for name in "${CASES[@]}"; do
        # at 1:1, as a desktop window shows it, so that the pointer positions
        # beyond the screen the scripts use are inside the browser's viewport
        check 180 --url "${base}web-test/$name/?scale=1" --wasm "$mech" \
            --check case --case "conformance/$name.bas" --expected "conformance/expected/$name.txt"
    done
    # The touch controls (docs/adr/1071-*.md): cases whose mouse input a
    # finger can give, played as touches (at 4 page pixels per screen pixel,
    # so that a finger lands on a whole page pixel inside the screen pixel);
    # the controls' pad against the QBRT_PADS run of the same sequence
    # (scripts/pad-test.sh); SSS on a phone's screen.
    for name in ${TOUCH[@]+"${TOUCH[@]}"}; do
        check 180 --url "${base}web-test/$name/?scale=4" --wasm "$mech" --touch 1 \
            --check case --case "conformance/$name.bas" --expected "conformance/expected/$name.txt"
    done
    if [ ${#TOUCH[@]} -gt 0 ]; then
        check 180 --url "${base}web-test/touch-pad/" --wasm "$mech" \
            --check touch --case runtime/tests/pads/touch.bas --expected runtime/tests/pads/touch.txt
    fi
    if [ "$SSS" = 1 ]; then
        check 300 --url "${base}web/" --wasm "$mech" --check sss --shot "$OUT/sss-$mech.png"
        check 300 --url "${base}web/" --wasm "$mech" --check sss --touch 1 --shot "$OUT/sss-touch-$mech.png"
    fi
done
echo "web-test: $passed passed, $failed failed"
[ "$failed" -eq 0 ]
