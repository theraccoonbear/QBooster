#!/usr/bin/env bash
# Tests scripts/timed.sh: the line it prints, the exit status it keeps (pass and
# fail), the phase list of --total, and the load and swap suffix.
set -uo pipefail

ROOT=$(cd "$(dirname "$0")/.." && pwd -P)
TIMED=$ROOT/scripts/timed.sh
unset QBOOSTER_TIMED_PHASES # run inside make test, the outer suite's phase list is not ours to extend
fail=0
check() { # NAME CONDITION-EXIT-STATUS
    if [ "$2" -eq 0 ]; then echo "ok   $1"; else echo "FAIL $1"; fail=$((fail + 1)); fi
}

out=$("$TIMED" step true </dev/null)
st=$?
[ "$st" -eq 0 ] && [[ "$out" =~ ^step:\ [0-9]+\ s$ ]]; check "success keeps status 0 and prints the line" $?

out=$("$TIMED" step bash -c 'echo body; exit 7' </dev/null)
st=$?
[ "$st" -eq 7 ] && [[ "$out" == body$'\n'step:\ *\ s ]]; check "failure keeps its status and still prints the line" $?

"$TIMED" step </dev/null >/dev/null 2>&1
[ $? -eq 2 ]; check "missing command is a usage error" $?

out=$("$TIMED" --total suite bash -c "$TIMED a true; $TIMED b true" </dev/null)
st=$?
[ "$st" -eq 0 ] && [[ "$out" =~ ^a:\ [0-9]+\ s$'\n'b:\ [0-9]+\ s$'\n'suite:\ [0-9]+\ s\ \(a\ [0-9]+\ s,\ b\ [0-9]+\ s\) ]]; check "--total lists the phases of nested calls" $?

out=$("$TIMED" --total suite bash -c "$TIMED a bash -c 'exit 3'" </dev/null)
st=$?
[ "$st" -eq 3 ] && [[ "$out" == *"suite: "*" s (a "*" s)"* ]]; check "--total prints and keeps the status when a phase fails" $?

out=$("$TIMED" --total suite true </dev/null)
if [ -r /proc/loadavg ] && [ -r /proc/meminfo ]; then
    [[ "$out" =~ ^suite:\ [0-9]+\ s,\ load\ [0-9.]+,\ swap\ [0-9]+\ MB$ ]]; check "--total ends with load average and swap" $?
else
    [[ "$out" =~ ^suite:\ [0-9]+\ s ]]; check "--total prints without /proc" $?
fi

[ "$fail" -eq 0 ] || { echo "$fail check(s) failed"; exit 1; }
echo "timed-test: all passed"
