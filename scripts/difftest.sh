#!/usr/bin/env bash
# Differential random-program testing of qbooster against qb64pe
# (tools/difftest/README.md, docs/adr/0010-*.md).
#
#   scripts/difftest.sh [-n PROGRAMS] [-p PROBES] [-s SEED] [-m MASK] [-r MAXREDUCE]
#   scripts/difftest.sh --reduce SEED PROBE [-m MASK]
#
# Run mode: for seeds SEED .. SEED+PROGRAMS-1, generate a program of PROBES
# labelled probes (build/difftest gen), compile and run it with qb64pe and
# with qbooster, and compare the outputs probe by probe. Then reduce up to
# MAXREDUCE differing probes. Defaults: 5 programs, 200 probes, seed 1,
# the default area mask, MAXREDUCE 20.
#
# A probe that makes qb64pe fail (compile error, runtime error prompt, crash)
# is a generator defect: it is excluded and the program regenerated. A probe
# qbooster rejects or aborts on is recorded (kind "reject" or "abort") and
# excluded too, so the rest of the program is still compared.
#
# Output in build/difftest-out/: run/ (programs and outputs), results.tsv
# (seed, probe, kind), reduce/sSEED-pPROBE/final.bas with both outputs, and
# reduced.tsv (seed, probe, rounds, status, final probe line).
#
# Environment:
#   QB64PE                    qb64pe binary (default: qb64pe on PATH)
#   QBOOSTER_QB64PE_LOCK      lock file for qb64pe compiles when
#                             scripts/with-qb64pe-lock.sh is absent
#                             (default /tmp/qb64pe-install.lock)
#   QBOOSTER_COMPILE_TIMEOUT  seconds per qb64pe compile (default 300)
#   QBOOSTER_RUN_TIMEOUT      seconds per program run (default 10)
#
# qb64pe compiles inside its install directory; the lock is taken for each
# compile only, never across a run.
set -uo pipefail
unset DISPLAY WAYLAND_DISPLAY

ROOT=$(cd "$(dirname "$0")/.." && pwd -P)
QB64PE=${QB64PE:-$(command -v qb64pe || true)}
CC=${CC:-cc}
COMPILE_TIMEOUT=${QBOOSTER_COMPILE_TIMEOUT:-300}
RUN_TIMEOUT=${QBOOSTER_RUN_TIMEOUT:-10}
LOCK=${QBOOSTER_QB64PE_LOCK:-/tmp/qb64pe-install.lock}
MAX_OUTPUT=1048576
OUT="$ROOT/build/difftest-out"
DT="$ROOT/build/difftest"

NPROG=5
NPROBES=200
SEED=1
MASK=default
MAXREDUCE=20
MAXROUNDS=12
REDUCE_ONLY=0
while [ $# -gt 0 ]; do
    case "$1" in
    -n) NPROG=$2; shift ;;
    -p) NPROBES=$2; shift ;;
    -s) SEED=$2; shift ;;
    -m) MASK=$2; shift ;;
    -r) MAXREDUCE=$2; shift ;;
    --reduce) REDUCE_ONLY=1; RSEED=$2; RPROBE=$3; shift 2 ;;
    *) sed -n '2,12p' "$0" >&2; exit 2 ;;
    esac
    shift
done

if [ -z "$QB64PE" ] || [ ! -x "$QB64PE" ]; then
    echo "difftest: qb64pe not found; set QB64PE=/path/to/qb64pe" >&2
    exit 2
fi
cd "$ROOT" || exit 2
mkdir -p "$OUT/run" "$OUT/reduce"
timeout 300 make --no-print-directory -s all difftest >"$OUT/make.log" 2>&1 || { tail -n 30 "$OUT/make.log"; echo "difftest: build failed"; exit 2; }
CFLAGS=$(make --no-print-directory -s print-cflags)
LIBS=$(make --no-print-directory -s print-libs)

