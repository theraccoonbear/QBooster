#!/usr/bin/env bash
# Game controller input through the device table (docs/adr/1056-*.md).
#
# Builds runtime/tests/pads/pad_events.c, a self-checking runtime driver, and
# runs it with QBRT_PADS=runtime/tests/pads/pad_events.pads, the headless
# backend's controller event script. The driver's expectations come from
# qb64pe's source, not from running qb64pe (no controller can be attached in
# the dev image), and each names the libqb function it follows. Also checks
# that an unreadable QBRT_PADS file or line is refused with status 2, and
# that runtime/tests/pads/touch.bas, run with touch.pads, prints touch.txt
# (the browser's touch controls, docs/adr/1071-*.md).
#
# The compiler is make's (make --no-print-directory -s print-cc). Under make TARGET=wasm the driver
# is built with emcc and run with node (docs/adr/1064-*.md).
#
# Environment: QBOOSTER_RUN_TIMEOUT (seconds, default 10; 30 under TARGET=wasm).
set -uo pipefail

ROOT=$(cd "$(dirname "$0")/.." && pwd -P)
RUN_TIMEOUT=${QBOOSTER_RUN_TIMEOUT:-10}
T=$(mktemp -d)
trap 'rm -rf "$T"' EXIT
cd "$ROOT" || exit 2
timeout 300 make --no-print-directory -s all >"$T/make.log" 2>&1 || { tail -n 30 "$T/make.log"; echo "pad-test: build failed"; exit 2; }
CFLAGS=$(make --no-print-directory -s print-cflags)
LIBS=$(make --no-print-directory -s print-libs)
CC=$(make --no-print-directory -s print-cc)
RUN=()
if [ "$(make --no-print-directory -s print-target)" != native ]; then
    RUN=(node)
    RUN_TIMEOUT=${QBOOSTER_RUN_TIMEOUT:-30}
fi

fail=0
check() { # NAME CONDITION-EXIT-STATUS
    if [ "$2" -eq 0 ]; then echo "ok   $1"; else echo "FAIL $1"; fail=$((fail + 1)); fi
}

# run PADS-FILE: the driver's stdout to $T/out.txt, stderr to $T/err.txt;
# returns its exit status.
run() {
    QBRT_PADS=$1 timeout "$RUN_TIMEOUT" ${RUN[@]+"${RUN[@]}"} "$T/pad_events" </dev/null 2>"$T/err.txt" | head -c 65536 >"$T/out.txt"
    return "${PIPESTATUS[0]}"
}

out=$(timeout 120 "$CC" $CFLAGS -Iruntime/core -o "$T/pad_events" runtime/tests/pads/pad_events.c $LIBS 2>&1)
[ -f "$T/pad_events" ] && [ -z "$out" ]; check "pad_events builds without warnings" $?
[ -n "$out" ] && printf '%s\n' "$out" | head -n 20

run runtime/tests/pads/pad_events.pads
st=$?
grep '^FAIL\|^     ' "$T/out.txt"
[ "$st" = 0 ] && grep -qx 'pad_events: all passed' "$T/out.txt"; check "pad_events: every check passes" $?

printf 'add 1 2\n' >"$T/bad.pads"
run "$T/bad.pads"
[ $? = 2 ] && grep -q 'QBRT_PADS' "$T/err.txt"; check "a malformed QBRT_PADS line is refused" $?

run "$T/missing.pads"
[ $? = 2 ] && grep -q 'QBRT_PADS' "$T/err.txt"; check "a missing QBRT_PADS file is refused" $?

# The browser's touch controls (docs/adr/1071-*.md): runtime/tests/pads/touch.bas
# with touch.pads, the controller events the touch sequence of
# scripts/web-test.mjs gives, must print touch.txt, which the same program
# must print in headless Chrome when that sequence is played as touches.
LISTARG=() LINK=()
if [ "$(make --no-print-directory -s print-target)" = wasm-asyncify ]; then
    LISTARG=(--asyncify-list "$T/touch.only")
    LINK=(scripts/asyncify-link.sh "$T/touch.only")
fi
out=$(timeout 30 build/qbooster ${LISTARG[@]+"${LISTARG[@]}"} runtime/tests/pads/touch.bas -o "$T/touch.c" </dev/null 2>&1 &&
    timeout 120 ${LINK[@]+"${LINK[@]}"} "$CC" $CFLAGS -Iruntime/core -o "$T/touch" "$T/touch.c" $LIBS </dev/null 2>&1)
st=$?
[ "$st" = 0 ] && [ -z "$out" ]; check "touch.bas builds without warnings" $?
[ -n "$out" ] && printf '%s\n' "$out" | head -n 20
QBRT_PADS=runtime/tests/pads/touch.pads timeout "$RUN_TIMEOUT" ${RUN[@]+"${RUN[@]}"} "$T/touch" </dev/null 2>"$T/err.txt" |
    head -c 65536 >"$T/out.txt"
st=${PIPESTATUS[0]}
[ "$st" = 0 ] && cmp -s "$T/out.txt" runtime/tests/pads/touch.txt && [ ! -s "$T/err.txt" ]
check "touch.bas with touch.pads prints touch.txt" $?
[ "$st" = 0 ] && cmp -s "$T/out.txt" runtime/tests/pads/touch.txt || diff "$T/out.txt" runtime/tests/pads/touch.txt | head -n 20

# With BACKEND=sdl2: the joystick path, through an SDL virtual joystick.
case " $LIBS " in
*SDL2*)
    out=$(timeout 120 "$CC" $CFLAGS $(pkg-config --cflags sdl2) -Iruntime/core -o "$T/sdl_virtual" runtime/tests/pads/sdl_virtual.c $LIBS 2>&1)
    [ -x "$T/sdl_virtual" ] && [ -z "$out" ]; check "sdl_virtual builds without warnings" $?
    [ -n "$out" ] && printf '%s\n' "$out" | head -n 20
    SDL_VIDEODRIVER=dummy timeout "$RUN_TIMEOUT" "$T/sdl_virtual" </dev/null 2>"$T/err.txt" | head -c 65536 >"$T/out.txt"
    st=${PIPESTATUS[0]}
    grep '^FAIL\|^     ' "$T/out.txt"
    [ "$st" = 0 ] && grep -qx 'sdl_virtual: all passed' "$T/out.txt"; check "sdl_virtual: every check passes" $?
    ;;
esac

if [ "$fail" -ne 0 ]; then
    echo "pad-test: $fail failed"
    exit 1
fi
echo "pad-test: all passed"
