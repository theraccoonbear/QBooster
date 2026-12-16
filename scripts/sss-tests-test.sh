#!/usr/bin/env bash
# Tests of scripts/sss-tests.sh against a stand-in SSS checkout of four small
# programs: the run limit counts CPU time, not time spent waiting; a program
# over the CPU limit or past the wall-clock cap fails; a test listed in
# conformance/sss-passing.txt is never reported as newly passing (#164).
set -uo pipefail

ROOT=$(cd "$(dirname "$0")/.." && pwd)
T=$(mktemp -d)
trap 'rm -rf "$T"' EXIT
mkdir -p "$T/sss/tests"
listed=$(grep -v -e '^[[:space:]]*#' -e '^[[:space:]]*$' "$ROOT/conformance/sss-passing.txt" | head -n 1 | tr -d '\r')

printf '$CONSOLE:ONLY\nPRINT "ok"\nSYSTEM\n' >"$T/sss/tests/$listed.bas"
# waits 2 s, past the 1 s CPU limit in wall-clock time only
printf '$CONSOLE:ONLY\n_DELAY 2\nPRINT "waited"\nSYSTEM\n' >"$T/sss/tests/wait_probe.bas"
# busy until 4 s of TIMER have passed: over the CPU limit
printf '$CONSOLE:ONLY\nt# = TIMER\nDO\n    n& = n& + 1\nLOOP UNTIL TIMER - t# > 4\nSYSTEM\n' >"$T/sss/tests/busy_probe.bas"
# sleeps past the wall-clock cap
printf '$CONSOLE:ONLY\n_DELAY 30\nSYSTEM\n' >"$T/sss/tests/hang_probe.bas"
printf '%s\n' "$listed" wait_probe busy_probe hang_probe >"$T/sss/tests/list.txt"

out=$(SSS_DIR="$T/sss" QBOOSTER_SSS_OUT="$T/out" QBOOSTER_RUN_TIMEOUT=1 QBOOSTER_RUN_WALL_CAP=4 \
    timeout 600 "$ROOT/scripts/sss-tests.sh" -j 2 "$listed" wait_probe busy_probe hang_probe </dev/null 2>&1)
st=$?
res="$T/out/results.tsv"

fail=0
check() { # NAME CONDITION-EXIT-STATUS
    if [ "$2" -eq 0 ]; then echo "ok   $1"; else echo "FAIL $1"; fail=$((fail + 1)); fi
}
status_of() { awk -F'\t' -v t="$1" '$1 == t { print $2 }' "$res"; }
detail_of() { awk -F'\t' -v t="$1" '$1 == t { print $3 }' "$res"; }

[ "$st" -eq 0 ]; check "exit status 0 (the listed test passes)" $?
[ "$(status_of "$listed")" = pass ]; check "listed test passes" $?
[ "$(status_of wait_probe)" = pass ]; check "waiting 2 s passes a 1 s CPU limit" $?
awk -F'\t' '$1 == "wait_probe" { exit !($5 >= 2 && $4 < 1) }' "$res"; check "wait_probe: wall time over 2 s, CPU time under 1 s" $?
[ "$(status_of busy_probe)" = run-fail ] && [ "$(detail_of busy_probe)" = "over the 1s CPU limit" ]
check "busy loop fails the CPU limit" $?
[ "$(status_of hang_probe)" = run-fail ] && [ "$(detail_of hang_probe)" = "past the 4s wall-clock cap" ]
check "sleeping past the cap fails it" $?
newly=$(printf '%s\n' "$out" | grep '^newly passing' || true)
case " $newly " in *" wait_probe "*) true ;; *) false ;; esac; check "an unlisted passing test is reported" $?
case " $newly " in *" $listed "*) false ;; *) true ;; esac; check "a listed passing test is not reported (#164)" $?

if [ "$fail" -gt 0 ]; then
    printf '%s\n' "$out" | tail -n 20
    echo "sss-tests-test: $fail failed"
    exit 1
fi
echo "sss-tests-test: all passed"