# qb64pe_build SRC EXE LOG
qb64pe_build() {
    rm -f "$2"
    if [ -x "$ROOT/scripts/with-qb64pe-lock.sh" ]; then
        QB64PE="$QB64PE" "$ROOT/scripts/with-qb64pe-lock.sh" timeout "$COMPILE_TIMEOUT" \
            "$QB64PE" -x -q -m "$1" -o "$2" </dev/null >"$3" 2>&1
    else
        flock "$LOCK" timeout "$COMPILE_TIMEOUT" "$QB64PE" -x -q -m "$1" -o "$2" </dev/null >"$3" 2>&1
    fi
    [ -x "$2" ]
}

# qbooster_build SRC EXE LOG: status 1 if qbooster rejects SRC, 2 if the C
# does not compile; C compiler messages go to LOG.cc
qbooster_build() {
    timeout 30 build/qbooster "$1" -o "$2.c" >"$3" 2>&1 || return 1
    # shellcheck disable=SC2086
    timeout 120 "$CC" $CFLAGS -Iruntime/core -o "$2" "$2.c" $LIBS >"$3.cc" 2>&1 || return 2
}

# c_label CFILE LINE: the probe a line of generated C belongs to. Statements
# are separated by qbrt_tmp_cleanup() or qbrt_tmp_free_to() calls; the label is the first
# "pN:" literal after the last separator before LINE.
c_label() {
    local c
    c=$(awk -v L="$2" 'NR < L && /qbrt_tmp_(cleanup\(\)|free_to\()/ { c = NR } END { print c + 0 }' "$1")
    awk -v c="$c" 'NR > c && match($0, /"p[0-9]+:"/) { print substr($0, RSTART + 1, RLENGTH - 3); exit }' "$1"
}

# run EXE OUTFILE; sets RUN_STATUS
run() {
    timeout "$RUN_TIMEOUT" "$1" </dev/null 2>"$2.stderr" | head -c "$MAX_OUTPUT" >"$2"
    RUN_STATUS=${PIPESTATUS[0]}
}

has_prompt() { grep -q -e 'Continue?' -e 'y/n' -e 'Runtime error' "$1" "$1.stderr"; }

# label_at_line SRC LINE: the probe label on a program line ("" if none)
label_at_line() { sed -n "${2}p" "$1" | grep -o '"p[0-9]*:"' | head -n 1 | tr -d '":'; }

# culprit SRC OUTPUT: the probe that was running when OUTPUT stopped
culprit() {
    local last
    last=$(grep -o '^p[0-9]*:' "$2" | tail -n 1 | tr -d ':')
    if [ -z "$last" ]; then
        grep -o '"p[0-9]*:"' "$1" | head -n 1 | tr -d '":'
        return
    fi
    if grep -q "^$last:\$" "$2"; then
        echo "$last"
        return
    fi
    grep -o '"p[0-9]*:"' "$1" | tr -d '":' | grep -A1 -x "$last" | sed -n 2p
}

add_excl() { if [ -z "$excl" ]; then excl=$1; else excl="$excl,$1"; fi; }

