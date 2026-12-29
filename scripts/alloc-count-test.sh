#!/usr/bin/env bash
# The runtime's costs in calls of the allocator, which are the same on every
# machine, where a time limit would not be. Each check compiles a file of
# runtime/core into a program that counts them (runtime/tests/alloc_count/):
#   - strings: a procedure with DIM a(1000) AS STRING makes and frees 1,001
#     strings at each call; from the second call on, all of them come from
#     the strings released before (#790);
#   - preserve: REDIM _PRESERVE of a string array takes the kept strings
#     over, so a step costs what it adds, not what the array holds (#795).
#
# usage: scripts/alloc-count-test.sh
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
timeout 300 make --no-print-directory -s all >"$T/make.log" 2>&1 || { tail -n 30 "$T/make.log"; echo "alloc-count-test: build failed"; exit 2; }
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
check() { # NAME WANTED-OUTPUT WHAT
    local out
    # shellcheck disable=SC2086
    if ! timeout 120 "$CC" $CFLAGS -Iruntime/core -o "$T/$1" "runtime/tests/alloc_count/$1.c" $LIBS >"$T/$1.log" 2>&1 || [ -s "$T/$1.log" ]; then
        echo "FAIL $1: the C compile failed or warned"
        head -n 20 "$T/$1.log"
        fail=$((fail + 1))
        return
    fi
    out=$(timeout "$RUN_TIMEOUT" ${RUN[@]+"${RUN[@]}"} "$T/$1" </dev/null 2>&1 | head -c 4096 | tr -d '\r')
    if [ "$out" = "$2" ]; then
        echo "ok   $1: $3"
    else
        echo "FAIL $1: $3"
        printf 'want:\n%s\ngot:\n%s\n' "$2" "$out"
        fail=$((fail + 1))
    fi
}

check strings $'round 1: allocates\nrounds 2 to 100: 0' "1,001 strings made and freed again and again are allocated once"
check preserve $'DIM: allocates\n100 steps of one element: at most 3 calls each' "an array of 20,000 strings grows by one element without copying the others"

if [ "$fail" -ne 0 ]; then
    echo "alloc-count-test: $fail failed"
    exit 1
fi
echo "alloc-count-test: passed"
