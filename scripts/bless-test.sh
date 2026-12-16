#!/usr/bin/env bash
# Tests of scripts/bless.sh with a stand-in qb64pe (no real compile), in a
# scratch git repository: which cases the changed-only --check selects
# (a case's .bas, nested $INCLUDEs, $EMBED files, expected file, untracked and
# committed changes, pending cases, files that select everything, a missing
# base), that --all and NAMEs bypass the selection, and that each case runs in
# a fresh directory, so a second --check sees no files from the first (#103);
# and that a window case is refused where xvfb-run is missing and otherwise runs
# under it (a stand-in xvfb-run), with the time limit inside (ADR-1041).
#
# The stand-in compiler writes an executable that, like a qb64pe-built program,
# changes to its own directory, then prints the source's "' out: " lines; it
# prints "leaked" instead if marker.txt is already there, and then creates it.
set -uo pipefail

ROOT=$(cd "$(dirname "$0")/.." && pwd)
T=$(mktemp -d)
trap 'rm -rf "$T"' EXIT
FX="$T/repo"
mkdir -p "$T/bin" "$FX/scripts" "$FX/conformance/expected" "$FX/conformance/include/sub" \
    "$FX/conformance/assets" "$FX/conformance/pending/expected" "$FX/.github/workflows"
cat >"$T/bin/qb64pe" <<'STUB'
#!/bin/sh
[ "$1" = -v ] && { echo "QB64-PE stand-in"; exit 0; }
while [ $# -gt 0 ]; do
    case $1 in
    -m) src=$2; shift ;;
    -o) exe=$2; shift ;;
    esac
    shift
done
echo "$(basename "$src" .bas)" >>"$STUB_LOG"
sed -n "s/^' out: //p" "$src" >"$exe.out"
printf '#!/bin/sh\ncd "$(dirname "$0")"\nif [ -e marker.txt ]; then echo leaked; else cat "%s"; fi\n: >marker.txt\n' "$exe.out" >"$exe"
chmod +x "$exe"
STUB
chmod +x "$T/bin/qb64pe"
export QB64PE="$T/bin/qb64pe" QBOOSTER_QB64PE_LOCK="$T/lock" STUB_LOG="$T/log"
unset QBOOSTER_QB64PE_LOCK_HELD QBOOSTER_ORACLE_BASE

cp "$ROOT/scripts/bless.sh" "$ROOT/scripts/with-qb64pe-lock.sh" "$FX/scripts/"
: >"$FX/scripts/install-qb64pe.sh"
: >"$FX/.github/workflows/oracle.yml"
echo build/ >"$FX/.gitignore"
mkcase() { # PATH-WITHOUT-.bas LINE...: a case printing its name, plus extra lines
    local p=$1 name
    shift
    name=$(basename "$p")
    { printf "' out: %s\n" "$name"; printf '%s\n' "$@"; } >"$FX/conformance/$p.bas"
}
mkcase plain
mkcase incl "'\$INCLUDE:'include/top.bi'"
printf "REM \$include: 'sub/leaf.bi'\n" >"$FX/conformance/include/top.bi"
echo "' leaf" >"$FX/conformance/include/sub/leaf.bi"
mkcase emb "\$EMBED:'  ./assets/e.dat  ':'E'"
echo data >"$FX/conformance/assets/e.dat"
mkcase other
mkcase pending/pend
for n in plain incl emb other; do echo "$n" >"$FX/conformance/expected/$n.txt"; done
echo pend >"$FX/conformance/pending/expected/pend.txt"

g() { git -C "$FX" "$@" </dev/null >/dev/null 2>&1; }
g init -q
g -c user.name=t -c user.email=t@t commit -q --allow-empty -m init
g add .gitignore scripts conformance .github
g -c user.name=t -c user.email=t@t commit -q -m fixture
g update-ref refs/remotes/origin/main HEAD
g checkout -q -b topic

fail=0
check() {
    if [ "$2" -eq 0 ]; then echo "ok   $1"; else echo "FAIL $1"; fail=$((fail + 1)); fi
}
# run ARGS...: run bless.sh in the fixture; sets rc, out (its output) and
# compiled (the cases the stand-in compiled, sorted, space-separated).
run() {
    : >"$STUB_LOG"
    out=$(timeout 60 "$FX/scripts/bless.sh" "$@" </dev/null 2>&1)
    rc=$?
    compiled=$(sort "$STUB_LOG" | tr '\n' ' ')
}
reset() {
    g checkout -q -- .
    g clean -fdq
}
expect() { # NAME WANTED-COMPILED [WANTED-RC]
    [ "$compiled" = "$2" ] && [ "$rc" -eq "${3:-0}" ]
    local s=$?
    check "$1" $s
    [ $s -eq 0 ] || printf '  compiled [%s] exit %s; output:\n%s\n' "$compiled" "$rc" "$out"
}

