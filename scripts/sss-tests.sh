#!/usr/bin/env bash
# Milestone M2: build and run the SSS console unit tests with qbooster.
#
# For each entry of tests/list.txt in the SSS checkout (or only the entries
# given as arguments): qbooster -> C -> cc -> run. Each test is classified as
#   transpile-fail  qbooster rejected it (first diagnostic recorded)
#   cc-fail         the generated C did not compile
#   run-fail        nonzero exit, or timeout
#   pass
# Outputs go under build/sss-tests/; this script never writes to the SSS tree. qbooster
# runs with the SSS root as its working directory, because $EMBED paths without
# "./" are relative to it (ADR-0015). Each test is launched from the SSS root, as
# SSS's own runner does, so _STARTDIR$ is the root; the program then makes its
# executable's directory (build/sss-tests/, with tests/'s directories linked in)
# current, so relative paths resolve as they do next to tests/NAME.
# Results: build/sss-tests/results.tsv (name, status, detail, run seconds; the
# time is empty when the test did not get to run).
#
# Ratchet: conformance/sss-passing.txt lists tests that must pass. The exit
# status is non-zero only if a listed test does not pass; a listed test that
# runs past the run limit is a failure like any other. A passing test that
# takes more than half the limit is reported as slow, so a slowdown shows up
# before it becomes a timeout.
#
# Environment: SSS_DIR (default: scripts/fetch-sss.sh), CC, QBOOSTER_RUN_TIMEOUT
# (seconds, default 20).
set -uo pipefail

ROOT=$(cd "$(dirname "$0")/.." && pwd)
CC=${CC:-cc}
RUN_TIMEOUT=${QBOOSTER_RUN_TIMEOUT:-20}
MAX_OUTPUT=1048576
OUT="$ROOT/build/sss-tests"
RATCHET="$ROOT/conformance/sss-passing.txt"

cd "$ROOT" || exit 2
SSS=${SSS_DIR:+$(SSS_DIR=$SSS_DIR scripts/fetch-sss.sh | tail -n 1)}
[ -n "$SSS" ] || SSS=$(scripts/fetch-sss.sh | tail -n 1)
[ -d "$SSS/tests" ] || { echo "sss-tests: no tests/ in $SSS" >&2; exit 2; }
SSS=$(cd "$SSS" && pwd)
timeout 300 make -s all >/dev/null 2>&1 || { echo "sss-tests: build failed" >&2; exit 2; }
CFLAGS=$(make -s print-cflags)

rm -rf "$OUT"
mkdir -p "$OUT"
# SSS runs a test from its root with the executable in tests/, which the program
# makes current (conformance/startdir_exe.bas). Here the executables live in
# $OUT, so the directories under tests/ are linked into it.
for d in "$SSS"/tests/*/; do
    d=${d%/}
    ln -s "$d" "$OUT/$(basename "$d")"
done
if [ $# -gt 0 ]; then
    names=("$@")
else
    mapfile -t names < <(grep -v -e '^[[:space:]]*#' -e '^[[:space:]]*$' "$SSS/tests/list.txt" | tr -d '\r')
fi

: >"$OUT/results.tsv"
record() { printf '%s\t%s\t%s\t%s\n' "$1" "$2" "$3" "${4:-}" >>"$OUT/results.tsv"; }

for entry in "${names[@]}"; do
    name=${entry%.bas}
    name=${name#tests/}
    src="$SSS/tests/$name.bas"
    flat=${name//\//__}
    if [ ! -f "$src" ]; then
        record "$name" transpile-fail "no such file tests/$name.bas"
        continue
    fi
    # run from the SSS root: its $EMBED paths ('assets/...') are relative to the working directory (ADR-0015)
    if ! (cd "$SSS" && timeout 60 "$ROOT/build/qbooster" "$src" -o "$OUT/$flat.c") </dev/null 2>"$OUT/$flat.qbooster.log" >/dev/null; then
        record "$name" transpile-fail "$(head -n 1 "$OUT/$flat.qbooster.log" | sed "s|^[^:]*:[0-9]*: ||" | tr '\t' ' ')"
        continue
    fi
    # shellcheck disable=SC2086
    if ! timeout 300 "$CC" $CFLAGS -Iruntime/core -o "$OUT/$flat" "$OUT/$flat.c" build/libqbrt.a -lm \
        >"$OUT/$flat.cc.log" 2>&1; then
        record "$name" cc-fail "$(grep -m1 'error' "$OUT/$flat.cc.log" | tr '\t' ' ')"
        continue
    fi
    t0=${EPOCHREALTIME:-$(date +%s)}
    (cd "$SSS" && timeout "$RUN_TIMEOUT" "$OUT/$flat" </dev/null 2>&1 | head -c "$MAX_OUTPUT" >"$OUT/$flat.out"; exit "${PIPESTATUS[0]}")
    status=$?
    secs=$(awk -v a="$t0" -v b="${EPOCHREALTIME:-$(date +%s)}" 'BEGIN { printf "%.1f", b - a }')
    if [ "$status" -eq 0 ]; then
        record "$name" pass "" "$secs"
    elif [ "$status" -eq 124 ]; then
        record "$name" run-fail "timed out after ${RUN_TIMEOUT}s" "$secs"
    else
        record "$name" run-fail "exit $status" "$secs"
    fi
done

echo "SSS tests (pinned $(tr -d '[:space:]' <"$ROOT/sss.ref" | head -c 12))"
awk -F'\t' '{ printf "%-28s %-15s %6s  %s\n", $1, $2, ($4 == "" ? "-" : $4 "s"), $3 }' "$OUT/results.tsv" | cut -c1-160
echo
for st in pass run-fail cc-fail transpile-fail; do
    printf '%-15s %s\n' "$st" "$(awk -F'\t' -v s="$st" '$2==s' "$OUT/results.tsv" | wc -l)"
done
slow=$(awk -F'\t' -v lim="$RUN_TIMEOUT" '$2 == "pass" && $4 + 0 > lim / 2 { printf " %s (%ss)", $1, $4 }' "$OUT/results.tsv")
if [ -n "$slow" ]; then
    echo "slow: over half the ${RUN_TIMEOUT}s run limit:$slow"
fi

required=()
if [ -f "$RATCHET" ]; then
    mapfile -t required < <(grep -v -e '^[[:space:]]*#' -e '^[[:space:]]*$' "$RATCHET" | tr -d '\r')
fi
regressed=()
for t in "${required[@]}"; do
    st=$(awk -F'\t' -v t="$t" '$1==t {print $2}' "$OUT/results.tsv")
    if [ $# -gt 0 ] && [ -z "$st" ]; then continue; fi
    [ "$st" = pass ] || regressed+=("$t")
done
newly=()
while IFS=$'\t' read -r n st _; do
    [ "$st" = pass ] || continue
    printf '%s\n' "${required[@]}" | grep -qxF "$n" || newly+=("$n")
done <"$OUT/results.tsv"

if [ "${#newly[@]}" -gt 0 ]; then
    echo "newly passing: add to conformance/sss-passing.txt: ${newly[*]}"
fi
if [ "${#regressed[@]}" -gt 0 ]; then
    echo "sss-tests: required tests not passing: ${regressed[*]}"
    exit 1
fi