run_program() {
    local seed=$1 base="$OUT/run/s$1" attempt label line status
    excl=""
    for attempt in 1 2 3 4 5 6 7 8; do
        "$DT" gen "$seed" -m "$MASK" -n "$NPROBES" ${excl:+-x "$excl"} >"$base.bas"
        if ! qb64pe_build "$base.bas" "$base.qb64pe" "$base.qb64pe.log"; then
            line=$(grep -o '^LINE [0-9]*:' "$base.qb64pe.log" | head -n 1 | grep -o '[0-9]*')
            label=$([ -n "$line" ] && label_at_line "$base.bas" "$line")
            echo "  seed $seed: qb64pe compile failed${label:+ at $label} (generator defect)"
            [ -n "$label" ] || return 1
            printf '%s\t%s\tqb64pe-compile\n' "$seed" "${label#p}" >>"$OUT/results.tsv"
            add_excl "${label#p}"
            continue
        fi
        run "$base.qb64pe" "$base.qb64pe.txt"
        if [ "$RUN_STATUS" -ne 0 ] || has_prompt "$base.qb64pe.txt"; then
            label=$(culprit "$base.bas" "$base.qb64pe.txt")
            echo "  seed $seed: qb64pe run failed (exit $RUN_STATUS)${label:+ at $label} (generator defect)"
            [ -n "$label" ] || return 1
            printf '%s\t%s\tqb64pe-error\n' "$seed" "${label#p}" >>"$OUT/results.tsv"
            add_excl "${label#p}"
            continue
        fi
        qbooster_build "$base.bas" "$base.qbooster" "$base.qbooster.log"
        status=$?
        if [ "$status" -eq 2 ]; then
            line=$(grep -o -m1 '\.c:[0-9]*:[0-9]*: error' "$base.qbooster.log.cc" | cut -d: -f2)
            label=$([ -n "$line" ] && c_label "$base.qbooster.c" "$line")
            echo "  seed $seed: generated C does not compile${label:+ at $label}: $(grep -m1 'error' "$base.qbooster.log.cc" | sed 's/.*error: //')"
            [ -n "$label" ] || return 1
            printf '%s\t%s\tcc-error\n' "$seed" "${label#p}" >>"$OUT/results.tsv"
            add_excl "${label#p}"
            continue
        fi
        if [ "$status" -eq 1 ]; then
            line=$(grep -o -m1 '\.bas:[0-9]*: error' "$base.qbooster.log" | grep -o '[0-9]*')
            label=$([ -n "$line" ] && label_at_line "$base.bas" "$line")
            echo "  seed $seed: qbooster rejected${label:+ $label}: $(head -n 1 "$base.qbooster.log")"
            [ -n "$label" ] || return 1
            printf '%s\t%s\treject\n' "$seed" "${label#p}" >>"$OUT/results.tsv"
            add_excl "${label#p}"
            continue
        fi
        grep -o '\.c:[0-9]*:[0-9]*: warning' "$base.qbooster.log.cc" | cut -d: -f2 | while read -r line; do
            label=$(c_label "$base.qbooster.c" "$line")
            printf '%s\t%s\tcc-warning\n' "$seed" "${label#p}" >>"$OUT/results.tsv"
            echo "  seed $seed: C warning at $label: $(grep -m1 ":$line:[0-9]*: warning" "$base.qbooster.log.cc" | sed 's/.*warning: //')"
        done
        run "$base.qbooster" "$base.qbooster.txt"
        "$DT" cmp "$base.qb64pe.txt" "$base.qbooster.txt" >"$base.diff"
        if [ "$RUN_STATUS" -ne 0 ]; then
            label=$(head -n 1 "$base.diff")
            echo "  seed $seed: qbooster exit $RUN_STATUS${label:+ at $label}"
            [ -n "$label" ] || return 1
            printf '%s\t%s\tabort\n' "$seed" "${label#p}" >>"$OUT/results.tsv"
            add_excl "${label#p}"
            continue
        fi
        local n
        n=$(wc -l <"$base.diff")
        echo "  seed $seed: $((NPROBES - $(echo "$excl" | tr ',' '\n' | grep -c .))) probes compared, $n differ"
        while read -r label; do
            printf '%s\t%s\tdiff\n' "$seed" "${label#p}" >>"$OUT/results.tsv"
        done <"$base.diff"
        COMPARED=$((COMPARED + NPROBES - $(echo "$excl" | tr ',' '\n' | grep -c .)))
        return 0
    done
    echo "  seed $seed: gave up after 8 attempts"
    return 1
}

