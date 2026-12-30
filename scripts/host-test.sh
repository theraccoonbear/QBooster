#!/usr/bin/env bash
# The handshake of host-driven execution (platform.h section 9, docs/adr/1062-*.md).
#
# usage: scripts/host-test.sh [--sanitize LIST] [--sdl2] [NAME...]
#
# For each runtime/tests/host/NAME.bas (or only the NAMEs given): translate it
# with qbooster (plus the flags on a "' qbooster: FLAGS" line among its first
# lines), link it with runtime/tests/host/host_driver.c, a host that steps the
# program and writes one line per step ("step frame", "step wait NS", "step
# wait input", "step poll", "finished STATUS", "stopped STATUS") into the
# program's own output, and run it with the arguments of its "' host: ARGS"
# line (--pipe, --feed N TEXT and --close N give the program a pipe as stdin
# that the driver writes and closes at given input waits; ADR-1223). Checks:
#   - the output is runtime/tests/host/NAME.txt, and the driver exits with the
#     status of its last line (it exits 99 when a check of its own fails);
#   - unless the host stops the program (--stop-after), the same program built
#     with the runtime's own main() and run straight through prints the same
#     output without the step lines and exits with the same status. Its stdin is
#     the text of the --feed arguments, all of it at once.
# "'> " lines are an input script (docs/adr/1055-*.md): both runs have QBRT_INPUT set to it.
# NAME.txt is a handshake trace, written for these tests: the programs print
# only string literals, and their output in straight-through mode is checked
# against host-driven mode by the second check, not against qb64pe. (elem_address_*
# print values too: qb64pe uses freed memory in their statements; ADR-1822.)
#
# --sanitize LIST builds the runtime with -fsanitize=LIST into build/san-LIST
# (for example thread, or address,undefined) and links the tests with it;
# a sanitizer report fails the test (native builds only).
#
# --sdl2 builds the runtime with the sdl2 backend into build/host-sdl2 (with
# --sanitize, build/san-LIST-sdl2), its host side (sdl2.c, pads.c, touch.c)
# compiled with -finstrument-functions, and runs every test under SDL's dummy
# drivers with a window and an audio device required (docs/adr/1222-*.md).
# It checks first that no other object of the runtime refers to an SDL
# function; the driver, built with QBRT_HOST_TEST_SDL2, then checks that the
# host side runs only on the host's thread, but for the audio callback on SDL's
# (docs/adr/1622-*.md), and, for a test whose "' host:"
# line has --expect-window, that the host thread showed frames and read
# events. Needs SDL2's development files: run it in the dev container.
#
# The compiler is make's (make --no-print-directory -s print-cc). Under make TARGET=wasm the tests
# are built with emcc and run with node, with the JSPI or Asyncify mechanism
# of the build (docs/adr/1064-*.md).
#
# Environment: QBOOSTER_RUN_TIMEOUT (seconds, default 10; 30 under TARGET=wasm).
set -uo pipefail

ROOT=$(cd "$(dirname "$0")/.." && pwd -P)
RUN_TIMEOUT=${QBOOSTER_RUN_TIMEOUT:-10}
SAN=
SDL2=
while [ $# -gt 0 ]; do
    case "$1" in
    --sanitize)
        [ $# -ge 2 ] || { echo "host-test: --sanitize needs a list" >&2; exit 2; }
        SAN=$2
        shift 2
        ;;
    --sdl2)
        SDL2=1
        shift
        ;;
    *) break ;;
    esac
done
T=$(mktemp -d)
trap 'rm -rf "$T"' EXIT
cd "$ROOT" || exit 2

MAKEARGS=()
SANFLAGS=()
BUILDDIR=build
if [ -n "$SAN" ]; then
    SANFLAGS=(-fsanitize="$SAN" -fno-sanitize-recover=all -fno-omit-frame-pointer -g)
    BUILDDIR="build/san-${SAN//,/-}"
    MAKEARGS=(CFLAGS="-O1 ${SANFLAGS[*]}")
    export ASAN_OPTIONS=detect_leaks=0:abort_on_error=0
    export TSAN_OPTIONS=halt_on_error=1
