#!/usr/bin/env bash
# Tests that each statement with an emit hook of its own (the StmtDef tables of
# compiler/src/bi_*.c) stands in a conformance case of the order in which its
# operands are evaluated: a line of stmt_order_*.bas or elem_ref_*.bas in which
# the statement has two operands that call a FUNCTION or INPUT$. CI runs those
# cases with gcc and, in the wasm jobs, with clang, which evaluates the arguments
# of a C call in the opposite order (docs/adr/1825-*.md).
set -uo pipefail

ROOT=$(cd "$(dirname "$0")/.." && pwd -P)
# no operand, one, or a list of which each has a C statement of its own
SINGLE=" DATA RESTORE _PRINTMODE _CONSOLE _CONSOLECURSOR _CONTROLCHR _FULLSCREEN _RESIZE _ACCEPTFILEDROP RANDOMIZE _MEMFREE "

keywords() { # FILE...: "KW" or "KW KW2" of each entry with an emit hook
    awk '/^const StmtDef /{p = 1; next} /^};/{p = 0} p && !/NULL},?$/ && match($0, /\{"[^"]*", *("[^"]*"|NULL)/) {
        s = substr($0, RSTART + 2, RLENGTH - 2); gsub(/"|, *NULL/, "", s); gsub(/, */, " ", s); print s }' "$@"
}

missing() { # CASES-FILE, keywords on stdin: those with no line of two operands
    while IFS= read -r kw; do
        case "$SINGLE" in *" $kw "*) continue ;; esac
        k=${kw//$/\\$}
        grep -E "(^|: )$k[ (].*([a-z][$]?[(][^)]|INPUT[$][(]).*([a-z][$]?[(][^)]|INPUT[$][(])" "$1" >/dev/null || echo "$kw"
    done
}

T=$(mktemp -d)
trap 'rm -rf "$T"' EXIT
fail=0
check() { # NAME CONDITION-EXIT-STATUS
    if [ "$2" -eq 0 ]; then echo "ok   $1"; else echo "FAIL $1"; fail=1; fi
}

cat "$ROOT"/conformance/stmt_order_*.bas "$ROOT"/conformance/elem_ref_*.bas >"$T/cases"
keywords "$ROOT"/compiler/src/bi_*.c >"$T/all"
[ "$(wc -l <"$T/all")" -ge 50 ]; check "the tables are read ($(wc -l <"$T/all" | tr -d ' ') statements with a hook)" $?
out=$(missing "$T/cases" <"$T/all")
[ -z "$out" ]; check "each of them has a case of its operands' order" $?
[ -z "$out" ] || echo "$out" | sed 's/^/     no line in stmt_order_*.bas or elem_ref_*.bas: /'

printf 'const StmtDef x_stmts[] = {\n    {"MADEUP", NULL, NULL, NULL, p, s, emit_madeup},\n    {"PLAIN", NULL, "plain", "LL", NULL, NULL, NULL},\n    {"TWO", "WORDS", NULL, NULL, p, s, emit_two},\n};\n' >"$T/x.c"
printf 'TWO WORDS t(1), t(2): l "two"\nMADEUP t(1), 2: l "one operand"\n' >"$T/x.bas"
[ "$(keywords "$T/x.c" | missing "$T/x.bas")" = MADEUP ]; check "a statement whose line has one such operand is reported" $?
exit $fail
