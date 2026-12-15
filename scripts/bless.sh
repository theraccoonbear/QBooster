#!/usr/bin/env bash
# Regenerate conformance/expected/NAME.txt from qb64pe.
#
# For each conformance/NAME.bas (or only the NAMEs given as arguments):
# compile it with qb64pe, run it in an empty directory (build/bless/run/NAME,
# so file I/O cases use relative paths) with stdin from /dev/null under a time
# limit, and save its stdout. This is the only way expected output is made;
# never edit conformance/expected/ by hand.
#
# With --pending, work on conformance/pending/NAME.bas instead, writing
# conformance/pending/expected/NAME.txt: cases the runtime is tested against
# (scripts/rt-test.sh) before qbooster can compile them. With no NAMEs,
# --pending covers every pending case.
#
# With --check as an argument, nothing is written to conformance/expected/:
# each case is re-run and compared with the committed file, and the exit status
# is non-zero if any differ (used by the oracle workflow). --check with no
# NAMEs and no --pending covers conformance/ and conformance/pending/.
#
# A case whose second line is "' fatal: MESSAGE" ends in a critical runtime
# error (300 to 315, which ON ERROR cannot trap): qb64pe's console build waits
# for a key after printing "Runtime error:" and the message, so the run is cut
# at QBOOSTER_FATAL_TIMEOUT. The case is accepted when stderr ends with MESSAGE
# (where qb64pe prints it); the stdout before the first blank line is the
# expected output, so a fatal case prints no blank line.
#
# Environment:
#   QB64PE               qb64pe binary (default: qb64pe on PATH)
#   QBOOSTER_COMPILE_TIMEOUT  seconds per qb64pe compile (default 300)
#   QBOOSTER_RUN_TIMEOUT      seconds per program run (default 10)
#   QBOOSTER_FATAL_TIMEOUT    seconds per run of a fatal case (default 3)
#
# qb64pe compiles inside its own install directory, so two compiles on one
# install must not overlap, from any worktree or checkout. Each compile runs
# under scripts/with-qb64pe-lock.sh, whose lock is keyed on the resolved qb64pe
# install (see that script for QBOOSTER_QB64PE_LOCK, nesting and how outside
# callers share or skip the lock). Other tools that drive the same install
# should use that helper too.
set -euo pipefail

CHECK=0
PENDING=0
while [ $# -gt 0 ]; do
    case "$1" in
    --check) CHECK=1 ;;
    --pending) PENDING=1 ;;
    *) break ;;
    esac
    shift
done

ROOT=$(cd "$(dirname "$0")/.." && pwd)
QB64PE=${QB64PE:-$(command -v qb64pe || true)}
COMPILE_TIMEOUT=${QBOOSTER_COMPILE_TIMEOUT:-300}
RUN_TIMEOUT=${QBOOSTER_RUN_TIMEOUT:-10}
FATAL_TIMEOUT=${QBOOSTER_FATAL_TIMEOUT:-3}
MAX_OUTPUT=1048576
OUT="$ROOT/build/bless"
[ "$CHECK" -eq 1 ] && OUT="$ROOT/build/bless-check"

if [ -z "$QB64PE" ] || [ ! -x "$QB64PE" ]; then
    echo "bless: qb64pe not found; set QB64PE=/path/to/qb64pe" >&2
    exit 2
fi
mkdir -p "$OUT"
echo "bless: using $QB64PE ($(timeout 20 "$QB64PE" -v </dev/null 2>&1 | grep -m1 -i 'qb64' || echo 'version unknown'))"

