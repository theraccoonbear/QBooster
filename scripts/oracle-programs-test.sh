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
printf '$CONSOLE:ONLY\nPRINT "clock"\nSYSTEM\n' >"$P/inst.bas"
git -C "$P" init -q
git -C "$P" add -A
git -C "$P" -c user.name=t -c user.email=t@t commit -q -m t
printf '# test\nentry\tgood\tsub/good.bas\nrun\tgood\tone two\t\tthree\nrun\tgood\nentry\trejected\trejected.bas\nrun\trejected\nentry\tother\tother.bas\nrun\tother\n' >"$T/data/stand/runs.tsv"
# an instrumented entry (ADR-1629): a sed script, a keys file and a stand-in helper
printf 'entry\tinst\tinst.bas\tinst.sed\tk.txt\nrun\tinst\nentry\tnosed\tinst.bas\tnothing.sed\tk.txt\nrun\tnosed\n' >>"$T/data/stand/runs.tsv"
printf 's/^PRINT "clock"$/PRINT "fixed": QBInit/\n' >"$T/data/stand/inst.sed"
printf 's/^NOT PRESENT$/x/\n' >"$T/data/stand/nothing.sed"
printf 'hello\n' >"$T/data/stand/k.txt"
printf 'SUB QBInit\n    OPEN "keys.txt" FOR INPUT AS #9\n    LINE INPUT #9, k$\n    CLOSE #9\n    PRINT "keys:"; k$\nEND SUB\n' >"$T/data/frames-helper.bas"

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

tri="$T/build/qbooster/stand/inst.txt"
grep -qxF 'fixed' "$tri" && grep -qxF 'keys:hello' "$tri" && grep -qE '^[0-9a-f]{64} [0-9]+ keys\.txt$' "$tri"
check "an instrumented entry runs the sed-edited copy with the helper and its keys file" $?
[ "$(result nosed)" = transpile-fail ] && grep -q 'changed nothing' "$T/out.txt"
check "an instrumentation script that changes nothing fails the entry" $?
[ -z "$(git -C "$P" status --porcelain --untracked-files=all)" ]; check "the checkout is untouched by an instrumented build" $?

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

# a program that lives in this repository (ADR-1639): built unmodified from a copy, its pin a hash of its
# files, the files named by the entry's keys field copied next to the executable
I="$T/inrepo-src"
mkdir -p "$I" "$T/idata/inrepo"
printf '$CONSOLE:ONLY\nOPEN COMMAND$(1) FOR INPUT AS #1\nLINE INPUT #1, a$\nPRINT "read:"; a$\nSYSTEM\n' >"$I/p.bas"
printf 'source\tin-repo\t%s\nentry\tmain\tp.bas\t\t*.keys.txt\nrun\tmain\tone.keys.txt\n' "$I" >"$T/idata/inrepo/runs.tsv"
printf 'hello\n' >"$T/idata/inrepo/one.keys.txt"
hi() { # PASSING-CONTENT
    printf '%s\n' "$1" >"$T/passing.txt"
    QBOOSTER_ORACLE_DATA="$T/idata" QBOOSTER_ORACLE_PASSING="$T/passing.txt" QBOOSTER_ORACLE_OUT="$T/ibuild" \
        timeout 600 "$ROOT/scripts/oracle-programs.sh" inrepo </dev/null >"$T/out.txt" 2>&1
    st=$?
}
hi ""
tri="$T/ibuild/qbooster/inrepo/main.txt"
awk '$1 == "inrepo/main" { print $2 }' "$T/out.txt" | grep -qx differs &&
    grep -qxF 'read:hello' "$tri" && grep -qE '^[0-9a-f]{64} [0-9]+ one\.keys\.txt$' "$tri"
check "an in-repo program is built from a copy and runs with its keys file beside it" $?
[ -z "$(find "$I" -type f ! -name p.bas)" ]; check "the in-repo source tree is untouched" $?
mkdir -p "$T/idata/inrepo/expected"
cp "$tri" "$T/inrepo-transcript.txt"
{ echo "# commit: stale"; cat "$T/inrepo-transcript.txt"; } >"$T/idata/inrepo/expected/main.txt"
hi ""
[ "$st" -eq 2 ] && grep -q 'blessed for inrepo stale' "$T/out.txt"; check "an in-repo program's transcripts blessed for another pin are refused" $?
pin=$(sed -n 's/.*the pin is \(in-repo sha256:[0-9a-f]*\):.*/\1/p' "$T/out.txt")
[ -n "$pin" ]; check "the refusal names the in-repo pin" $?
{ echo "# commit: $pin"; cat "$T/inrepo-transcript.txt"; } >"$T/idata/inrepo/expected/main.txt"
hi "inrepo/main"
[ "$st" -eq 0 ] && awk '$1 == "inrepo/main" { print $2 }' "$T/out.txt" | grep -qx pass; check "an in-repo entry passes against transcripts blessed for its pin" $?
printf "' changed\n" >>"$I/p.bas"
hi ""
[ "$st" -eq 2 ] && grep -q 'blessed for inrepo in-repo sha256' "$T/out.txt"; check "changing the in-repo source needs a re-bless" $?