run --check
expect "no changes: nothing selected" ""
echo "$out" | grep -q '0 of 5 case(s) selected'; check "no changes: selection summary printed" $?

echo "' x" >>"$FX/conformance/plain.bas"
run --check
expect "changed .bas selects only that case" "plain "
echo "$out" | grep -qx 'select plain: changed conformance/plain.bas'; check "selection reason names the file" $?
reset

echo "' x" >>"$FX/conformance/include/sub/leaf.bi"
run --check
expect "nested include (relative to the including file) selects its case" "incl "
reset

echo more >>"$FX/conformance/assets/e.dat"
run --check
expect "\$EMBED file selects its case" "emb "
reset

echo wrong >"$FX/conformance/expected/other.txt"
run --check
expect "changed expected file selects its case (and the diff fails)" "other " 1
reset

mkcase fresh
echo fresh >"$FX/conformance/expected/fresh.txt"
run --check
expect "untracked new case is selected" "fresh "
reset

echo "' x" >>"$FX/conformance/pending/pend.bas"
run --check
expect "changed pending case is selected by --check" "pend "
run --check --pending
expect "changed pending case is selected by --check --pending" "pend "
reset

echo "# v2" >>"$FX/scripts/install-qb64pe.sh"
run --check
expect "install script change selects every case" "emb incl other pend plain "
echo "$out" | grep -q 'checking every case: scripts/install-qb64pe.sh changed'; check "all-cases reason printed" $?
reset

echo "# v2" >>"$FX/.github/workflows/oracle.yml"
run --check
expect "oracle workflow (qb64pe version) change selects every case" "emb incl other pend plain "
reset

run --check --all
expect "--all checks every case" "emb incl other pend plain "

run --check other
expect "NAMEs bypass the selection" "other "

QBOOSTER_ORACLE_BASE=refs/remotes/origin/nonexistent run --check
expect "missing base checks every case" "emb incl other pend plain "
echo "$out" | grep -q 'checking every case: no merge base'; check "missing base is reported" $?

echo "' x" >>"$FX/conformance/other.bas"
g add conformance/other.bas
g -c user.name=t -c user.email=t@t commit -q -m change
g update-ref refs/remotes/origin/main HEAD~1
run --check
expect "committed change on the branch is selected" "other "

run --check plain
run --check plain
expect "second --check of a case sees a fresh directory (#103)" "plain "
echo "$out" | grep -qx 'same plain'; check "second --check reports same" $?

run --all
[ "$rc" -eq 2 ]; check "--all without --check is a usage error" $?

# Window cases (docs/adr/1041-*.md): run under xvfb-run, refused without it.
cat >"$T/bin/xvfb-run" <<'STUB'
#!/bin/sh
echo "$*" >>"$XVFB_LOG"
while [ $# -gt 0 ]; do
    case $1 in
    -a) ;;
    -s) shift ;;
    *) break ;;
    esac
    shift
done
exec "$@"
STUB
chmod +x "$T/bin/xvfb-run"
export XVFB_LOG="$T/xvfb.log"
mkcase win "' window"
echo win >"$FX/conformance/expected/win.txt"

: >"$XVFB_LOG"
QBOOSTER_XVFB_RUN="$T/bin/no-xvfb-run" run --check win plain
expect "window case without xvfb-run is refused before any compile" "" 2
echo "$out" | grep -q 'need xvfb-run'; check "refusal names xvfb-run" $?
echo "$out" | grep -qx 'bless: run them in the dev container, which has it: scripts/dev.sh scripts/bless.sh --check win plain'
check "refusal names the dev container command" $?

QBOOSTER_XVFB_RUN="$T/bin/xvfb-run" run --check win plain
expect "window case runs with xvfb-run" "plain win "
echo "$out" | grep -qx 'same win'; check "window case checks same" $?
grep -q -- '^-a -s -screen 0 1280x1024x24 timeout 10 .*/win$' "$XVFB_LOG"; check "only the window case runs under xvfb-run, with the time limit inside" $?
[ "$(wc -l <"$XVFB_LOG")" -eq 1 ]; check "plain case does not use xvfb-run" $?

echo "bless-test: $fail failed"
[ "$fail" -eq 0 ]
