#!/usr/bin/env bash
# Milestone M2: build and run the SSS console unit tests with qbooster.
#
# usage: scripts/sss-tests.sh [-j N] [NAME...]
#
# For each entry of tests/list.txt in the SSS checkout (or only the entries
# given as arguments): qbooster -> C -> cc -> run. Each test is classified as
#   transpile-fail  qbooster rejected it (first diagnostic recorded)
#   cc-fail         the generated C did not compile
#   run-fail        nonzero exit, or timeout
#   pass
# Outputs go under build/sss-tests/; this script never writes to the SSS tree. qbooster
# runs with the SSS root as its working directory, because $EMBED paths without
# "./" are relative to it (ADR-0015).
#
# Isolation: tests run N at a time (-j N; default QBOOSTER_JOBS, else the number
# of CPUs), so each test gets a directory of its own, build/sss-tests/run/NAME:
#   root/  a directory of symlinks to every entry of the SSS root (but .git); the
#          test is launched from it, as SSS's own runner launches from the root,
#          so _STARTDIR$ is root/ and the files a test creates there (settings,
#          logs, scratch directories) are its own and not in the SSS tree
#   bin/   the executable (the program makes its directory current), with
#          tests/'s directories linked in, so relative paths resolve as they do
#          next to tests/NAME
# The results table, the summary and the exit status do not depend on N; only
# the run times in the last column do.
#
# Time: every test takes a worker for its whole transpile, C compile and run.
# The C compile is by far the longest phase, and every test is one self-contained
# translation unit, so there are no shared objects to reuse. The run limit
# (QBOOSTER_RUN_TIMEOUT) is a wall-clock limit on the program alone; a test that
# exceeds it while other tests are running is run again alone, after all the
# others, and that run decides. Per-phase times (seconds) are written to
# build/sss-tests/phases.tsv: name, transpile, cc, run.
#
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
# (seconds, default 20), QBOOSTER_JOBS (tests at once when -j is not given).
set -uo pipefail

ROOT=$(cd "$(dirname "$0")/.." && pwd)
CC=${CC:-cc}
RUN_TIMEOUT=${QBOOSTER_RUN_TIMEOUT:-20}
MAX_OUTPUT=1048576
OUT="$ROOT/build/sss-tests"
RATCHET="$ROOT/conformance/sss-passing.txt"

JOBS=${QBOOSTER_JOBS:-$(nproc 2>/dev/null || getconf _NPROCESSORS_ONLN 2>/dev/null || echo 1)}
while [ $# -gt 0 ]; do
    case $1 in
    -j) [ $# -ge 2 ] || { echo "sss-tests: -j needs a number" >&2; exit 2; }; JOBS=$2; shift ;;
    -j*) JOBS=${1#-j} ;;
    *) break ;;
    esac
    shift
done
case $JOBS in
'' | *[!0-9]* | 0*) echo "sss-tests: job count must be a positive integer, not '$JOBS'" >&2; exit 2 ;;
esac

cd "$ROOT" || exit 2
SSS=${SSS_DIR:+$(SSS_DIR=$SSS_DIR scripts/fetch-sss.sh | tail -n 1)}
[ -n "$SSS" ] || SSS=$(scripts/fetch-sss.sh | tail -n 1)
[ -d "$SSS/tests" ] || { echo "sss-tests: no tests/ in $SSS" >&2; exit 2; }
SSS=$(cd "$SSS" && pwd)
timeout 300 make -s all >/dev/null 2>&1 || { echo "sss-tests: build failed" >&2; exit 2; }
CFLAGS=$(make -s print-cflags)
LDLIBS=$(cat build/libqbrt.ldlibs)

