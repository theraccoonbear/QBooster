#!/usr/bin/env bash
# Tests scripts/coverage.sh in a scratch repository with a few keywords and a
# stand-in for qb64pe's source/: what the file leaves out, which case is cited,
# what --check finds, and that two branches with new cases merge (#707). CI checks
# the real docs/coverage.md in the job build-test, with qb64pe's own source/.
set -uo pipefail

ROOT=$(cd "$(dirname "$0")/.." && pwd -P)
T=$(mktemp -d)
trap 'rm -rf "$T"' EXIT
fail=0
check() { # NAME CONDITION-EXIT-STATUS
    if [ "$2" -eq 0 ]; then echo "ok   $1"; else echo "FAIL $1"; fail=1; fi
}

W=$T/repo
Q=$T/source
F=$W/docs/coverage.md
mkdir -p "$W/scripts" "$W/docs" "$W/build" "$W/conformance/failfast" "$W/conformance/pending" \
    "$W/conformance/oracle-programs/game" "$Q/subs_functions" "$Q/global"
cp "$ROOT/scripts/coverage.sh" "$ROOT/scripts/bas-tokens.awk" "$W/scripts/"
ln -s "$ROOT/build/qbooster" "$W/build/qbooster"
printf 'Version$ = "0.0"\n' >"$Q/global/version.bas"
printf 'listOfKeywords$ = "@ABS@BEEP@COMMON@PRINT@SHELL@"\n' >"$Q/subs_functions/syntax_highlighter_list.bas"
printf 'clearid\nid.n = "Abs": id.subfunc = 1\nregid\n' >"$Q/subs_functions/subs_functions.bas"
grep -E "^(ABS|BEEP|COMMON|PRINT|SHELL)$(printf '\t')" "$ROOT/scripts/coverage-probes.tsv" >"$W/scripts/coverage-probes.tsv"
printf '<a id="kw-shell"></a>\n' >"$W/docs/platforms.md"
printf '# commit: 0123456789abcdef\nABS\nCOMMON\nPRINT\n' >"$W/conformance/oracle-programs/game/keywords.txt"
printf 'x = 1\nPRINT ABS(x)\n' >"$W/conformance/first.bas"
printf 'COMMON a\n' >"$W/conformance/failfast/common.bas"

cov() { timeout 60 "$W/scripts/coverage.sh" "$@" "$Q" </dev/null >"$T/out" 2>&1; }
cites() { grep -F "| \`$1\` |" "$F" | grep -qF "[$2]("; } # KEYWORD CASE
repo() { git -C "$W" -c user.name=t -c user.email=t@example.invalid -c commit.gpgsign=false "$@" >"$T/git" 2>&1; }

# The file.
cov; check "the file is written" $?
[ "$(grep -c '^| `' "$F")" -eq 5 ]; check "each keyword has a row" $?
cites PRINT first.bas && cites ABS first.bas; check "a supported keyword cites its case" $?
grep -qF '| `ABS` | function | supported |' "$F"; check "the kind and the class of a keyword" $?
grep -q '^| `BEEP` | [a-z]* | untested |' "$F"; check "a keyword without a case is untested" $?
grep -q '^| `COMMON` .* missing | fails fast: \[failfast/common.bas\].*; rejected: ' "$F"; check "a missing keyword has its case and its message" $?
grep -qF '[platform-limited](platforms.md#kw-shell)' "$F"; check "a platform-limited keyword links to platforms.md" $?
cov --check; check "--check accepts the file just written" $?

# New cases that only use known keywords.
cp "$F" "$T/before"
printf 'PRINT ABS(1)\nPRINT ABS(2)\n' >"$W/conformance/dense.bas"
printf 'COMMON b\nCOMMON c\n' >"$W/conformance/failfast/later.bas"
printf 'COMMON d\n' >"$W/conformance/pending/common.bas"
cov --check; check "new cases do not make the file stale" $?
cov && cmp -s "$F" "$T/before"; check "new cases do not change the file" $?
cov --full; check "--full succeeds" $?
grep -qF '[dense.bas](../conformance/dense.bas) (+1) |' "$T/out"; check "--full cites the densest case and counts the others" $?
grep -qF '| **All** | **2** | **1** | **1** | **0** | **1** | **0** | **5** |' "$T/out"; check "--full has the totals" $?
grep -qF '| supported | 2 | `ABS`, `PRINT` |' "$T/out"; check "--full counts an oracle program's keywords" $?
grep -qF '| supported | `ABS`, `PRINT` |' "$F"; check "the file lists them without a count" $?
cmp -s "$F" "$T/before"; check "--full writes no file" $?
cov --recite && cites PRINT dense.bas; check "--recite chooses the densest case" $?
cp "$T/before" "$F"

