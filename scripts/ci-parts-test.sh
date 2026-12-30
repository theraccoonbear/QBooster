#!/usr/bin/env bash
# The parts of ci.yml's jobs web and wiiu-newlib together run what one job ran (docs/adr/1803-*.md, addendum
# for #872): every render scene is in one part and in one only, and every part of the matrix has its step.
set -uo pipefail

ROOT=$(cd "$(dirname "$0")/.." && pwd -P)
CI=$ROOT/.github/workflows/ci.yml
T=$(mktemp -d)
trap 'rm -rf "$T"' EXIT
fail=0
check() { if [ "$2" -eq 0 ]; then echo "ok   $1"; else echo "FAIL $1"; fail=$((fail + 1)); fi; }
job() { awk -v job="$1:" '/^  [a-z0-9-]+:$/ { on = $1 == job } on' "$CI"; }

# the render scenes, on a stand-in for SSS with every scene of the ratchet and two more
mkdir -p "$T/sss/tests/render/scenes"
printf '#!/bin/sh\n' >"$T/sss/tests/render/run.sh"
chmod +x "$T/sss/tests/render/run.sh"
n=0
for s in $(grep -v '^[[:space:]]*#' "$ROOT/conformance/sss-render-passing.txt" | tr -d '\r') slingshot2 zz_new; do
    n=$((n + 1))
    printf '#! shots: 5, %s\n' $((n * 10)) >"$T/sss/tests/render/scenes/$s.txt"
done
list() { SSS_DIR=$T/sss "$ROOT/scripts/sss-render.sh" "$@" --list </dev/null 2>"$T/err"; }
list >"$T/all"
[ "$(sort "$T/all")" = "$(basename -s .txt "$T"/sss/tests/render/scenes/*.txt | sort)" ]; check "render: every scene is run" $?
case $(head -n 1 "$T/all") in slingshot2*) true ;; *) false ;; esac; check "render: the slowest start first" $?
for parts in 2 3; do
    for k in $(seq "$parts"); do list --part "$k/$parts"; done | sort >"$T/parts"
    [ -s "$T/parts" ] && [ "$(cat "$T/parts")" = "$(sort "$T/all")" ]; check "render: $parts parts have every scene, each once" $?
done
! list --part 3/2 >/dev/null; check "render: a part that does not exist is refused" $?
rm "$T/sss/tests/render/scenes/title.txt"
! list --part 1/2 >/dev/null && grep -q "no scene title" "$T/err"; check "render: a scene of the ratchet that is gone is not passed over" $?

# ci.yml
parts=$(job wiiu-newlib | sed -n 's/^        part: \[\(.*\)\]$/\1/p' | tr -d ,)
[ "$parts" = "cases playthrough render-1 render-2" ]; check "ci.yml: the parts of wiiu-newlib" $?
for want in "cases:WERROR=1 test JOBS" "playthrough:sss-playthrough" "render-1:RENDER_PART=1/2" "render-2:RENDER_PART=2/2"; do
    job wiiu-newlib | grep -A 1 -xF "      - if: matrix.part == '${want%%:*}'" | grep -qF "${want#*:}"; check "ci.yml: ${want%%:*} runs ${want#*:}" $?
done
[ "$(job web | grep -cxF '        wasm: [jspi, asyncify]')" -eq 1 ] && job web | grep -qF 'web-test WEB_WASM=${{ matrix.wasm }}'; check "ci.yml: web has both builds of the page" $?
grep -qxF 'MECHS=(jspi asyncify)' "$ROOT/scripts/web-test.sh" && grep -qxF 'for mech in "${MECHS[@]}"; do' "$ROOT/scripts/web-test.sh"; check "web-test.sh: without --wasm it checks both" $?
"$ROOT/scripts/web-test.sh" --wasm other </dev/null >/dev/null 2>&1; [ $? -eq 2 ]; check "web-test.sh: another build is refused" $?

[ "$fail" -eq 0 ] || { echo "$fail ci-parts test(s) failed"; exit 1; }
echo "all ci-parts tests passed"
