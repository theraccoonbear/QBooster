#!/usr/bin/env bash
# Milestone M4 frame-time bench (#60): SSS's game built with qbooster against the
# qb64pe builds, on SSS's own bench scripts, timed by SSS's own per-phase counters.
#
# usage: scripts/sss-bench.sh [--no-build] [--runs N] [--cpu LIST] [SCRIPT ...]
#
#   SCRIPT     an input script of the SSS checkout's tests/bench/ (bench, level1,
#              level4; default: bench level1)
#   --runs N   runs per build and script (default 5)
#   --cpu LIST pin every run (the game and, for qb64pe, its Xvfb) to these CPUs
#              with taskset (a taskset -c list: 7, 4-7); default: not pinned.
#              A qb64pe build runs several threads (the program, the display,
#              Mesa's software renderer) and Xvfb; pinned to one CPU they share it,
#              and its frame time on SSS's bench grows about fourfold (ADR-1060).
#              The qbooster build is single-threaded and does not change.
#   --no-build use the builds scripts/sss-game.sh already made
#
# Three builds of sss.bas, all from scripts/sss-game.sh:
#   qbooster   build/sss-game/sss: qbooster, the headless backend, the project's -O2
#   qb64pe     build/sss-game/qb64pe/sss: qb64pe as SSS's tools/buildqb builds it,
#              which leaves the generated C++ unoptimised (OptimizeCppProgram off)
#   qb64pe-o2  build/sss-game/qb64pe-o2/sss: the same with OptimizeCppProgram on (-O2)
# The qb64pe builds and their runs need qb64pe and Xvfb, so the bench runs in the
# dev container: scripts/dev.sh make sss-bench.
#
# Each run is what SSS's tools/container/in/bench.sh does: sss --input-script
# tests/bench/SCRIPT.txt --bench FILE, whose "#!" header sets the seed, the frame
# count and the scene. Input-script runs skip SSS's 60 fps throttle, so the game runs
# flat out; with --bench, SSS times each rendered frame in phases (src/sys/bench.bas,
# TIMER(0.001)) and writes avg, p95 and worst milliseconds per phase. The qb64pe
# builds run under xvfb-run with SSS's screen; the qbooster build uses the headless
# backend and needs no X server. The builds take turns run by run, so a change in
# machine load falls on all of them. Every run is launched from a fresh folder under
# build/sss-bench/BUILD/SCRIPT/runN/ (bench.txt, game.out), under timeout, with
# stdin from /dev/null; a run that exits non-zero, writes no table or prints
# "Continue?" fails the bench.
#
# Printed per script: each run's wall-clock time and CPU time (user + system of the
# run and its children, Xvfb included; start-up included in both), SSS's average total
# frame time and the 1-minute load average when the run started; then, per phase and
# for the wall-clock and CPU times, the median and spread (max-min) of the per-run
# values of each build, and the ratio of the qbooster median to each qb64pe median
# (above 1: the qbooster build is slower). The same goes to build/sss-bench/summary.txt.
# SSS's phase times are wall-clock, so other load on the machine inflates them.
#
# It is a measurement, not a test: it exits 0 whatever the ratios, and non-zero only
# when a build or a run fails. Compare numbers from one machine in one sitting, and
# re-run when the load average was high.
#
# Environment: SSS_DIR (default: scripts/fetch-sss.sh), CC, QB64PE,
# QBOOSTER_BENCH_TIMEOUT (seconds per run, default 600).
set -uo pipefail

ROOT=$(cd "$(dirname "$0")/.." && pwd -P)
RUN_TIMEOUT=${QBOOSTER_BENCH_TIMEOUT:-600}
PHASES="sim backdrop scene_build raster particles overlay fx hud rest total"
BUILDS="qbooster qb64pe qb64pe-o2"