# Each entry is "DIR:NAME" where DIR is "." (conformance/) or "pending".
entries=()
if [ $# -gt 0 ]; then
    for n in "$@"; do
        if [ "$PENDING" -eq 1 ]; then entries+=("pending:$n"); else entries+=(".:$n"); fi
    done
else
    if [ "$PENDING" -eq 0 ]; then
        for f in "$ROOT"/conformance/*.bas; do
            entries+=(".:$(basename "$f" .bas)")
        done
    fi
    if [ "$PENDING" -eq 1 ] || [ "$CHECK" -eq 1 ]; then
        for f in "$ROOT"/conformance/pending/*.bas; do
            [ -f "$f" ] && entries+=("pending:$(basename "$f" .bas)")
        done
    fi
fi

failed=0
for entry in "${entries[@]}"; do
    dir=${entry%%:*}
    name=${entry#*:}
    if [ "$dir" = "pending" ]; then
        src="$ROOT/conformance/pending/$name.bas"
        EXPECTED="$ROOT/conformance/pending/expected"
        label="pending/$name"
    else
        src="$ROOT/conformance/$name.bas"
        EXPECTED="$ROOT/conformance/expected"
        label="$name"
    fi
    [ "$CHECK" -eq 1 ] || mkdir -p "$EXPECTED"
    tag=${label//\//_}
    exe="$OUT/$tag"
    if [ ! -f "$src" ]; then
        echo "FAIL $label: no such file $src"
        failed=$((failed + 1))
        continue
    fi
    rm -f "$exe"
    if ! QB64PE="$QB64PE" "$ROOT/scripts/with-qb64pe-lock.sh" timeout "$COMPILE_TIMEOUT" \
        "$QB64PE" -x -q -m "$src" -o "$exe" </dev/null >"$OUT/$tag.compile.log" 2>&1 || [ ! -x "$exe" ]; then
        echo "FAIL $label: qb64pe compile failed (log: build/bless/$tag.compile.log)"
        tail -n 5 "$OUT/$tag.compile.log"
        failed=$((failed + 1))
        continue
    fi
    set +e
    rm -rf "$OUT/run/$tag" && mkdir -p "$OUT/run/$tag"
    fatal=$(sed -n "2s/^' fatal: //p" "$src")
    run_timeout=$RUN_TIMEOUT
    [ -n "$fatal" ] && run_timeout=$FATAL_TIMEOUT
    (cd "$OUT/run/$tag" && timeout "$run_timeout" "$exe" </dev/null) 2>"$OUT/$tag.stderr" | head -c "$MAX_OUTPUT" >"$OUT/$tag.txt"
    status=${PIPESTATUS[0]}
    set -e
    if [ -n "$fatal" ]; then
        # A critical error (300-315) ends the program in qb64pe through a dialog
        # (tinyfiledialogs) that has no way to return in a console run: with a
        # terminal tool it prints "Runtime error:" and the message to stderr and
        # waits for a key; without one it writes a banner to stdout after a blank
        # line. The expected output is the stdout before the first blank line
        # (a fatal case prints none), and the message is checked where it is
        # visible: always when blessing, when present in --check.
        sed '/^$/,$d' "$OUT/$tag.txt" >"$OUT/$tag.cut"
        mv "$OUT/$tag.cut" "$OUT/$tag.txt"
        if grep -q '^Runtime error:' "$OUT/$tag.stderr"; then
            if [ "$(grep -v '^$' "$OUT/$tag.stderr" | tail -n 1)" != "$fatal" ]; then
                echo "FAIL $label: expected the fatal error '$fatal', got: $(tail -n 3 "$OUT/$tag.stderr" | tr '\n' '|')"
                failed=$((failed + 1))
                continue
            fi
        elif [ "$CHECK" -eq 0 ]; then
            echo "FAIL $label: no 'Runtime error:' message in stderr; the fatal error '$fatal' cannot be confirmed"
            failed=$((failed + 1))
            continue
        fi
        status=fatal
    elif [ "$status" -eq 124 ]; then
        echo "FAIL $label: timed out after ${RUN_TIMEOUT}s"
        failed=$((failed + 1))
        continue
    fi
    if grep -q -e 'Continue?' -e 'y/n' "$OUT/$tag.txt" "$OUT/$tag.stderr"; then
        echo "FAIL $label: runtime error prompt in output"
        failed=$((failed + 1))
        continue
    fi
    if [ "$CHECK" -eq 1 ]; then
        if cmp -s "$EXPECTED/$name.txt" "$OUT/$tag.txt"; then
            echo "same $label"
        else
            echo "DIFF $label: qb64pe output differs from ${EXPECTED#"$ROOT"/}/$name.txt"
            diff -u "$EXPECTED/$name.txt" "$OUT/$tag.txt" | head -n 20 || true
            failed=$((failed + 1))
        fi
        continue
    fi
    mv "$OUT/$tag.txt" "$EXPECTED/$name.txt"
    echo "blessed $label (exit $status)"
done

if [ "$failed" -gt 0 ]; then
    echo "bless: $failed failed${CHECK:+ (check mode)}"
    exit 1
fi
