#!/usr/bin/env bash
# Tests scripts/run-limited.sh and the hang diagnostics of scripts/conformance.sh: a command that
# outlives its limit exits 124 with the clocks and the process state saved, a command that does not
# keeps its status and its stdin, and a conformance case that hangs shows the diagnostics. In the dev
# container (scripts/dev.sh sets QBOOSTER_DEV_IMAGE), which has eu-stack (#689), both must also have
# user-space stacks; elsewhere the tool may be missing and they are not checked.
set -u
ROOT=$(cd "$(dirname "$0")/.." && pwd -P)
cd "$ROOT" || exit 2
dir=$ROOT/build/hang-diag-test
rm -rf "$dir"
mkdir -p "$dir"
name=zz_hang_diag_test
trap 'rm -f "conformance/$name.bas" "conformance/expected/$name.txt"' EXIT
fail=0

check() { # description command-status wanted-status
    if [ "$2" = "$3" ]; then
        echo "ok   $1"
    else
        echo "FAIL $1: status $2, wanted $3"
        fail=1
    fi
}
has() { # description file pattern
    if grep -q -- "$3" "$2"; then
        echo "ok   $1"
    else
        echo "FAIL $1: no '$3' in $2"
        fail=1
    fi
}
stacks() { # description file pattern: eu-stack's frames, in the dev container only
    if [ -z "${QBOOSTER_DEV_IMAGE:-}" ]; then
        echo "skip $1 (not in the dev container)"
    else
        has "$1" "$2" "$3"
        [ "$fail" = 0 ] || tail -n 45 "$2" | cut -c 1-200 | sed 's/^/    /'
    fi
}

timeout 60 scripts/run-limited.sh 1 "$dir/hang.txt" -- sleep 30 </dev/null
check "a command past its limit exits 124" $? 124
has "the diagnostics have the start clock" "$dir/hang.txt" '^clock start: wall'
has "the diagnostics have the kill clock" "$dir/hang.txt" '^clock kill: wall'
has "the diagnostics name the process" "$dir/hang.txt" 'sleep'
has "the diagnostics have a process line" "$dir/hang.txt" '^process \|^ *PID'
if [ "$(uname -s)" = Linux ]; then
    has "the diagnostics have the elapsed times" "$dir/hang.txt" '^elapsed: wall'
    has "the diagnostics have a thread line" "$dir/hang.txt" '^  thread '
fi
stacks "the diagnostics have a user-space stack" "$dir/hang.txt" '^#0 '

printf 'hello\n' | timeout 60 scripts/run-limited.sh 30 "$dir/ok.txt" -- cat >"$dir/cat.out"
check "a command in time keeps its stdin and status 0" $? 0
has "stdin reached the command" "$dir/cat.out" '^hello$'
[ ! -e "$dir/ok.txt" ] && echo "ok   no diagnostics for a command in time" || { echo "FAIL diagnostics written for a command in time"; fail=1; }

timeout 60 scripts/run-limited.sh 30 "$dir/st.txt" -- false </dev/null
check "a failing command keeps its status" $? 1

cat >"conformance/$name.bas" <<'BAS'
' Scratch case of scripts/hang-diag-test.sh: hangs until the time limit.
$CONSOLE:ONLY
PRINT "before"
SLEEP 60
SYSTEM
BAS
printf 'before\n' >"conformance/expected/$name.txt"
out=$(QBOOSTER_RUN_TIMEOUT=2 timeout 300 scripts/conformance.sh -j 1 "$name" </dev/null 2>&1)
for pat in "^FAIL $name: timed out after 2s" "^  hang diagnostics of $name" "^    clock start: wall" "^    clock kill: wall"; do
    if grep -q -- "$pat" <<<"$out"; then
        echo "ok   conformance shows '$pat'"
    else
        echo "FAIL conformance output lacks '$pat'"
        fail=1
    fi
done
[ -s "build/conformance/$name.hang" ] && echo "ok   the diagnostics are saved in build/conformance/$name.hang" || { echo "FAIL no build/conformance/$name.hang"; fail=1; }
stacks "the hung case's stack shows the program's code" "build/conformance/$name.hang" '^#[0-9]* .*qb_main'
exit $fail