die() { echo "sss-bench: $*" >&2; exit 2; }
usage() { die "usage: $0 [--no-build] [--runs N] [--cpu LIST] [SCRIPT ...]"; }
bin_of() { if [ "$1" = qbooster ]; then echo "$ROOT/build/sss-game/sss"; else echo "$ROOT/build/sss-game/$1/sss"; fi; }

BUILD=1
RUNS=5
CPU=
while [ $# -gt 0 ]; do
    case $1 in
    --no-build) BUILD=0 ;;
    --runs) [ $# -ge 2 ] || usage; RUNS=$2; shift ;;
    --cpu) [ $# -ge 2 ] || usage; CPU=$2; shift ;;
    -*) usage ;;
    *) break ;;
    esac
    shift
done
[[ $RUNS =~ ^[1-9][0-9]*$ ]] || die "--runs needs a whole number 1 or more, got '$RUNS'"
[ -z "$CPU" ] || [[ $CPU =~ ^[0-9][0-9,-]*$ ]] || die "--cpu needs a CPU list (7, 4-7), got '$CPU'"
[ $# -gt 0 ] || set -- bench level1

cd "$ROOT" || exit 2
SSS=${SSS_DIR:+$(SSS_DIR=$SSS_DIR scripts/fetch-sss.sh | tail -n 1)}
[ -n "$SSS" ] || SSS=$(scripts/fetch-sss.sh | tail -n 1)
SSS=$(cd "$SSS" && pwd -P) || die "no SSS checkout"
for s in "$@"; do
    [ -f "$SSS/tests/bench/$s.txt" ] || die "no tests/bench/$s.txt in $SSS"
done

command -v xvfb-run >/dev/null || die "no xvfb-run for the qb64pe builds; run in the dev container (scripts/dev.sh make sss-bench)"
if [ "$BUILD" = 1 ]; then
    scripts/sss-game.sh sss.bas || die "scripts/sss-game.sh failed"
    scripts/sss-game.sh --qb64pe sss.bas || die "scripts/sss-game.sh --qb64pe failed"
    scripts/sss-game.sh --qb64pe-o2 sss.bas || die "scripts/sss-game.sh --qb64pe-o2 failed"
fi
for b in $BUILDS; do
    [ -x "$(bin_of "$b")" ] || die "no $(bin_of "$b") (run without --no-build)"
done

PINCMD=()
if [ -n "$CPU" ]; then
    command -v taskset >/dev/null || die "--cpu needs taskset"
    PINCMD=(taskset -c "$CPU")
    "${PINCMD[@]}" true || die "cannot pin to CPU $CPU"
fi

OUT="$ROOT/build/sss-bench"
rm -rf "$OUT"
mkdir -p "$OUT"
SUMMARY="$OUT/summary.txt"

loadavg() { cut -d' ' -f1 /proc/loadavg; }

# run_one BUILD SCRIPT N: one bench run; prints "WALL_S CPU_S TOTAL_MS LOAD"
run_one() {
    local b=$1 s=$2 n=$3 dir cmd status load TIMEFORMAT='%3R %3U %3S'
    dir="$OUT/$b/$s/run$n"
    mkdir -p "$dir/settings"
    if [ "$b" = qbooster ]; then
        cmd=(env -u DISPLAY "${PINCMD[@]}" "$(bin_of "$b")")
    else
        cmd=("${PINCMD[@]}" xvfb-run -a -s "-screen 0 1280x720x24" "$(bin_of "$b")")
    fi
    load=$(loadavg)
    { time (cd "$dir" && timeout "$RUN_TIMEOUT" "${cmd[@]}" --input-script "$SSS/tests/bench/$s.txt" \
        --settings-dir settings --bench bench.txt </dev/null >game.out 2>&1); } 2>"$dir/time.txt"
    status=$?
    if [ "$status" != 0 ] || [ ! -s "$dir/bench.txt" ] || grep -qE 'Continue\?|y/n' "$dir/game.out"; then
        grep -v '^ALSA lib' "$dir/game.out" | tail -n 5 >&2
        die "$b run $n of $s failed (exit $status; see $dir)"
    fi
    read -r real user sys <"$dir/time.txt"
    awk -v real="$real" -v cpu="$(awk -v u="$user" -v s="$sys" 'BEGIN { printf "%.3f", u + s }')" -v load="$load" \
        '$1 == "total" { printf "%s %s %s %s\n", real, cpu, $2, load }' "$dir/bench.txt"
}

# median, min and max of the numbers on stdin
stats() {
    sort -g | awk '{ v[NR] = $1 } END { m = (NR % 2) ? v[(NR + 1) / 2] : (v[NR / 2] + v[NR / 2 + 1]) / 2; printf "%.3f %.3f %.3f\n", m, v[1], v[NR] }'
}

# values BUILD SCRIPT PHASE: the per-run values of one phase (or wall_s, cpu_s), one per line
values() {
    local f
    case $3 in
    wall_s) awk '{ print $1 }' "$OUT/$1/$2/runs.txt"; return ;;
    cpu_s) awk '{ print $2 }' "$OUT/$1/$2/runs.txt"; return ;;
    esac
    for f in "$OUT/$1/$2"/run*/bench.txt; do
        awk -v p="$3" '$1 == p { print $2 }' "$f"
    done
}