# What --check must find.
stale() { # NAME TEXT: --check fails, shows TEXT and leaves the file as it is
    cp "$F" "$T/changed"
    cov --check; [ $? -eq 1 ] && grep -qF -- "$2" "$T/out" && grep -q 'coverage.md is stale' "$T/out" && cmp -s "$F" "$T/changed"
    check "--check finds $1" $?
    cp "$T/before" "$F"
}
grep -v '^| `ABS`' "$T/before" >"$F"; stale "a missing row" '+| `ABS`'
awk '{ print } /^\| `ABS`/' "$T/before" >"$F"; stale "a row that is there twice" '-| `ABS`'
sed '/^| `BEEP`/s/untested/supported/' "$T/before" >"$F"; stale "a wrong class" '+| `BEEP`'
sed '/^| `ABS`/s/function/statement/' "$T/before" >"$F"; stale "a wrong kind" '+| `ABS`'
sed '/^| `COMMON`/s/rejected: /rejected: not /' "$T/before" >"$F"; stale "a wrong message" '+| `COMMON`'
sed '/^| `COMMON`/s/ |$/ a note |/' "$T/before" >"$F"; stale "a wrong note" '+| `COMMON`'
sed '/^| `ABS`/s/first/none/g' "$T/before" >"$F"; stale "a cited case that does not exist" '-| `ABS` | function | supported | [none.bas]'
printf 'PRINT "ABS"\n' >"$W/conformance/other.bas"
sed '/^| `ABS`/s/first/other/g' "$T/before" >"$F"; stale "a cited case that does not use the keyword" '-| `ABS` | function | supported | [other.bas]'
sed '/^| `ABS`/s/ \[first[^|]*|/  |/' "$T/before" >"$F"; stale "a supported keyword without a case" '-| `ABS` | function | supported |  |'
printf 'BEEP\n' >"$W/conformance/beep.bas"
stale "a keyword that has its first case" '+| `BEEP` | '
rm "$W/conformance/beep.bas"
printf 'x = 1\n' >"$W/conformance/first.bas"
stale "a cited case that no longer uses the keyword" '+| `ABS` | function | supported | [dense.bas]'
cov && cites ABS dense.bas; check "another case is cited when the old one no longer uses the keyword" $?

# A keyword with pending cases only: the first one cited stays as well.
rm "$W"/conformance/failfast/*.bas
cov && grep -qF '| pending: [pending/common.bas](../conformance/pending/common.bas); rejected: ' "$F"
check "a missing keyword cites a pending case" $?
printf 'COMMON e\n' >"$W/conformance/pending/later.bas"
cp "$F" "$T/pending"
cov --check && cov && cmp -s "$F" "$T/pending"; check "a second pending case does not change the file" $?

# Two branches that both add cases.
git init -q "$W" 2>/dev/null
repo checkout -b base && repo add . && repo commit -m base; check "the scratch repository" $?
repo checkout -b one
printf 'PRINT ABS(1); ABS(2); ABS(3)\n' >"$W/conformance/one.bas"
printf 'BEEP\nPRINT 1\n' >"$W/conformance/one_beep.bas"
cov && repo add . && repo commit -m one
repo checkout base && repo checkout -b two
printf 'PRINT ABS(4)\nPRINT\nPRINT\n' >"$W/conformance/two.bas"
cov && repo add . && repo commit -m two
repo merge --no-edit one; check "two branches that add cases merge without a conflict" $?
[ -f "$W/conformance/one.bas" ] && [ -f "$W/conformance/two.bas" ] && cites BEEP one_beep.bas; check "the merge has both" $?
cov --check; check "the merged file is not stale" $?

[ "$fail" -eq 0 ] || { echo "last output:"; head -n 20 "$T/out"; }
exit $fail
