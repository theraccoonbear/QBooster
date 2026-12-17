#!/usr/bin/env bash
# Runtime driver tests: C programs that call the qbrt_* API directly.
#
# For each runtime/tests/NAME.c (or only the NAMEs given as arguments):
# compile it with the project CFLAGS, link build/libqbrt.a, run it with stdin
# from /dev/null under a time limit, and diff its stdout against
# conformance/pending/expected/NAME.txt, or conformance/expected/NAME.txt once
# the case has graduated. A driver with neither file is an error.
#
# A driver defines qbrt_program(); the runtime supplies main(). Drivers are
# temporary transcriptions of a .bas case (docs/adr/0004-*.md); delete one when
# its case graduates to conformance/ and passes through qbooster.
#
# Environment: CC (default cc), QBOOSTER_RUN_TIMEOUT (seconds, default 10).
# Under make TARGET=wasm the compiler is emcc and each driver runs with node.
set -uo pipefail

ROOT=$(cd "$(dirname "$0")/.." && pwd -P)
RUN_TIMEOUT=${QBOOSTER_RUN_TIMEOUT:-10}
MAX_OUTPUT=1048576
cd "$ROOT" || exit 2
# make TARGET=wasm (#64): drivers are built with emcc and run with node, in build/rt-test-wasm-<mode>
target=$(make --no-print-directory -s print-target) || exit 2
OUT="$ROOT/build/rt-test"
RUN=()
if [ "$target" != native ]; then
    OUT="$ROOT/build/rt-test-$target"
    RUN=(node)
    RUN_TIMEOUT=${QBOOSTER_RUN_TIMEOUT:-30}
fi
mkdir -p "$OUT"

timeout 600 make --no-print-directory -s all >"$OUT/make.log" 2>&1 || { tail -n 30 "$OUT/make.log"; echo "rt-test: build failed"; exit 2; }
CC=$(make --no-print-directory -s print-cc)
CFLAGS=$(make --no-print-directory -s print-cflags)
LIBS=$(make --no-print-directory -s print-libs)

if [ $# -gt 0 ]; then
    names=("$@")
else
    names=()
    for f in runtime/tests/*.c; do
        [ -f "$f" ] && names+=("$(basename "$f" .c)")
    done
fi

pass=0
fail=0
failed_names=()

report_fail() {
    echo "FAIL $1: $2"
    fail=$((fail + 1))
    failed_names+=("$1")
}

for name in "${names[@]}"; do
    src="runtime/tests/$name.c"
    if [ -f "conformance/pending/expected/$name.txt" ]; then
        expected="conformance/pending/expected/$name.txt"
    elif [ -f "conformance/expected/$name.txt" ]; then
        expected="conformance/expected/$name.txt"
    else
        report_fail "$name" "no expected output (conformance/pending/expected/$name.txt; run scripts/bless.sh --pending $name)"
        continue
    fi
    if [ ! -f "$src" ]; then
        report_fail "$name" "no such driver $src"
        continue
    fi
    # shellcheck disable=SC2086
    if ! timeout 120 "$CC" $CFLAGS -Iruntime -Iruntime/core -Iruntime/gfx -Iruntime/snd -Iruntime/math -o "$OUT/$name" "$src" $LIBS \
        >"$OUT/$name.cc.log" 2>&1; then
        report_fail "$name" "C compile failed (${OUT#"$ROOT"/}/$name.cc.log)"
        head -n 10 "$OUT/$name.cc.log"
        continue
    fi
    if [ -s "$OUT/$name.cc.log" ]; then
        report_fail "$name" "C compiler warnings (${OUT#"$ROOT"/}/$name.cc.log)"
        head -n 10 "$OUT/$name.cc.log"
        continue
    fi
    timeout "$RUN_TIMEOUT" ${RUN[@]+"${RUN[@]}"} "$OUT/$name" </dev/null 2>"$OUT/$name.stderr" | head -c "$MAX_OUTPUT" >"$OUT/$name.txt"
    status=${PIPESTATUS[0]}
    if [ "$status" -eq 124 ]; then
        report_fail "$name" "timed out after ${RUN_TIMEOUT}s"
        continue
    fi
    if cmp -s "$expected" "$OUT/$name.txt"; then
        echo "pass $name"
        pass=$((pass + 1))
    else
        report_fail "$name" "output differs from $expected (exit $status)"
        diff -u "$expected" "$OUT/$name.txt" | head -n 20
    fi
done

echo "rt-test: $pass passed, $fail failed"
if [ "$fail" -gt 0 ]; then
    echo "failed: ${failed_names[*]}"
    exit 1
fi
