#!/usr/bin/env bash
# Milestone M2: build and run the SSS console unit tests with qbooster.
#
# usage: scripts/sss-tests.sh [-j N] [--host-driven] [--watchdog] [NAME...]
#
# --host-driven runs every test host-driven (QBRT_EXEC=host, as QBRT_EXEC=host
# in the environment does; docs/adr/1062-*.md); QBRT_POLL_BUDGET_NS reaches the
# tests. --watchdog translates with qbooster --watchdog. The ratchet is the same.
#
# For each entry of tests/list.txt in the SSS checkout (or only the entries
# given as arguments): qbooster -> C -> cc -> run. Each test is classified as
#   transpile-fail  qbooster rejected it (first diagnostic recorded)
#   cc-fail         the generated C did not compile
#   run-fail        nonzero exit, over the CPU limit, or past the wall-clock cap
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
# the times in the time column do.
#
# Time: every test takes a worker for its whole transpile, C compile and run.
# The C compile is by far the longest phase, and every test is a program of its
# own, so there are no shared objects to reuse; a test qbooster splits into
# parts (ADR-1309) has them compiled one after another (scripts/cc-program.sh
# -j 1), since N tests already run at once. The run limit
# (QBOOSTER_RUN_TIMEOUT, default 20 s) is a limit on the program's CPU time
# (user + system, from bash's times builtin), which waiting for a CPU does not
# add to; ulimit -t ends a program one second past it. A wall-clock cap
# (QBOOSTER_RUN_WALL_CAP, default 120 s) only guards against a program that
# hangs. A test whose CPU time the default does not fit has a limit of its own
# in conformance/sss-cpu-limits.txt (ADR-1210), which replaces the default for
# that test only. CPU time still grows when other tests share a core (SMT) or the clock
# drops, so a test over the CPU limit while other tests were running is run
# again alone, after all the others, and that run decides. Per-phase times
# (seconds) are written to build/sss-tests/phases.tsv: name, transpile, cc,
# run (wall clock), run CPU.
#
# Tests run with QBRT_AUDIO_DRAIN=never: the audio queue accumulates on every
# backend, so an sdl2 build gives the headless results (ADR-1057).
#
# Results: build/sss-tests/results.tsv (name, status, detail, run CPU seconds,
# run wall-clock seconds; the times are empty when the test did not get to run).
#
# Ratchet: conformance/sss-passing.txt lists tests that must pass. The exit
# status is non-zero only if a listed test does not pass; a listed test that
# runs past the CPU limit or the wall-clock cap is a failure like any other. A
# passing test that takes more than half its CPU limit is reported as slow, so a
# slowdown shows up before it becomes a failure.
#
# Environment: SSS_DIR (default: scripts/fetch-sss.sh), CC, QBOOSTER_RUN_TIMEOUT
# (CPU seconds, default 20), QBOOSTER_SSS_CPU_LIMITS (the per-test limits file
# instead of conformance/sss-cpu-limits.txt), QBOOSTER_RUN_WALL_CAP (seconds, default 120),
# QBOOSTER_JOBS (tests at once when -j is not given), QBOOSTER_SSS_OUT (the
# output directory instead of build/sss-tests; scripts/sss-tests-test.sh).
set -uo pipefail

ROOT=$(cd "$(dirname "$0")/.." && pwd -P)
CC=${CC:-cc}
RUN_TIMEOUT=${QBOOSTER_RUN_TIMEOUT:-20}
CPU_LIMITS=${QBOOSTER_SSS_CPU_LIMITS:-$ROOT/conformance/sss-cpu-limits.txt}
WALL_CAP=${QBOOSTER_RUN_WALL_CAP:-120}
MAX_OUTPUT=1048576
OUT=${QBOOSTER_SSS_OUT:-$ROOT/build/sss-tests}
RATCHET="$ROOT/conformance/sss-passing.txt"

JOBS=${QBOOSTER_JOBS:-$(nproc 2>/dev/null || getconf _NPROCESSORS_ONLN 2>/dev/null || echo 1)}
QB_FLAGS=()
MODE=${QBRT_EXEC:-straight}
while [ $# -gt 0 ]; do
    case $1 in
    -j) [ $# -ge 2 ] || { echo "sss-tests: -j needs a number" >&2; exit 2; }; JOBS=$2; shift ;;
    -j*) JOBS=${1#-j} ;;
    --host-driven) MODE=host ;;
    --watchdog) QB_FLAGS=(--watchdog) ;;
    *) break ;;
    esac
    shift
done
case $MODE in
straight | host) export QBRT_EXEC=$MODE ;;
*) echo "sss-tests: QBRT_EXEC must be straight or host, not '$MODE'" >&2; exit 2 ;;
esac
case $JOBS in
'' | *[!0-9]* | 0*) echo "sss-tests: job count must be a positive integer, not '$JOBS'" >&2; exit 2 ;;
esac