# the screen hashes of an instrumented entry (ADR-1839), with the real frames helper. DRAW and COLOUR are
# the polls before which one pixel, or one palette colour the screen does not use, is changed; at the
# next poll it is as before, so the pictures (every 4th poll) do not show it
G="$T/draw"
mkdir -p "$G" "$T/gdata/draw"
{
    printf 'RANDOMIZE TIMER\nSCREEN 13\nd = VAL(COMMAND$(1)): c = VAL(COMMAND$(2))\nDO\np = p + 1\nLINE (p, 5)-(p + 9, 9), 4, BF\n'
    printf 'PSET (319, 199), -(p = d)\n_PALETTECOLOR 77, _RGB32(9, 9, 9 + (p = c))\nk$ = INKEY$\nLOOP\n'
} >"$G/draw.bas"
git -C "$G" init -q
git -C "$G" add draw.bas
git -C "$G" -c user.name=t -c user.email=t@t commit -q -m t
cp "$ROOT/conformance/oracle-programs/frames-helper.bas" "$T/gdata/"
cp "$ROOT/conformance/oracle-programs/qtrek/instrument.sed" "$T/gdata/draw/"
printf 'max 9\nevery 4\n' >"$T/gdata/draw/draw.keys.txt"
hg() { # DRAW COLOUR PASSING-CONTENT
    printf 'entry\tdraw\tdraw.bas\tinstrument.sed\tdraw.keys.txt\nrun\tdraw\t%s\t%s\n' "$1" "$2" >"$T/gdata/draw/runs.tsv"
    # the arguments are in the transcript, and are not what is tested
    [ ! -f "$gexp/draw.txt" ] || edit "s/^== run 1:.*/== run 1: [$1] [$2]/" "$gexp/draw.txt"
    printf '%s\n' "$3" >"$T/passing.txt"
    QBOOSTER_ORACLE_DATA="$T/gdata" QBOOSTER_ORACLE_PASSING="$T/passing.txt" QBOOSTER_ORACLE_OUT="$T/gbuild" \
        QBOOSTER_ORACLE_CHECKOUT="$G" timeout 600 "$ROOT/scripts/oracle-programs.sh" draw </dev/null >"$T/out.txt" 2>&1
    st=$?
}
gexp="$T/gdata/draw/expected"
ghash="$T/gbuild/qbooster/draw/draw/poll-hashes.txt"
gresult() { awk '$1 == "draw/draw" { print $2 }' "$T/out.txt"; }
hg 0 0 ""
[ "$(tr -d '\r' <"$ghash" | grep -cE '^[1-9] [0-9A-F]+$')" -eq 9 ] && [ "$(wc -l <"$ghash")" -eq 9 ] && ! grep -q 'poll-hashes' "$T/gbuild/qbooster/draw/draw.txt"
check "a hash of the screen at every key poll, kept out of the transcript" $?
mkdir -p "$gexp"
head=$(git -C "$G" rev-parse HEAD)
{ echo "# commit: $head"; cat "$T/gbuild/qbooster/draw/draw.txt"; } >"$gexp/draw.txt"
hg 0 0 ""
[ "$(gresult)" = differs ] && grep -q 'no expected screen hashes' "$T/out.txt"; check "screen hashes with no expected ones differ" $?
{ echo "# commit: $head"; tr -d '\r' <"$ghash"; } >"$gexp/draw.hashes.txt"
hg 0 0 "draw/draw"
[ "$st" -eq 0 ] && [ "$(gresult)" = pass ]; check "the same screens at every poll pass" $?
hg 6 0 "draw/draw"
[ "$st" -eq 1 ] && grep -q 'differs  *the screen at key poll 6 differs, the first of 1 in 9 polls$' "$T/out.txt"
check "one pixel in one poll fails the entry and names the poll" $?
hg 0 6 "draw/draw"
[ "$st" -eq 1 ] && grep -q 'differs  *the screen at key poll 6 differs, the first of 1 in 9 polls$' "$T/out.txt"
check "one palette colour in one poll fails the entry and names the poll" $?
echo "10 0" >>"$gexp/draw.hashes.txt"
hg 0 0 "draw/draw"
[ "$st" -eq 1 ] && grep -q '9 key polls instead of 10$' "$T/out.txt"; check "a missing poll fails the entry" $?

if [ "$fail" -gt 0 ]; then
    echo "oracle-programs-test: $fail failed"
    exit 1
fi
echo "oracle-programs-test: all passed"
