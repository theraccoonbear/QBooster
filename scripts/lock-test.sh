#!/usr/bin/env bash
# Tests of scripts/with-qb64pe-lock.sh using a stand-in qb64pe (no real compile):
# lock path derivation, mutual exclusion, nesting, and the mkdir fallback.
set -uo pipefail

ROOT=$(cd "$(dirname "$0")/.." && pwd -P)
HELPER="$ROOT/scripts/with-qb64pe-lock.sh"
T=$(mktemp -d)
trap 'rm -rf "$T"' EXIT
export XDG_RUNTIME_DIR="$T/run"
mkdir -p "$XDG_RUNTIME_DIR" "$T/inst1" "$T/inst2"
for d in inst1 inst2; do
    printf '#!/bin/sh\n' >"$T/$d/qb64pe"
    chmod +x "$T/$d/qb64pe"
done
ln -s "$T/inst1/qb64pe" "$T/link"
unset QBOOSTER_QB64PE_LOCK QBOOSTER_QB64PE_LOCK_HELD QBOOSTER_LOCK_FORCE_MKDIR

fail=0
check() { # NAME CONDITION-EXIT-STATUS
    if [ "$2" -eq 0 ]; then echo "ok   $1"; else echo "FAIL $1"; fail=$((fail + 1)); fi
}
path_of() { QB64PE=$1 "$HELPER" --print-path; }

p1=$(path_of "$T/inst1/qb64pe")
p1l=$(path_of "$T/link")
p2=$(path_of "$T/inst2/qb64pe")
[ "$p1" = "$p1l" ]; check "symlink to same install shares the lock path" $?
[ "$p1" != "$p2" ]; check "different installs get different lock paths" $?
case $p1 in "$XDG_RUNTIME_DIR"/*) true ;; *) false ;; esac; check "lock lives under XDG_RUNTIME_DIR" $?
[ "$(QB64PE=$T/inst1/qb64pe QBOOSTER_QB64PE_LOCK=/x/y "$HELPER" --print-path)" = /x/y ]; check "QBOOSTER_QB64PE_LOCK overrides the path" $?

# Two concurrent holders must not overlap: each appends start/end markers.
overlap_test() { # extra env assignments are passed through the environment
    local log="$T/log"
    : >"$log"
    local slow='echo start >>"$1"; sleep 1; echo end >>"$1"'
    QB64PE=$T/inst1/qb64pe timeout 30 "$HELPER" sh -c "$slow" sh "$log" </dev/null &
    local a=$!
    QB64PE=$T/link timeout 30 "$HELPER" sh -c "$slow" sh "$log" </dev/null &
    local b=$!
    wait "$a" "$b"
    [ "$(tr '\n' ' ' <"$log")" = "start end start end " ]
}
overlap_test; check "concurrent runs on one install do not overlap (flock)" $?
export QBOOSTER_LOCK_FORCE_MKDIR=1
overlap_test; check "concurrent runs on one install do not overlap (mkdir fallback)" $?
[ ! -e "$p1.d" ]; check "mkdir fallback releases the lock" $?
unset QBOOSTER_LOCK_FORCE_MKDIR

# Nested use of the helper for the same install must not deadlock.
QB64PE=$T/inst1/qb64pe timeout 10 "$HELPER" "$HELPER" echo nested </dev/null >/dev/null 2>&1
check "nested helper call does not deadlock" $?
export QBOOSTER_LOCK_FORCE_MKDIR=1
QB64PE=$T/inst1/qb64pe timeout 10 "$HELPER" "$HELPER" echo nested </dev/null >/dev/null 2>&1
check "nested helper call does not deadlock (mkdir fallback)" $?
unset QBOOSTER_LOCK_FORCE_MKDIR

# A command run under a raw flock on the derived file would block the helper; "none" skips it.
if command -v flock >/dev/null 2>&1; then
    QB64PE=$T/inst1/qb64pe timeout 10 flock "$p1" env QBOOSTER_QB64PE_LOCK=none \
        "$HELPER" echo skipped </dev/null >/dev/null 2>&1
    check "QBOOSTER_QB64PE_LOCK=none skips locking inside an outer lock" $?
fi

[ "$fail" -eq 0 ] || { echo "lock-test: $fail failed"; exit 1; }
echo "lock-test: all passed"