cd "$ROOT" || exit 2
SSS=${SSS_DIR:+$(SSS_DIR=$SSS_DIR scripts/fetch-sss.sh | tail -n 1)}
[ -n "$SSS" ] || SSS=$(scripts/fetch-sss.sh | tail -n 1)
[ -d "$SSS/tests" ] || { echo "sss-tests: no tests/ in $SSS" >&2; exit 2; }
SSS=$(cd "$SSS" && pwd -P)
timeout 300 make --no-print-directory -s all >/dev/null 2>&1 || { echo "sss-tests: build failed" >&2; exit 2; }
CFLAGS=$(make --no-print-directory -s print-cflags)
LIBS=$(make --no-print-directory -s print-libs)

rm -rf "$OUT"
mkdir -p "$OUT/res"
if [ $# -gt 0 ]; then
    names=("$@")
else
    names=()
    while IFS= read -r line; do
        names+=("$line")
    done < <(grep -v -e '^[[:space:]]*#' -e '^[[:space:]]*$' "$SSS/tests/list.txt" | tr -d '\r')
fi

if [ -f "$CPU_LIMITS" ] &&
    awk '!/^[[:space:]]*(#|$)/ && !(NF == 2 && $2 ~ /^[1-9][0-9]*$/) { bad = 1 } END { exit !bad }' "$CPU_LIMITS"; then
    echo "sss-tests: every line of $CPU_LIMITS must be NAME SECONDS" >&2
    exit 2
fi
# The CPU limit of test NAME: its line in CPU_LIMITS, else the default.
cpu_limit() { # NAME
    local l
    l=$(awk -v t="$1" '!/^[[:space:]]*#/ && $1 == t { print $2; exit }' "$CPU_LIMITS" 2>/dev/null)
    echo "${l:-$RUN_TIMEOUT}"
}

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

# The exit status of a program that the soft ulimit -t ended (SIGXCPU), as timeout reports it.
XCPU_STATUS=$((128 + $(kill -l XCPU)))

# Runs the program once under CPU limit LIMIT; sets limit, status, secs (wall
# clock) and cpu (user + system: the second line of times in the subshell,
# whose children are timeout, the program it waits for, and head).
run_program() { # FLAT LIMIT
    local flat=$1 t0
    limit=$2
    t0=$(now)
    (
        cd "$OUT/run/$flat/root" || exit 2
        ulimit -c 0
        ulimit -S -t $((limit + 1))
        QBRT_AUDIO_DRAIN=never timeout "$WALL_CAP" "$OUT/run/$flat/bin/$flat" </dev/null 2>&1 | head -c "$MAX_OUTPUT" >"$OUT/$flat.out"
        st=${PIPESTATUS[0]}
        times >"$OUT/$flat.times"
        exit "$st"
    )
    status=$?
    secs=$(elapsed "$t0" "$(now)")
    cpu=$(awk 'NR == 2 {
        t = 0
        for (i = 1; i <= 2; i++) { split($i, p, /[ms]/); t += p[1] * 60 + p[2] }
        printf "%.2f", t
    }' "$OUT/$flat.times" 2>/dev/null)
    [ -n "$cpu" ] || cpu=0
}

# Sets over to 1 when the run went past the CPU limit or the wall-clock cap.
check_limits() {
    over=0
    if [ "$status" -eq "$XCPU_STATUS" ] || [ "$status" -eq 124 ] ||
        awk -v c="$cpu" -v l="$limit" 'BEGIN { exit !(c > l) }'; then
        over=1
    fi
}

# Writes the result line of test IDX from status, cpu and secs.
record_run() { # IDX NAME
    local f="$OUT/res/$1" over
    check_limits
    if [ "$status" -eq 124 ]; then
        printf '%s\trun-fail\tpast the %ss wall-clock cap\t%.1f\t%.1f\n' "$2" "$WALL_CAP" "$cpu" "$secs" >"$f.tsv"
    elif [ "$over" -eq 1 ]; then
        printf '%s\trun-fail\tover the %ss CPU limit\t%.1f\t%.1f\n' "$2" "$limit" "$cpu" "$secs" >"$f.tsv"
    elif [ "$status" -eq 0 ]; then
        printf '%s\tpass\t\t%.1f\t%.1f\n' "$2" "$cpu" "$secs" >"$f.tsv"
    else
        printf '%s\trun-fail\texit %s\t%.1f\t%.1f\n' "$2" "$status" "$cpu" "$secs" >"$f.tsv"
    fi
}

# One test: its result is left in build/sss-tests/res/IDX.tsv, its phase times in IDX.ph.
sss_test() { # IDX ENTRY
    local idx=$1 entry=$2 name flat src t0 t1 t2 status secs cpu over limit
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
    if ! (cd "$SSS" && timeout 60 "$ROOT/build/qbooster" ${QB_FLAGS[@]+"${QB_FLAGS[@]}"} "$src" -o "$OUT/$flat.c") </dev/null 2>"$OUT/$flat.qbooster.log" >/dev/null; then
        printf '%s\ttranspile-fail\t%s\t\n' "$name" "$(head -n 1 "$OUT/$flat.qbooster.log" | sed "s|^[^:]*:[0-9]*: ||" | tr '\t' ' ')" >"$OUT/res/$idx.tsv"
        return
    fi
    t1=$(now)
    make_run_dir "$flat"
    # shellcheck disable=SC2086
    # one compile at a time: JOBS tests already run at once (a split program's parts, ADR-1309)
    if ! timeout 300 scripts/cc-program.sh -j 1 "$OUT/run/$flat/bin/$flat" "$OUT/$flat.c" "$CC" $CFLAGS -Iruntime/core -- $LIBS \
        >"$OUT/$flat.cc.log" 2>&1; then
        printf '%s\tcc-fail\t%s\t\n' "$name" "$(grep -m1 'error' "$OUT/$flat.cc.log" | tr '\t' ' ')" >"$OUT/res/$idx.tsv"
        return
    fi
    t2=$(now)
    run_program "$flat" "$(cpu_limit "$name")"
    printf '%s\t%s\t%s\t%s\t%s\n' "$name" "$(elapsed "$t0" "$t1")" "$(elapsed "$t1" "$t2")" "$secs" "$cpu" >"$OUT/res/$idx.ph"
    # a run over a limit while other tests were running is decided by a run of its own, after the others
    check_limits
    if [ "$over" -eq 1 ] && [ "$JOBS" -gt 1 ]; then
        : >"$OUT/res/$idx.retry"
    fi
    record_run "$idx" "$name"
}

trap 'kill $(jobs -p) 2>/dev/null; exit 130' INT TERM

n=${#names[@]}
i=0
while [ "$i" -lt "$n" ]; do
    while [ "$(jobs -rp | wc -l)" -ge "$JOBS" ]; do
        # bash before 4.3 (macOS) has no wait -n
        wait -n 2>/dev/null || sleep 0.2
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
    run_program "${name//\//__}" "$(cpu_limit "$name")"
    record_run "$i" "$name"
    printf '%s\t%s\t%s\n' "$i" "$cpu" "$secs" >>"$OUT/retried.txt"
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

echo "SSS tests (pinned $(tr -d '[:space:]' <"$ROOT/sss.ref" | head -c 12); execution $MODE${QB_FLAGS[*]:+, qbooster ${QB_FLAGS[*]}}${QBRT_POLL_BUDGET_NS:+, poll budget ${QBRT_POLL_BUDGET_NS} ns})"
echo "time: CPU / wall clock"
awk -F'\t' '{ printf "%-28s %-15s %13s  %s\n", $1, $2, ($4 == "" ? "-" : $4 "s / " $5 "s"), $3 }' "$OUT/results.tsv" | cut -c1-160
echo
for st in pass run-fail cc-fail transpile-fail; do
    printf '%-15s %s\n' "$st" "$(awk -F'\t' -v s="$st" '$2==s' "$OUT/results.tsv" | wc -l)"
done
limits_file=$CPU_LIMITS
[ -f "$limits_file" ] || limits_file=/dev/null
slow=$(awk -v lim="$RUN_TIMEOUT" -v lf="$limits_file" '
    FILENAME == lf { if ($1 !~ /^#/ && NF == 2) own[$1] = $2; next }
    { l = ($1 in own) ? own[$1] : lim }
    $2 == "pass" && $4 + 0 > l / 2 { printf " %s (%ss of %ss)", $1, $4, l }' "$limits_file" FS='\t' "$OUT/results.tsv")
if [ -n "$slow" ]; then
    echo "slow: over half the CPU limit:$slow"
fi
awk -F'\t' -v j="$JOBS" '{ t += $2; c += $3; r += $4; u += $5 } END { printf "summed phase times with -j %d: transpile %.0fs, cc %.0fs, run %.0fs (CPU %.0fs)\n", j, t, c, r, u }' "$OUT/phases.tsv"

: >"$OUT/required.txt"
if [ -f "$RATCHET" ]; then
    grep -v -e '^[[:space:]]*#' -e '^[[:space:]]*$' "$RATCHET" | tr -d '\r' >"$OUT/required.txt"
fi
regressed=()
while IFS= read -r t; do
    st=$(awk -F'\t' -v t="$t" '$1==t {print $2}' "$OUT/results.tsv")
    if [ $# -gt 0 ] && [ -z "$st" ]; then continue; fi
    [ "$st" = pass ] || regressed+=("$t")
done <"$OUT/required.txt"
# membership is read from the file, not from a pipe: under pipefail, grep -q
# leaving a pipe early could kill its writer with SIGPIPE (#164)
newly=()
while IFS=$'\t' read -r n st _; do
    [ "$st" = pass ] || continue
    grep -qxF -- "$n" "$OUT/required.txt" || newly+=("$n")
done <"$OUT/results.tsv"

if [ "${#newly[@]}" -gt 0 ]; then
    echo "newly passing: add to conformance/sss-passing.txt: ${newly[*]}"
fi
if [ "${#regressed[@]}" -gt 0 ]; then
    echo "sss-tests: required tests not passing: ${regressed[*]}"
    exit 1
fi
