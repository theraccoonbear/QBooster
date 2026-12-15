#!/usr/bin/env bash
# Regenerate conformance/expected/NAME.txt from qb64pe.
#
# For each conformance/NAME.bas (or only the NAMEs given as arguments):
# compile it with qb64pe, run it in an empty directory (build/bless/run/NAME,
# so file I/O cases use relative paths) with stdin from /dev/null under a time
# limit, and save its stdout. This is the only way expected output is made;
# never edit conformance/expected/ by hand.
#
# With --check as the first argument, nothing is written to conformance/expected/:
# each case is re-run and compared with the committed file, and the exit status
# is non-zero if any differ (used by the oracle workflow).
#
# Environment:
#   QB64PE               qb64pe binary (default: qb64pe on PATH)
#   QBOOSTER_COMPILE_TIMEOUT  seconds per qb64pe compile (default 300)
#   QBOOSTER_RUN_TIMEOUT      seconds per program run (default 10)
#
# qb64pe compiles inside its own install directory, so two compiles on one
# install must not overlap. This script holds a lock for each compile; other
# tools that drive the same install may still collide with it.
set -euo pipefail

CHECK=0
if [ "${1:-}" = "--check" ]; then
    CHECK=1
    shift
fi

ROOT=$(cd "$(dirname "$0")/.." && pwd)
QB64PE=${QB64PE:-$(command -v qb64pe || true)}
COMPILE_TIMEOUT=${QBOOSTER_COMPILE_TIMEOUT:-300}
RUN_TIMEOUT=${QBOOSTER_RUN_TIMEOUT:-10}
MAX_OUTPUT=1048576
OUT="$ROOT/build/bless"
[ "$CHECK" -eq 1 ] && OUT="$ROOT/build/bless-check"
EXPECTED="$ROOT/conformance/expected"

if [ -z "$QB64PE" ] || [ ! -x "$QB64PE" ]; then
    echo "bless: qb64pe not found; set QB64PE=/path/to/qb64pe" >&2
    exit 2
fi
mkdir -p "$OUT"
[ "$CHECK" -eq 1 ] || mkdir -p "$EXPECTED"
echo "bless: using $QB64PE ($(timeout 20 "$QB64PE" -v </dev/null 2>&1 | grep -m1 -i 'qb64' || echo 'version unknown'))"

if [ $# -gt 0 ]; then
    names=("$@")
else
    names=()
    for f in "$ROOT"/conformance/*.bas; do
        names+=("$(basename "$f" .bas)")
    done
fi

failed=0
for name in "${names[@]}"; do
    src="$ROOT/conformance/$name.bas"
    exe="$OUT/$name"
    if [ ! -f "$src" ]; then
        echo "FAIL $name: no such file $src"
        failed=$((failed + 1))
        continue
    fi
    rm -f "$exe"
    if ! flock "$OUT/qb64pe.lock" timeout "$COMPILE_TIMEOUT" \
        "$QB64PE" -x -q -m "$src" -o "$exe" </dev/null >"$OUT/$name.compile.log" 2>&1 || [ ! -x "$exe" ]; then
        echo "FAIL $name: qb64pe compile failed (log: build/bless/$name.compile.log)"
        tail -n 5 "$OUT/$name.compile.log"
        failed=$((failed + 1))
        continue
    fi
    set +e
    rm -rf "$OUT/run/$name" && mkdir -p "$OUT/run/$name"
    (cd "$OUT/run/$name" && timeout "$RUN_TIMEOUT" "$exe" </dev/null) 2>"$OUT/$name.stderr" | head -c "$MAX_OUTPUT" >"$OUT/$name.txt"
    status=${PIPESTATUS[0]}
    set -e
    if [ "$status" -eq 124 ]; then
        echo "FAIL $name: timed out after ${RUN_TIMEOUT}s"
        failed=$((failed + 1))
        continue
    fi
    if grep -q -e 'Continue?' -e 'y/n' "$OUT/$name.txt" "$OUT/$name.stderr"; then
        echo "FAIL $name: runtime error prompt in output"
        failed=$((failed + 1))
        continue
    fi
    if [ "$CHECK" -eq 1 ]; then
        if cmp -s "$EXPECTED/$name.txt" "$OUT/$name.txt"; then
            echo "same $name"
        else
            echo "DIFF $name: qb64pe output differs from conformance/expected/$name.txt"
            diff -u "$EXPECTED/$name.txt" "$OUT/$name.txt" | head -n 20 || true
            failed=$((failed + 1))
        fi
        continue
    fi
    mv "$OUT/$name.txt" "$EXPECTED/$name.txt"
    echo "blessed $name (exit $status)"
done

if [ "$failed" -gt 0 ]; then
    echo "bless: $failed failed${CHECK:+ (check mode)}"
    exit 1
fi