fi
DRIVERFLAGS=()
STRAIGHTSRC=()
if [ -n "$SDL2" ]; then
    if [ -n "$SAN" ]; then BUILDDIR="$BUILDDIR-sdl2"; else BUILDDIR=build/host-sdl2; fi
    MAKEARGS+=(BACKEND=sdl2 SDL2_HOST_CFLAGS=-finstrument-functions)
    DRIVERFLAGS=(-DQBRT_HOST_TEST_SDL2)
    # the instrumented objects call the entry hooks; glibc has them, libSystem not
    STRAIGHTSRC=(runtime/tests/host/profile_hooks.c)
    export SDL_VIDEODRIVER=dummy SDL_AUDIODRIVER=dummy QBRT_WINDOW_REQUIRED=1 QBRT_AUDIO_REQUIRED=1
fi
[ "$BUILDDIR" != build ] && MAKEARGS+=(BUILD="$BUILDDIR")
timeout 900 make --no-print-directory -s ${MAKEARGS[@]+"${MAKEARGS[@]}"} all >"$T/make.log" 2>&1 || { tail -n 30 "$T/make.log"; echo "host-test: build failed"; exit 2; }
CC=$(make --no-print-directory -s ${MAKEARGS[@]+"${MAKEARGS[@]}"} print-cc)
CFLAGS="$(make --no-print-directory -s ${MAKEARGS[@]+"${MAKEARGS[@]}"} print-cflags)"
# make TARGET=wasm (#64): built with emcc, run with node; under WASM=asyncify
# linked with the list qbooster writes (scripts/asyncify-link.sh). emcc names
# the module after the output less its extension, so the two executables of a
# test differ before any dot.
target=$(make --no-print-directory -s print-target)
RUN=()
[ "$target" = native ] || RUN=(node)
[ "$target" = native ] || RUN_TIMEOUT=${QBOOSTER_RUN_TIMEOUT:-30}
[ "$target" = native ] || [ -z "$SAN" ] || { echo "host-test: --sanitize is for native builds" >&2; exit 2; }
LIBS=$(make --no-print-directory -s ${MAKEARGS[@]+"${MAKEARGS[@]}"} print-libs)
QB="$BUILDDIR/qbooster"
if [ -n "$SDL2" ]; then
    # nm -A prints "archive:member: ... U name" for each undefined symbol
    # (Mach-O names have a leading underscore)
    nm -A "$BUILDDIR/libqbrt.a" >"$T/nm.txt" 2>/dev/null
    others=$(grep -E ' U _?SDL_' "$T/nm.txt" | grep -vE ':(sdl2|pads|touch)\.o:')
    if [ -n "$others" ] || ! grep -qE 'sdl2\.o:.* U _?SDL_PollEvent' "$T/nm.txt"; then
        echo "host-test: only sdl2.o, pads.o and touch.o may call SDL:"
        echo "$others" | head -n 10
        exit 1
    fi
fi