# reduce SEED PROBE: writes $OUT/reduce/sSEED-pPROBE/
reduce() {
    local seed=$1 probe=$2 dir="$OUT/reduce/s$1-p$2" path="" round status="fixpoint" next
    mkdir -p "$dir"
    for round in $(seq 1 "$MAXROUNDS"); do
        "$DT" reduce "$seed" "$probe" -m "$MASK" -p "$path" >"$dir/r.bas" 2>"$dir/r.map"
        if ! qb64pe_build "$dir/r.bas" "$dir/r.qb64pe" "$dir/r.qb64pe.log"; then status="qb64pe-compile"; break; fi
        run "$dir/r.qb64pe" "$dir/r.qb64pe.txt"
        if [ "$RUN_STATUS" -ne 0 ] || has_prompt "$dir/r.qb64pe.txt"; then status="qb64pe-error"; break; fi
        if ! qbooster_build "$dir/r.bas" "$dir/r.qbooster" "$dir/r.qbooster.log"; then status="reject"; break; fi
        run "$dir/r.qbooster" "$dir/r.qbooster.txt"
        "$DT" cmp "$dir/r.qb64pe.txt" "$dir/r.qbooster.txt" >"$dir/r.diff"
        if ! grep -qx c0 "$dir/r.diff"; then
            [ "$round" -eq 1 ] && status="not-isolated"
            break
        fi
        next=""
        while read -r label p; do
            [ "$label" = c0 ] && continue
            if grep -qx "$label" "$dir/r.diff"; then next=$p; break; fi
        done <"$dir/r.map"
        [ -n "$next" ] || break
        path=$next
    done
    "$DT" reduce "$seed" "$probe" -m "$MASK" -p "$path" -f >"$dir/final.bas"
    if qb64pe_build "$dir/final.bas" "$dir/final.qb64pe" "$dir/final.qb64pe.log"; then
        run "$dir/final.qb64pe" "$dir/final.qb64pe.txt"
    fi
    if qbooster_build "$dir/final.bas" "$dir/final.qbooster" "$dir/final.qbooster.log"; then
        run "$dir/final.qbooster" "$dir/final.qbooster.txt"
    fi
    if cmp -s "$dir/final.qb64pe.txt" "$dir/final.qbooster.txt"; then status="$status,final-same"; fi
    local probe_line
    probe_line=$(grep -v -e "^'" -e '^\$' -e '^ON ERROR' -e '^DIM ' -e '^SYSTEM' -e '^[a-z][0-9] = ' "$dir/final.bas" | head -n 1)
    printf '%s\t%s\t%s\t%s\t%s\n' "$seed" "$probe" "$round" "$status" "$probe_line" >>"$OUT/reduced.tsv"
    echo "  s$seed p$probe: $status after $round round(s): $probe_line"
    echo "    qb64pe:   $(head -c 200 "$dir/final.qb64pe.txt" 2>/dev/null | tr '\n' '|')"
    echo "    qbooster: $(head -c 200 "$dir/final.qbooster.txt" 2>/dev/null | tr '\n' '|')"
}

if [ "$REDUCE_ONLY" -eq 1 ]; then
    reduce "$RSEED" "$RPROBE"
    exit 0
fi

: >"$OUT/results.tsv"
: >"$OUT/reduced.tsv"
COMPARED=0
echo "difftest: $NPROG program(s) x $NPROBES probes from seed $SEED, mask $MASK"
for i in $(seq 0 $((NPROG - 1))); do
    run_program $((SEED + i))
done
ndiff=$(grep -c -P '\t(diff|abort|reject|cc-error|cc-warning)$' "$OUT/results.tsv")
echo "difftest: $COMPARED probes compared; $ndiff differ (diff/abort/reject/cc-error/cc-warning); $(grep -c -P '\tqb64pe-' "$OUT/results.tsv") excluded as generator defects"
[ "$ndiff" -gt 0 ] || exit 0

echo "difftest: reducing up to $MAXREDUCE"
grep -P '\t(diff|abort)$' "$OUT/results.tsv" | head -n "$MAXREDUCE" | while IFS=$'\t' read -r seed probe _; do
    reduce "$seed" "$probe"
done
echo "difftest: distinct reduced probes:"
cut -f5 "$OUT/reduced.tsv" | sort | uniq -c | sort -rn
exit 1
