#!/usr/bin/env bash
# The expected output of runtime/tests/browser/early_keys.bas, from qb64pe's window (docs/adr/1670-*.md).
#
# usage: scripts/early-keys-oracle.sh [--check]
#
# Not a conformance case: 600 taps typed by xinject take about 25 s (it spaces its events), and the
# program waits for them with a 60 s limit, which qb64pe's run never cuts short because nothing creates
# the file "go" there. The script compiles the program with qb64pe, runs it under xvfb-run and
# scripts/xinject.c with "wait ready" and 600 "tap a" lines, and writes the output to
# runtime/tests/browser/early_keys.txt; with --check it writes nothing and fails when the file differs.
# Run it in the dev container: scripts/dev.sh scripts/early-keys-oracle.sh
set -uo pipefail

ROOT=$(cd "$(dirname "$0")/.." && pwd -P)
OUT=$ROOT/build/early-keys
SRC=$ROOT/runtime/tests/browser/early_keys.bas
EXPECTED=$ROOT/runtime/tests/browser/early_keys.txt
QB64PE=${QB64PE:-$(command -v qb64pe || echo /opt/qb64pe/qb64pe)}
die() { echo "early-keys-oracle: $*" >&2; exit 2; }

CHECK=0
[ "${1:-}" = --check ] && CHECK=1
[ -x "$QB64PE" ] || die "no qb64pe at $QB64PE"
command -v xvfb-run >/dev/null 2>&1 || die "no xvfb-run (run it with scripts/dev.sh)"
rm -rf "$OUT"
mkdir -p "$OUT" || exit 2
cp "$SRC" "$OUT/early_keys.bas" || exit 2
timeout 300 cc -std=c99 -Wall -Wextra -o "$OUT/xinject" "$ROOT/scripts/xinject.c" -lX11 -l:libXtst.so.6 \
    </dev/null >"$OUT/xinject.log" 2>&1 || { head -n 10 "$OUT/xinject.log" >&2; die "cannot build xinject"; }
"$ROOT/scripts/with-qb64pe-lock.sh" timeout 300 "$QB64PE" -x -q "$OUT/early_keys.bas" -o "$OUT/early_keys" \
    </dev/null >"$OUT/compile.log" 2>&1 || { tail -n 10 "$OUT/compile.log" >&2; die "qb64pe failed"; }
{
    echo "wait ready"
    for _ in $(seq 600); do echo "tap a"; done
} >"$OUT/input.txt"
(cd "$OUT" && timeout 120 xvfb-run -a -s "-screen 0 1280x1024x24" "$OUT/xinject" "$OUT/input.txt" -- \
    timeout 90 "$OUT/early_keys" </dev/null) 2>"$OUT/stderr.txt" | head -c 4096 >"$OUT/early_keys.txt"
grep -q '^xinject:' "$OUT/stderr.txt" && { grep -m1 '^xinject:' "$OUT/stderr.txt" >&2; die "input injection failed"; }
[ -s "$OUT/early_keys.txt" ] || die "no output"
if [ "$CHECK" = 1 ]; then
    diff "$EXPECTED" "$OUT/early_keys.txt" || die "$EXPECTED differs from qb64pe's output"
    echo "early-keys-oracle: unchanged"
else
    cp "$OUT/early_keys.txt" "$EXPECTED" || exit 2
    echo "early-keys-oracle: wrote $EXPECTED"
fi
