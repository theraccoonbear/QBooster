#!/usr/bin/env bash
# Diagnostic for #344 (not part of the build): compile programs with qb64pe 4.5.0
# for Windows (unpacked in $1) and record what they print, byte for byte.
# usage: scripts/diag/win-qb64pe.sh QB64PE_DIR OUTDIR NAME.bas...
set -uo pipefail
QB=$1 OUT=$2
shift 2
mkdir -p "$OUT"
for src in "$@"; do
    name=$(basename "$src" .bas)
    mkdir -p "$OUT/run/$name"
    cp "$src" "$OUT/run/$name/$name.bas"
    (cd "$QB" && timeout 600 ./qb64pe.exe -x -q -m "$OLDPWD/$OUT/run/$name/$name.bas" -o "$OLDPWD/$OUT/run/$name/$name.exe") \
        </dev/null >"$OUT/$name.compile.log" 2>&1 || { echo "== $name: compile failed"; tail -n 20 "$OUT/$name.compile.log"; continue; }
    (cd "$OUT/run/$name" && timeout 60 "./$name.exe" </dev/null) >"$OUT/$name.txt" 2>"$OUT/$name.stderr"
    echo "== $name: exit $?"
    od -c "$OUT/$name.txt" | head -n 60
    if [ -f "conformance/expected/$name.txt" ]; then
        if cmp -s "conformance/expected/$name.txt" "$OUT/$name.txt"; then
            echo "-- $name: same as expected/"
        else
            echo "-- $name: differs from expected/ (Linux qb64pe):"
            diff "conformance/expected/$name.txt" "$OUT/$name.txt" | head -n 40
        fi
    fi
done