{
    echo "sss-bench: SSS $(git -C "$SSS" rev-parse --short HEAD 2>/dev/null), $RUNS runs per build and script"
    echo "cpu: $(sed -n 's/^model name[[:space:]]*:[[:space:]]*//p' /proc/cpuinfo 2>/dev/null | head -n 1)"
    if [ ${#PINCMD[@]} -gt 0 ]; then echo "pinned: CPUs $CPU (taskset)"; else echo "pinned: no"; fi
} | tee "$SUMMARY"

for s in "$@"; do
    frames=$(sed -n 's/^#![[:space:]]*frames[[:space:]:]*\([0-9]*\).*/\1/p' "$SSS/tests/bench/$s.txt" | head -n 1)
    {
        echo
        echo "=== tests/bench/$s.txt (${frames:-?} frames) ==="
        printf '%-10s %4s %9s %9s %12s %6s\n' build run wall_s cpu_s total_ms/fr load1
    } | tee -a "$SUMMARY"
    for n in $(seq 1 "$RUNS"); do
        for b in $BUILDS; do
            r=$(run_one "$b" "$s" "$n") || exit 1
            echo "$r" >>"$OUT/$b/$s/runs.txt"
            read -r wall cpu total load <<<"$r"
            printf '%-10s %4d %9s %9s %12s %6s\n' "$b" "$n" "$wall" "$cpu" "$total" "$load" | tee -a "$SUMMARY"
        done
    done
    {
        echo
        echo "median (spread max-min) of the per-run averages in ms per frame; wall_s and cpu_s in seconds per run"
        printf '%-12s %17s %17s %17s %8s %8s\n' phase qbooster qb64pe qb64pe-o2 "q/qb64pe" "q/o2"
        for p in $PHASES wall_s cpu_s; do
            line=$(printf '%-12s' "$p")
            declare -A med=()
            for b in $BUILDS; do
                read -r m lo hi < <(values "$b" "$s" "$p" | stats)
                med[$b]=$m
                line+=$(awk -v m="$m" -v lo="$lo" -v hi="$hi" 'BEGIN { printf " %8.3f (%6.3f)", m, hi - lo }')
            done
            line+=$(awk -v q="${med[qbooster]}" -v a="${med[qb64pe]}" -v b="${med[qb64pe-o2]}" 'BEGIN {
                printf " %8s %8s", (a > 0) ? sprintf("%.2f", q / a) : "-", (b > 0) ? sprintf("%.2f", q / b) : "-" }')
            echo "$line"
        done
    } | tee -a "$SUMMARY"
done
echo
echo "sss-bench: runs and tables in $OUT; summary in $SUMMARY"
