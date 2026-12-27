#!/usr/bin/env bash
# Tests of scripts/sss-web-check.sh on fixtures (docs/adr/1518-*.md). No network, no build.
set -uo pipefail

ROOT=$(cd "$(dirname "$0")/.." && pwd -P)
SCRIPT=$ROOT/scripts/sss-web-check.sh
T=$(mktemp -d)
trap 'rm -rf "$T"' EXIT
fail=0
check() { # NAME EXPECTED-STATUS ARGS...
    local name=$1 want=$2 got=0
    shift 2
    "$SCRIPT" "$@" </dev/null >"$T/out" 2>&1 || got=$?
    if [ "$got" -eq "$want" ]; then echo "ok   $name"; else echo "FAIL $name (status $got, wanted $want)"; fail=$((fail + 1)); fi
}

mkdir -p "$T/src/src" "$T/src/assets"
: >"$T/src/sss.bas"
check "source complete" 0 --source "$T/src"
rmdir "$T/src/assets"
check "source without assets" 1 --source "$T/src"
rm "$T/src/sss.bas"
check "source without sss.bas" 1 --source "$T/src"
check "source: no such directory" 1 --source "$T/none"

mkdir -p "$T/site/jspi" "$T/site/asyncify"
for f in index.html page.js jspi/sss.wasm asyncify/sss.wasm sss.data sizes.txt; do echo x >"$T/site/$f"; done
printf 'var qbrtConfig = {\n  "name": "sss"\n};\n' >"$T/site/config.js"
check "site complete" 0 --site "$T/site"
printf 'var qbrtConfig = {\n  "name": "other"\n};\n' >"$T/site/config.js"
check "site with another program" 1 --site "$T/site"
printf 'var qbrtConfig = {\n  "name": "sss"\n};\n' >"$T/site/config.js"
rm "$T/site/sss.data"
check "site without data" 1 --site "$T/site"
check "usage" 2 --site
check "unknown option" 2 --bogus "$T/site"

[ "$fail" -eq 0 ] || { echo "sss-web-check-test: $fail failed" >&2; exit 1; }
echo "sss-web-check-test: ok"
