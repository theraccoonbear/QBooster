#!/usr/bin/env bash
# Tests scripts/conformance.sh: a case that fails on its exit status is followed by its stderr,
# and a passing case prints nothing extra. Also that a case cannot leave out the headless backend
# on x86-64 Linux, where every case must run. The second scratch case is also the test of an error in the
# selector of ON ... GOTO with no handler, which qb64pe reports at the label's line; bless.sh cannot
# bless it, because qb64pe then asks "Continue?".
set -u
ROOT=$(cd "$(dirname "$0")/.." && pwd -P)
cd "$ROOT" || exit 2
name=zz_fail_stderr_test
trap 'rm -f "conformance/$name.bas" "conformance/expected/$name.txt"' EXIT
cat >"conformance/$name.bas" <<'BAS'
' Scratch case of scripts/fail-stderr-test.sh: exits 1 with a message on stderr.
$CONSOLE:ONLY
$ASSERTS
PRINT "before"
_ASSERT 0
SYSTEM
BAS
printf 'before\n' >"conformance/expected/$name.txt"
out=$(timeout 300 scripts/conformance.sh -j 1 "$name" </dev/null 2>&1)
fail=0
check() { # description pattern
    if grep -q -- "$2" <<<"$out"; then
        echo "ok   $1"
    else
        echo "FAIL $1"
        fail=1
    fi
}
check "exit status failure is reported" "^FAIL $name: exit status 1, expected 0"
check "stderr follows the failure" "^  stderr of $name"
check "stderr text is shown" "^    .*_ASSERT"
cat >"conformance/$name.bas" <<'BAS'
$CONSOLE:ONLY
DIM e(9)
PRINT "before"
ON e(99) + 1 GOTO past
PRINT "not reached"
past:
PRINT "past"
SYSTEM
BAS
out=$(timeout 300 scripts/conformance.sh -j 1 "$name" </dev/null 2>&1)
check "an unhandled error in the selector of ON GOTO: its number" "^    Unhandled Error #9"
check "an unhandled error in the selector of ON GOTO: the label's line" "^    Line: 6 (in main module)"
timeout 300 scripts/conformance.sh -j 1 assert_fail </dev/null 2>&1 | grep -q "stderr of" && {
    echo "FAIL a passing case printed stderr"
    fail=1
} || echo "ok   a passing case prints no stderr"
cat >"conformance/$name.bas" <<'BAS'
' Scratch case of scripts/fail-stderr-test.sh: names the headless backend.
' not-backend: headless
$CONSOLE:ONLY
PRINT "before"
SYSTEM
BAS
# no build but the headless one leaves it out, and only the reference host refuses it
if [ "$(make --no-print-directory -s print-backend)" != headless ]; then
    want="^pass $name"
elif [ "$(make --no-print-directory -s print-target)-$(uname -s)-$(uname -m)" = native-Linux-x86_64 ]; then
    want="^FAIL $name: not-backend: headless"
else
    want="^skip $name (not on the headless backend)"
fi
out=$(timeout 300 scripts/conformance.sh -j 1 "$name" </dev/null 2>&1)
check "a case that leaves out the headless backend" "$want"
exit $fail
