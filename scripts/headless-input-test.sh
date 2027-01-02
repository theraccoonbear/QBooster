#!/usr/bin/env bash
# The headless backend's input script does not depend on how finely the host
# sleeps (docs/adr/1238-*.md). QBRT_SLEEP_GRAIN_MS makes every sleep of the
# headless backend last a whole number of grains, as on a host whose sleep is
# coarse. Checks that:
#   - the grain lengthens sleeps when no input script is playing;
#   - while a script has steps left, sleeps are not slept, and TIMER still
#     sees the time they asked for (conformance/delay_basic.bas's output);
#   - every input case passes with a 100 ms grain, within the run limit;
#   - a bad QBRT_SLEEP_GRAIN_MS is refused, and a resize step without a size (docs/adr/1701-*.md).
#
# The compiler is make's (make --no-print-directory -s print-cc). Under make TARGET=wasm the
# programs are built with emcc and run with node (docs/adr/1064-*.md).
#
# Environment: QBOOSTER_RUN_TIMEOUT (seconds, default 10; 30 under TARGET=wasm).
set -uo pipefail

ROOT=$(cd "$(dirname "$0")/.." && pwd -P)
RUN_TIMEOUT=${QBOOSTER_RUN_TIMEOUT:-10}
T=$(mktemp -d)
trap 'rm -rf "$T"' EXIT
cd "$ROOT" || exit 2
timeout 300 make --no-print-directory -s all >"$T/make.log" 2>&1 || { tail -n 30 "$T/make.log"; echo "headless-input-test: build failed"; exit 2; }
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

# run NAME [VAR=VALUE...]: stdout to $T/NAME.out, the exit status to $T/status,
# the whole seconds it took to $T/took.
run() {
    local name=$1 start
    shift
    start=$SECONDS
    (cd "$T" && env -u QBRT_INPUT -u QBRT_SLEEP_GRAIN_MS "$@" timeout "$RUN_TIMEOUT" ${RUN[@]+"${RUN[@]}"} "./$name" </dev/null 2>"$T/err.txt" |
        head -c 65536 >"$T/$name.out"
        echo "${PIPESTATUS[0]}" >"$T/status")
    echo $((SECONDS - start)) >"$T/took"
}

printf '$CONSOLE:ONLY\n_DELAY 0.001\n_DELAY 0.001\n_DELAY 0.001\nPRINT "done"\nSYSTEM\n' >"$T/sleeps.bas"
build "$T/sleeps.bas" sleeps; check "sleeps builds" $?
build conformance/delay_basic.bas delay_basic; check "delay_basic builds" $?

run sleeps QBRT_SLEEP_GRAIN_MS=1000
[ "$(cat "$T/status")" = 0 ] && [ "$(cat "$T/took")" -ge 3 ]; rc=$?; check "a 1000 ms grain makes three 1 ms sleeps take 3 s or more (took $(cat "$T/took") s)" $rc

printf 'wait never-created\n' >"$T/script.txt"
run delay_basic QBRT_INPUT="$T/script.txt" QBRT_SLEEP_GRAIN_MS=1000
[ "$(cat "$T/status")" = 0 ] && cmp -s "$T/delay_basic.out" conformance/expected/delay_basic.txt
check "script steps left: delay_basic's output unchanged" $?
[ "$(cat "$T/took")" -le 1 ]; rc=$?; check "script steps left: its 1.75 s of sleeps are not slept (took $(cat "$T/took") s)" $rc

run sleeps QBRT_SLEEP_GRAIN_MS=0
[ "$(cat "$T/status")" = 2 ] && grep -q QBRT_SLEEP_GRAIN_MS "$T/err.txt"; check "QBRT_SLEEP_GRAIN_MS=0 is refused" $?

for bad in '0 200:no window width 0' '5x 200:no window width 5x' '320 -1:no window height -1' '32768 200:no window width 32768' '320 32768:no window height 32768' \
    '4294967616 200:no window width 4294967616' '320:cannot read resize'; do
    printf 'resize %s\n' "${bad%%:*}" >"$T/script.txt"
    run sleeps QBRT_INPUT="$T/script.txt"
    [ "$(cat "$T/status")" = 1 ] && grep -q "line 1: ${bad#*:}\$" "$T/err.txt"; check "the step resize ${bad%%:*} is refused" $?
done

cases=$(grep -l "^'> " conformance/*.bas | sed 's|.*/||; s|\.bas$||')
# shellcheck disable=SC2086
QBRT_SLEEP_GRAIN_MS=100 timeout 600 scripts/conformance.sh $cases </dev/null >"$T/conformance.txt" 2>&1
check "every input case passes with a 100 ms grain" $?
grep -E '^FAIL|^conformance: [0-9]+ passed' "$T/conformance.txt"

if [ "$fail" -ne 0 ]; then
    echo "headless-input-test: $fail failed"
    exit 1
fi
echo "headless-input-test: all passed"
