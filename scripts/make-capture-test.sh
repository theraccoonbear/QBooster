#!/usr/bin/env bash
# Tests that scripts capturing `make -s print-*` output are immune to
# `make -C <dir>`, whose sub-makes print "Entering directory" lines (#399):
# the capture form gives clean output from another directory, and no script
# calls make for a capture without --no-print-directory.
set -uo pipefail

ROOT=$(cd "$(dirname "$0")/.." && pwd -P)
T=$(mktemp -d)
trap 'rm -rf "$T"' EXIT

fail=0
check() { # NAME CONDITION-EXIT-STATUS
    if [ "$2" -eq 0 ]; then echo "ok   $1"; else echo "FAIL $1"; fail=$((fail + 1)); fi
}

# A make started as `make -C` exports MAKEFLAGS with -w to everything under it.
# Running the capture form from a make recipe reproduces what a script sees
# when the whole test run is started that way.
# The flags of the enclosing make test (--no-print-directory) are dropped so the control stays a control.
cat >"$T/Makefile" <<EOF
all:
	@\$(MAKE) -C $ROOT --no-print-directory -s print-cflags >$T/cflags.out </dev/null
	@\$(MAKE) -C $ROOT --no-print-directory -s print-target >$T/target.out </dev/null
	@\$(MAKE) -C $ROOT -s print-target >$T/plain.out </dev/null
EOF

(cd "$T" && timeout 120 env -u MAKEFLAGS -u MAKELEVEL -u MFLAGS make -s -w all >"$T/outer.out" 2>&1 </dev/null)
check "make -C from another directory succeeds" $?

! grep -q 'directory' "$T/cflags.out" "$T/target.out"; check "capture output has no directory lines" $?
[ "$(wc -l <"$T/target.out")" -eq 1 ]; check "print-target is one clean line" $?
grep -q 'directory' "$T/plain.out"; check "control: without --no-print-directory the lines appear" $?

bad=$(grep -nE '(^|[^-[:alnum:]_/.])make( +-[^ ]+)* +(-s|print-)' "$ROOT"/scripts/*.sh | grep -v 'make-capture-test.sh' | grep -v -- '--no-print-directory' | grep -vE '^[^:]+:[0-9]+:[[:space:]]*#')
[ -z "$bad" ]; check "every script make call passes --no-print-directory" $?
[ -z "$bad" ] || printf '%s\n' "$bad" | head -n 20

[ "$fail" -eq 0 ] || { echo "make-capture-test: $fail failed"; exit 1; }
echo "make-capture-test: ok"
