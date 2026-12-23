#!/usr/bin/env bash
# Tests of scripts/oracle-programs.sh against a stand-in program checkout:
# the ratchet (a listed entry that does not pass fails the run, an unlisted
# passing entry is reported, an entry qbooster rejects is reported and does not
# fail the run unless listed), the transcript (output, exit status, files left
# behind, arguments with spaces and empty arguments), and the read-only and pin
# checks. The expected transcripts here are fixtures of the harness, made from
# its own first run; QB semantics are not what this tests.
set -uo pipefail

ROOT=$(cd "$(dirname "$0")/.." && pwd -P)
T=$(mktemp -d)
trap 'rm -rf "$T"' EXIT

P="$T/prog"
mkdir -p "$P/sub" "$T/data/stand"
printf '$CONSOLE:ONLY\nPRINT "args:"; _COMMANDCOUNT\nFOR i = 1 TO _COMMANDCOUNT: PRINT "["; COMMAND$(i); "]": NEXT\nOPEN "made.txt" FOR OUTPUT AS #1\nPRINT #1, "hello"\nCLOSE #1\nPRINT "no newline";\nSYSTEM 3\n' >"$P/sub/good.bas"
printf '$CONSOLE:ONLY\na = 1: b = 2\n_GLRENDER _BEHIND\nPRINT a\nSYSTEM\n' >"$P/rejected.bas"
printf '$CONSOLE:ONLY\nPRINT "same"\nSYSTEM\n' >"$P/other.bas"
git -C "$P" init -q
git -C "$P" add -A
git -C "$P" -c user.name=t -c user.email=t@t commit -q -m t
printf '# test\nentry\tgood\tsub/good.bas\nrun\tgood\tone two\t\tthree\nrun\tgood\nentry\trejected\trejected.bas\nrun\trejected\nentry\tother\tother.bas\nrun\tother\n' >"$T/data/stand/runs.tsv"

h() { # PASSING-CONTENT: run the harness, output in $T/out.txt, exit status in $st
    printf '%s\n' "$1" >"$T/passing.txt"
    QBOOSTER_ORACLE_DATA="$T/data" QBOOSTER_ORACLE_PASSING="$T/passing.txt" QBOOSTER_ORACLE_OUT="$T/build" \
        QBOOSTER_ORACLE_CHECKOUT="$P" timeout 600 "$ROOT/scripts/oracle-programs.sh" </dev/null >"$T/out.txt" 2>&1
    st=$?
}
fail=0
check() { # NAME CONDITION-EXIT-STATUS
    if [ "$2" -eq 0 ]; then echo "ok   $1"; else echo "FAIL $1"; fail=$((fail + 1)); tail -n 8 "$T/out.txt"; fi
}
result() { awk -v id="stand/$1" '$1 == id { print $2 }' "$T/out.txt"; }
edit() { # SED-SCRIPT FILE (sed -i differs between GNU and BSD sed)
    sed "$1" "$2" >"$2.new" && mv "$2.new" "$2"
}

h ""
[ "$st" -eq 0 ]; check "nothing listed: exit status 0" $?
[ "$(result rejected)" = transpile-fail ]; check "a rejected entry is reported as transpile-fail" $?
[ "$(result good)" = differs ] && grep -q 'no expected transcript' "$T/out.txt"; check "an entry with no expected transcript differs" $?
tr="$T/build/qbooster/stand/good.txt"
grep -qxF '== run 1: [one two] [] [three]' "$tr" && grep -qxF '[one two]' "$tr" && grep -qxF '[]' "$tr"
check "arguments with spaces and empty arguments reach the program" $?
grep -qxF '== exit 3' "$tr" && grep -qxF '== no newline at the end' "$tr" &&
    grep -qE '^[0-9a-f]{64} [0-9]+ made\.txt$' "$tr" && ! grep -qE ' good(\.exe)?$' "$tr"
check "exit status, a missing final newline and the files left behind (not the executable)" $?

mkdir -p "$T/data/stand/expected"
head=$(git -C "$P" rev-parse HEAD)
for e in good other; do
    { echo "# commit: $head"; cat "$T/build/qbooster/stand/$e.txt"; } >"$T/data/stand/expected/$e.txt"
done
edit 's/^same$/not the same/' "$T/data/stand/expected/other.txt"

h "stand/good"
[ "$st" -eq 0 ] && [ "$(result good)" = pass ]; check "a listed entry that passes: exit status 0" $?
[ "$(result other)" = differs ] && [ -f "$T/build/qbooster/stand/other.diff" ]; check "a different transcript differs, with its diff kept" $?
h ""
grep -q '^newly passing .*stand/good' "$T/out.txt"; check "an unlisted passing entry is reported" $?
h "stand/other"
[ "$st" -eq 1 ]; check "a listed entry that differs: exit status 1" $?
h "stand/rejected"
[ "$st" -eq 1 ]; check "a listed entry qbooster rejects: exit status 1" $?

edit "s/^# commit: .*/# commit: 0000000000000000000000000000000000000000/" "$T/data/stand/expected/good.txt"
h ""
[ "$st" -eq 2 ] && grep -q 'was blessed for' "$T/out.txt"; check "transcripts blessed for another commit are refused" $?
edit "s/^# commit: .*/# commit: $head/" "$T/data/stand/expected/good.txt"

touch "$P/stray"
h ""
[ "$st" -eq 2 ] && grep -q 'has local changes' "$T/out.txt"; check "a checkout with local changes is refused" $?
rm -f "$P/stray"

if [ "$fail" -gt 0 ]; then
    echo "oracle-programs-test: $fail failed"
    exit 1
fi
echo "oracle-programs-test: all passed"