if [ $# -gt 0 ]; then
    names=("$@")
else
    names=()
    for f in runtime/tests/host/*.bas; do
        names+=("$(basename "$f" .bas)")
    done
fi

pass=0
fail=0
report_fail() {
    echo "FAIL $1: $2"
    fail=$((fail + 1))
}

for name in "${names[@]}"; do
    src="runtime/tests/host/$name.bas"
    want="runtime/tests/host/$name.txt"
    qflags=$(head -n 5 "$src" | sed -n "s/^' qbooster: //p")
    hargs=$(head -n 5 "$src" | sed -n "s/^' host: //p")
    # shellcheck disable=SC2086
    LINK=()
    if [ "$target" = wasm-asyncify ]; then
        qflags="$qflags --asyncify-list $T/$name.only"
        LINK=(scripts/asyncify-link.sh "$T/$name.only")
    fi
    if ! timeout 30 "$QB" $qflags "$src" -o "$T/$name.c" 2>"$T/$name.qb.log" </dev/null; then
        report_fail "$name" "qbooster: $(head -n 3 "$T/$name.qb.log")"
        continue
    fi
    # shellcheck disable=SC2086
    timeout 120 ${LINK[@]+"${LINK[@]}"} "$CC" $CFLAGS ${DRIVERFLAGS[@]+"${DRIVERFLAGS[@]}"} -Iruntime -Iruntime/core -o "$T/$name-host" "$T/$name.c" runtime/tests/host/host_driver.c $LIBS >"$T/$name.cc.log" 2>&1
    # shellcheck disable=SC2086
    timeout 120 ${LINK[@]+"${LINK[@]}"} "$CC" $CFLAGS -Iruntime/core -o "$T/$name-straight" "$T/$name.c" ${STRAIGHTSRC[@]+"${STRAIGHTSRC[@]}"} $LIBS >>"$T/$name.cc.log" 2>&1
    if [ ! -f "$T/$name-host" ] || [ ! -f "$T/$name-straight" ] || [ -s "$T/$name.cc.log" ]; then
        report_fail "$name" "C compile failed or warned"
        head -n 10 "$T/$name.cc.log"
        continue
    fi
    mkdir -p "$T/run-$name"
    unset QBRT_INPUT
    if grep -q "^'> " "$src"; then
        sed -n "s/^'> //p" "$src" >"$T/$name.input"
        export QBRT_INPUT="$T/$name.input"
    fi
    # shellcheck disable=SC2086
    (cd "$T/run-$name" && timeout "$RUN_TIMEOUT" ${RUN[@]+"${RUN[@]}"} "$T/$name-host" $hargs </dev/null 2>"$T/$name.host.err" | head -c 65536 >"$T/$name.host.out"
     exit "${PIPESTATUS[0]}")
    st=$?
    if [ "$st" -eq 124 ]; then
        report_fail "$name" "host-driven run timed out after ${RUN_TIMEOUT}s"
        continue
    fi
    if ! cmp -s "$want" "$T/$name.host.out"; then
        report_fail "$name" "host-driven output differs from $want (exit $st)"
        diff -u "$want" "$T/$name.host.out" | head -n 20
        head -n 20 "$T/$name.host.err"
        continue
    fi
    last=$(tail -n 1 "$want")
    if [ "$st" != "${last##* }" ]; then
        report_fail "$name" "host driver exited $st, not ${last##* }"
        head -n 20 "$T/$name.host.err"
        continue
    fi
    if [ -n "$SAN" ] && grep -q 'Sanitizer\|runtime error:' "$T/$name.host.err"; then
        report_fail "$name" "sanitizer report"
        head -n 30 "$T/$name.host.err"
        continue
    fi
    case " $hargs " in
    *" --stop-after "*) ;;
    *)
        rm -rf "$T/run-$name" && mkdir -p "$T/run-$name"
        read -r -a words <<<"$hargs"
        for ((i = 0; i < ${#words[@]}; i++)); do
            [ "${words[i]}" = --feed ] && printf '%b' "${words[i + 2]}"
        done >"$T/$name.stdin"
        (cd "$T/run-$name" && QBRT_EXEC=straight timeout "$RUN_TIMEOUT" ${RUN[@]+"${RUN[@]}"} "$T/$name-straight" <"$T/$name.stdin" 2>"$T/$name.straight.err" | head -c 65536 >"$T/$name.straight.out"
         exit "${PIPESTATUS[0]}")
        sst=$?
        # a step line can follow output without a newline (the END prompt);
        # the comparison ignores the newline that then ends the output
        sed -e '/^step /d' -e '/^finished /d' -e 's/step wait input$//' "$T/$name.host.out" >"$T/$name.host.prog"
        if [ "$sst" != "$st" ] || [ "$(cat "$T/$name.straight.out")" != "$(cat "$T/$name.host.prog")" ]; then
            report_fail "$name" "straight-through run differs (exit $sst, host-driven $st)"
            diff -u "$T/$name.straight.out" "$T/$name.host.prog" | head -n 20
            continue
        fi
        ;;
    esac
    echo "pass $name"
    pass=$((pass + 1))
done

echo "host-test: $pass passed, $fail failed${SAN:+ (sanitize $SAN)}${SDL2:+ (sdl2)}"
[ "$fail" -eq 0 ]
