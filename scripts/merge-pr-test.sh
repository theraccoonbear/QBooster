#!/usr/bin/env bash
# Tests of scripts/merge-pr.sh with a stand-in gh on PATH: argument validation
# and the precondition checks that stop before any check-wait, local build or
# merge. The stand-in refuses every gh call other than "pr view".
set -uo pipefail

ROOT=$(cd "$(dirname "$0")/.." && pwd)
SCRIPT="$ROOT/scripts/merge-pr.sh"
T=$(mktemp -d)
trap 'rm -rf "$T"' EXIT
mkdir -p "$T/bin"
cat >"$T/bin/gh" <<'STUB'
#!/bin/sh
echo "$*" >>"$STUB_LOG"
if [ "$1 $2" = "pr view" ]; then
    cat "$STUB_JSON"
    exit 0
fi
echo "stub gh: unexpected call: $*" >&2
exit 99
STUB
chmod +x "$T/bin/gh"
export PATH="$T/bin:$PATH" STUB_LOG="$T/log" STUB_JSON="$T/json"

fail=0
check() {
    if [ "$2" -eq 0 ]; then echo "ok   $1"; else echo "FAIL $1"; fail=$((fail + 1)); fi
}
status() { "$SCRIPT" "$@" </dev/null >"$T/out" 2>&1; echo $?; }
pr() { # STATE DRAFT BASE MERGEABLE
    printf '{"baseRefName":"%s","headRefName":"x","headRefOid":"abc","isDraft":%s,"mergeStateStatus":"CLEAN","mergeable":"%s","state":"%s"}\n' \
        "$3" "$2" "$4" "$1" >"$T/json"
}

: >"$T/log"
[ "$(status)" = 2 ]; check "no argument is a usage error" $?
[ "$(status 1 2)" = 2 ]; check "two arguments are a usage error" $?
[ "$(status abc)" = 2 ]; check "non-numeric argument is a usage error" $?
[ "$(status 0)" = 2 ]; check "zero is a usage error" $?
[ "$(status -5)" = 2 ]; check "negative number is a usage error" $?
[ "$(status --force 5)" = 2 ]; check "unknown option is a usage error" $?
[ ! -s "$T/log" ]; check "usage errors make no gh call" $?

pr MERGED false main MERGEABLE
[ "$(status 7)" = 1 ] && grep -q "not open" "$T/out"; check "closed PR is refused" $?
pr OPEN true main MERGEABLE
[ "$(status 7)" = 1 ] && grep -q "draft" "$T/out"; check "draft PR is refused" $?
pr OPEN false dev MERGEABLE
[ "$(status 7)" = 1 ] && grep -q "not main" "$T/out"; check "non-main base is refused" $?
pr OPEN false main CONFLICTING
[ "$(status 7)" = 1 ] && grep -q "conflicts" "$T/out"; check "conflicting PR is refused" $?
! grep -qv '^pr view' "$T/log"; check "refusals make only pr view calls" $?

[ "$fail" -eq 0 ]
