#!/usr/bin/env bash
# Tests scripts/case-stdin.sh: the bytes a conformance case gets as stdin.
set -u
ROOT=$(cd "$(dirname "$0")/.." && pwd -P)
dir=$ROOT/build/case-stdin-test
rm -rf "$dir"
mkdir -p "$dir"
fail=0

check() { # name expected-hex expected-status case-text
    printf '%s' "$4" >"$dir/case.bas"
    "$ROOT/scripts/case-stdin.sh" "$dir/case.bas" >"$dir/out.bin"
    st=$?
    got=$(od -An -tx1 -v "$dir/out.bin" | tr -d ' \n')
    if [ "$got" != "$2" ] || [ "$st" != "$3" ]; then
        echo "FAIL $1: got '$got' status $st, want '$2' status $3"
        fail=1
    else
        echo "ok   $1"
    fi
}

check "no stdin lines" "" 1 $'$CONSOLE:ONLY\nPRINT 1\n'
check "text lines (bytes)" "61620a0a630a" 0 $'\'< ab\n\'<\n\'< c\nPRINT 1\n'
check "hex bytes, no newline" "01ff2000" 0 $'\'<x 01 FF 20 00\n'
check "mixed, in order" "610a0d62" 0 $'\'< a\n\'<x 0d 62\n'
check "a comment that only starts like it" "" 1 $'\'<a\n\'>x 61\n\' < b\n'
check "CR LF source" "610a" 0 $'\'< a\r\n'

printf "'<x zz\n" >"$dir/bad.bas"
if "$ROOT/scripts/case-stdin.sh" "$dir/bad.bas" >/dev/null 2>&1; then
    echo "FAIL bad hex byte accepted"
    fail=1
else
    echo "ok   bad hex byte refused"
fi
exit $fail