rm -rf "$OUT"
mkdir -p "$OUT/res"
if [ $# -gt 0 ]; then
    names=("$@")
else
    mapfile -t names < <(grep -v -e '^[[:space:]]*#' -e '^[[:space:]]*$' "$SSS/tests/list.txt" | tr -d '\r')
fi

now() { echo "${EPOCHREALTIME:-$(date +%s.%N)}"; }
elapsed() { awk -v a="$1" -v b="$2" 'BEGIN { printf "%.2f", b - a }'; }

# A test's own directory: see the header.
make_run_dir() { # FLAT
    local dir="$OUT/run/$1" p d
    rm -rf "$dir" && mkdir -p "$dir/root" "$dir/bin"
    for p in "$SSS"/* "$SSS"/.[!.]*; do
        [ -e "$p" ] || continue
        [ "$(basename "$p")" = .git ] && continue
        ln -s "$p" "$dir/root/$(basename "$p")"
    done
    for d in "$SSS"/tests/*/; do
        d=${d%/}
        ln -s "$d" "$dir/bin/$(basename "$d")"
    done
}

# Runs the program once; sets status and secs.
run_program() { # FLAT
    local flat=$1 t0
    t0=$(now)
    (cd "$OUT/run/$flat/root" && timeout "$RUN_TIMEOUT" "$OUT/run/$flat/bin/$flat" </dev/null 2>&1 | head -c "$MAX_OUTPUT" >"$OUT/$flat.out"; exit "${PIPESTATUS[0]}")
    status=$?
    secs=$(elapsed "$t0" "$(now)")
}

# Writes the result line of test IDX from status and secs.
record_run() { # IDX NAME
    local f="$OUT/res/$1"
    if [ "$status" -eq 0 ]; then
        printf '%s\tpass\t\t%.1f\n' "$2" "$secs" >"$f.tsv"
    elif [ "$status" -eq 124 ]; then
        printf '%s\trun-fail\ttimed out after %ss\t%.1f\n' "$2" "$RUN_TIMEOUT" "$secs" >"$f.tsv"
    else
        printf '%s\trun-fail\texit %s\t%.1f\n' "$2" "$status" "$secs" >"$f.tsv"
    fi
}

# One test: its result is left in build/sss-tests/res/IDX.tsv, its phase times in IDX.ph.
sss_test() { # IDX ENTRY
    local idx=$1 entry=$2 name flat src t0 t1 t2 status secs
    name=${entry%.bas}
    name=${name#tests/}
    flat=${name//\//__}
    src="$SSS/tests/$name.bas"
    if [ ! -f "$src" ]; then
        printf '%s\ttranspile-fail\tno such file tests/%s.bas\t\n' "$name" "$name" >"$OUT/res/$idx.tsv"
        return
    fi
    t0=$(now)
    # run from the SSS root: its $EMBED paths ('assets/...') are relative to the working directory (ADR-0015)
    if ! (cd "$SSS" && timeout 60 "$ROOT/build/qbooster" "$src" -o "$OUT/$flat.c") </dev/null 2>"$OUT/$flat.qbooster.log" >/dev/null; then
        printf '%s\ttranspile-fail\t%s\t\n' "$name" "$(head -n 1 "$OUT/$flat.qbooster.log" | sed "s|^[^:]*:[0-9]*: ||" | tr '\t' ' ')" >"$OUT/res/$idx.tsv"
        return
    fi
    t1=$(now)
    make_run_dir "$flat"
    # shellcheck disable=SC2086
    if ! timeout 300 "$CC" $CFLAGS -Iruntime/core -o "$OUT/run/$flat/bin/$flat" "$OUT/$flat.c" build/libqbrt.a $LDLIBS \
        >"$OUT/$flat.cc.log" 2>&1; then
        printf '%s\tcc-fail\t%s\t\n' "$name" "$(grep -m1 'error' "$OUT/$flat.cc.log" | tr '\t' ' ')" >"$OUT/res/$idx.tsv"
        return
    fi
    t2=$(now)
    run_program "$flat"
    printf '%s\t%s\t%s\t%s\n' "$name" "$(elapsed "$t0" "$t1")" "$(elapsed "$t1" "$t2")" "$secs" >"$OUT/res/$idx.ph"
    # a timeout under load is decided by a run of its own, after the others
    if [ "$status" -eq 124 ] && [ "$JOBS" -gt 1 ]; then
        : >"$OUT/res/$idx.retry"
    fi
    record_run "$idx" "$name"
}

trap 'kill $(jobs -p) 2>/dev/null; exit 130' INT TERM

n=${#names[@]}
i=0
while [ "$i" -lt "$n" ]; do
    while [ "$(jobs -rp | wc -l)" -ge "$JOBS" ]; do
        wait -n 2>/dev/null || true
    done
    sss_test "$i" "${names[$i]}" </dev/null >/dev/null 2>&1 &
    i=$((i + 1))
done
wait

for ((i = 0; i < n; i++)); do
    [ -f "$OUT/res/$i.retry" ] || continue
    entry=${names[$i]}
    name=${entry%.bas}
    name=${name#tests/}
    run_program "${name//\//__}"
    record_run "$i" "$name"
    printf '%s\t%s\n' "$i" "$secs" >>"$OUT/retried.txt"
done

: >"$OUT/results.tsv"
: >"$OUT/phases.tsv"
for ((i = 0; i < n; i++)); do
    if [ -f "$OUT/res/$i.tsv" ]; then
        cat "$OUT/res/$i.tsv" >>"$OUT/results.tsv"
    else
        printf '%s\trun-fail\tno result\t\n' "${names[$i]}" >>"$OUT/results.tsv"
    fi
    [ -f "$OUT/res/$i.ph" ] && cat "$OUT/res/$i.ph" >>"$OUT/phases.tsv"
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
awk -F'\t' -v j="$JOBS" '{ t += $2; c += $3; r += $4 } END { printf "summed phase times with -j %d: transpile %.0fs, cc %.0fs, run %.0fs\n", j, t, c, r }' "$OUT/phases.tsv"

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
