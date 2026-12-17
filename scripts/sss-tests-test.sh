#!/usr/bin/env bash
# Tests of scripts/sss-tests.sh against a stand-in SSS checkout of small
# programs: the run limit counts CPU time, not time spent waiting; a program
# over the CPU limit or past the wall-clock cap fails; a test listed in
# conformance/sss-passing.txt is never reported as newly passing (#164).
#
# The busy probe spins until the CPU limit ends it, and runs under the default
# wall-clock cap, so however little CPU a loaded host gives it, it reaches the
# CPU limit long before the cap. The hang probe sleeps, using no CPU, and runs
# in a second pass with a 4 s cap so that this test stays short (#207).
set -uo pipefail

ROOT=$(cd "$(dirname "$0")/.." && pwd -P)
T=$(mktemp -d)
trap 'rm -rf "$T"' EXIT
mkdir -p "$T/sss/tests"
listed=$(grep -v -e '^[[:space:]]*#' -e '^[[:space:]]*$' "$ROOT/conformance/sss-passing.txt" | head -n 1 | tr -d '\r')

printf '$CONSOLE:ONLY\nPRINT "ok"\nSYSTEM\n' >"$T/sss/tests/$listed.bas"
# waits 2 s, past the 1 s CPU limit in wall-clock time only
printf '$CONSOLE:ONLY\n_DELAY 2\nPRINT "waited"\nSYSTEM\n' >"$T/sss/tests/wait_probe.bas"
# busy until the CPU limit ends it
printf '$CONSOLE:ONLY\nDO\n    n# = n# + 1\nLOOP\n' >"$T/sss/tests/busy_probe.bas"
# sleeps past the wall-clock cap
printf '$CONSOLE:ONLY\n_DELAY 30\nSYSTEM\n' >"$T/sss/tests/hang_probe.bas"
printf '%s\n' "$listed" wait_probe busy_probe hang_probe >"$T/sss/tests/list.txt"

# Where ulimit -t does not stop a busy loop with SIGXCPU (status 152: Windows,
# where MSYS2 refuses to set the limit, docs/adr/1344-*.md) the CPU-limit
# checks are skipped; the wall-clock cap still holds there.
cpu_limit=1
probe=$( (ulimit -S -t 1 && exec timeout 10 sh -c 'while :; do :; done') </dev/null >/dev/null 2>&1; echo $?) 2>/dev/null
[ "$probe" -eq 152 ] || cpu_limit=0
busy=busy_probe
[ "$cpu_limit" = 1 ] || busy=

out=$(SSS_DIR="$T/sss" QBOOSTER_SSS_OUT="$T/out" QBOOSTER_RUN_TIMEOUT=1 QBOOSTER_RUN_WALL_CAP=120 \
    timeout 600 "$ROOT/scripts/sss-tests.sh" -j 2 "$listed" wait_probe $busy </dev/null 2>&1)
st=$?
SSS_DIR="$T/sss" QBOOSTER_SSS_OUT="$T/out-hang" QBOOSTER_RUN_TIMEOUT=1 QBOOSTER_RUN_WALL_CAP=4 \
    timeout 600 "$ROOT/scripts/sss-tests.sh" hang_probe </dev/null >"$T/hang.txt" 2>&1
res="$T/out/results.tsv"

fail=0
check() { # NAME CONDITION-EXIT-STATUS
    if [ "$2" -eq 0 ]; then echo "ok   $1"; else echo "FAIL $1"; fail=$((fail + 1)); fi
}
status_of() { awk -F'\t' -v t="$1" '$1 == t { print $2 }' "$res" "$T/out-hang/results.tsv"; }
detail_of() { awk -F'\t' -v t="$1" '$1 == t { print $3 }' "$res" "$T/out-hang/results.tsv"; }

[ "$st" -eq 0 ]; check "exit status 0 (the listed test passes)" $?
[ "$(status_of "$listed")" = pass ]; check "listed test passes" $?
[ "$(status_of wait_probe)" = pass ]; check "waiting 2 s passes a 1 s CPU limit" $?
awk -F'\t' '$1 == "wait_probe" { exit !($5 >= 2 && $4 < 1) }' "$res"; check "wait_probe: wall time over 2 s, CPU time under 1 s" $?
if [ "$cpu_limit" = 1 ]; then
    [ "$(status_of busy_probe)" = run-fail ] && [ "$(detail_of busy_probe)" = "over the 1s CPU limit" ]
    check "busy loop fails the CPU limit" $?
else
    echo "skip busy loop fails the CPU limit (this host does not enforce ulimit -t)"
fi
[ "$(status_of hang_probe)" = run-fail ] && [ "$(detail_of hang_probe)" = "past the 4s wall-clock cap" ]
check "sleeping past the cap fails it" $?

# a per-test CPU limit replaces the default for that test (ADR-1210)
printf '$CONSOLE:ONLY\nDO\n    n# = n# + 1\nLOOP\n' >"$T/sss/tests/cpu_probe.bas"
if [ "$cpu_limit" = 1 ]; then
    printf '# test\ncpu_probe 2\n' >"$T/limits.txt"
    SSS_DIR="$T/sss" QBOOSTER_SSS_OUT="$T/out-limit" QBOOSTER_RUN_TIMEOUT=1 QBOOSTER_SSS_CPU_LIMITS="$T/limits.txt" \
        timeout 600 "$ROOT/scripts/sss-tests.sh" -j 1 cpu_probe </dev/null >/dev/null 2>&1
    awk -F'\t' '$1 == "cpu_probe" { f = 1; exit !($3 == "over the 2s CPU limit" && $4 > 2.5) } END { if (!f) exit 1 }' "$T/out-limit/results.tsv"
    check "a per-test limit sets the CPU limit and its report" $?
else
    echo "skip a per-test limit sets the CPU limit and its report (this host does not enforce ulimit -t)"
fi
printf 'cpu_probe two\n' >"$T/limits.txt"
SSS_DIR="$T/sss" QBOOSTER_SSS_OUT="$T/out-limit" QBOOSTER_SSS_CPU_LIMITS="$T/limits.txt" \
    timeout 600 "$ROOT/scripts/sss-tests.sh" cpu_probe </dev/null >/dev/null 2>&1
[ $? -eq 2 ]; check "a malformed per-test limits file is refused" $?
newly=$(printf '%s\n' "$out" | grep '^newly passing' || true)
case " $newly " in *" wait_probe "*) true ;; *) false ;; esac; check "an unlisted passing test is reported" $?
case " $newly " in *" $listed "*) false ;; *) true ;; esac; check "a listed passing test is not reported (#164)" $?

if [ "$fail" -gt 0 ]; then
    printf '%s\n' "$out" | tail -n 20
    tail -n 5 "$T/hang.txt"
    echo "sss-tests-test: $fail failed"
    exit 1
fi
echo "sss-tests-test: all passed"
