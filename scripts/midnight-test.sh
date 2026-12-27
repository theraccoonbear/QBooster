#!/usr/bin/env bash
# TIMER counts the seconds since local midnight, so it falls back to 0 once
# a day, as in qb64pe (func_timer). A case that times something with the
# difference of two TIMER readings must allow for that wrap, or it fails
# whenever its run crosses midnight (#359). Checks that:
#   - QBRT_TIME_OF_DAY_MS sets the time of day TIMER reads at the start;
#   - a bad QBRT_TIME_OF_DAY_MS is refused;
#   - every conformance case that reads TIMER passes when the time of day
#     starts 150 ms before midnight, so that the first measurement of each
#     timing case crosses it.
#
# The compiler is make's (make --no-print-directory -s print-cc). Under make TARGET=wasm the
# programs are built with emcc and run with node (docs/adr/1064-*.md).
#
# Environment: QBOOSTER_RUN_TIMEOUT (seconds, default 10; 30 under TARGET=wasm);
# QBRT_EXEC and QBOOSTER_JOBS reach scripts/conformance.sh.
set -uo pipefail

ROOT=$(cd "$(dirname "$0")/.." && pwd -P)
RUN_TIMEOUT=${QBOOSTER_RUN_TIMEOUT:-10}
T=$(mktemp -d)
trap 'rm -rf "$T"' EXIT
cd "$ROOT" || exit 2
timeout 300 make --no-print-directory -s all >"$T/make.log" 2>&1 || { tail -n 30 "$T/make.log"; echo "midnight-test: build failed"; exit 2; }
CFLAGS=$(make --no-print-directory -s print-cflags)
LIBS=$(make --no-print-directory -s print-libs)
CC=$(make --no-print-directory -s print-cc)
target=$(make --no-print-directory -s print-target)
RUN=()
if [ "$target" != native ]; then
    RUN=(node)
    RUN_TIMEOUT=${QBOOSTER_RUN_TIMEOUT:-30}
fi

fail=0
check() { # NAME CONDITION-EXIT-STATUS
    if [ "$2" -eq 0 ]; then echo "ok   $1"; else echo "FAIL $1"; fail=$((fail + 1)); fi
}

build() { # SOURCE NAME
    local list=() link=()
    if [ "$target" = wasm-asyncify ]; then
        list=(--asyncify-list "$T/$2.only")
        link=(scripts/asyncify-link.sh "$T/$2.only")
    fi
    timeout 30 build/qbooster ${list[@]+"${list[@]}"} "$1" -o "$T/$2.c" &&
        timeout 120 ${link[@]+"${link[@]}"} "$CC" $CFLAGS -Iruntime/core -o "$T/$2" "$T/$2.c" $LIBS
}

# run NAME [VAR=VALUE...]: stdout to $T/NAME.out, the exit status to $T/status.
run() {
    local name=$1
    shift
    (cd "$T" && env "$@" timeout "$RUN_TIMEOUT" ${RUN[@]+"${RUN[@]}"} "./$name" </dev/null 2>"$T/err.txt" |
        head -c 65536 >"$T/$name.out"
        echo "${PIPESTATUS[0]}" >"$T/status")
}

printf '$CONSOLE:ONLY\nDIM t AS DOUBLE\nt = TIMER(.001)\nPRINT t >= 3600; t < 3601\nSYSTEM\n' >"$T/tod.bas"
build "$T/tod.bas" tod; check "tod builds" $?

run tod QBRT_TIME_OF_DAY_MS=3600000
[ "$(cat "$T/status")" = 0 ] && [ "$(cat "$T/tod.out")" = "-1 -1 " ]
rc=$?
check "QBRT_TIME_OF_DAY_MS=3600000: TIMER starts at 3600 s ($(cat "$T/tod.out"))" $rc

run tod QBRT_TIME_OF_DAY_MS=86400000
[ "$(cat "$T/status")" = 2 ] && grep -q QBRT_TIME_OF_DAY_MS "$T/err.txt"; check "QBRT_TIME_OF_DAY_MS=86400000 is refused" $?

cases=$(grep -il 'timer' conformance/*.bas | sed 's|.*/||; s|\.bas$||')
# shellcheck disable=SC2086
QBRT_TIME_OF_DAY_MS=86399850 timeout 600 scripts/conformance.sh $cases </dev/null >"$T/conformance.txt" 2>&1
check "every case that reads TIMER passes across midnight" $?
grep -E '^FAIL|^conformance: [0-9]+ passed' "$T/conformance.txt"

if [ "$fail" -ne 0 ]; then
    echo "midnight-test: $fail failed"
    exit 1
fi
echo "midnight-test: all passed"
