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

# web-test.sh itself, with stand-ins for what builds, serves and opens the pages, and for SSS and qb64pe:
# what it would check
W=$T/web
mkdir -p "$W/scripts" "$W/bin" "$W/conformance" "$W/runtime/tests/browser" "$W/tools/sss-http" "$W/sss/tests" "$W/sss/tools" "$W/sss/src/sys"
: >"$W/sss/tests/http_queue_test.bas" >"$W/sss/tools/http_mock_server.bas" >"$W/sss/src/sys/curl_qb64.h" >"$W/tools/sss-http/curl_qb64_probe.bas"
printf '#!/bin/sh\n' >"$W/scripts/sss-web.sh"
printf '#!/bin/sh\necho "%s"\n' "$W/sss" >"$W/scripts/fetch-sss.sh"
cat >"$W/scripts/with-qb64pe-lock.sh" <<'EOF'
#!/usr/bin/env bash
# timeout SECONDS QB64PE ... -o PROGRAM: the mock server or the probe
while [ "$1" != -o ]; do shift; done
printf '#!/bin/sh\necho "--- GET bad scheme"\n' >"$2"
chmod +x "$2"
EOF
cp "$ROOT/scripts/web-test.sh" "$W/scripts/"
cp "$ROOT/conformance/win_mouse_touch.bas" "$W/conformance/"
cp "$ROOT/runtime/tests/browser/console_end.bas" "$ROOT/runtime/tests/browser/shell.mjs" "$W/runtime/tests/browser/"
cat >"$W/scripts/web-build.sh" <<'EOF'
#!/usr/bin/env bash
case "$*" in
*'{ "pad": 1 }'*) echo "web-build: --touch: the touch layout: pad must be true"; exit 2 ;;
*"--start-dir files "*) echo "web-build: --start-dir files: not an absolute path"; exit 2 ;;
esac
mkdir -p "${!#}"
EOF
cat >"$W/bin/node" <<'EOF'
#!/usr/bin/env bash
if [ "$1" != -e ]; then echo "$*" >>"$CALLS"; exit 0; fi
case $3 in
*/keep_files/config.js) echo /app /home/web_user ;;
*/start_dir_option/config.js) echo /home/web_user /keep ;;
*/keep_files_mounts/config.js) echo /game/saves /home/web_user ;;
*) echo /home/web_user ;;
esac
EOF
printf '#!/bin/sh\necho http://127.0.0.1:1/\n' >"$W/bin/python3"
printf '#!/bin/sh\n' >"$W/bin/emcc"
chmod +x "$W"/bin/* "$W"/scripts/*
checks() { # NAME ARGS...: the checks, one to a line, in $T/NAME
    CALLS=$T/$1 QBOOSTER_CHROME=$W/bin/emcc QB64PE=$W/bin/emcc PATH=$W/bin:$PATH "$W/scripts/web-test.sh" "${@:2}" win_mouse_touch console_end </dev/null >"$T/$1.out" 2>&1 ||
        { tail -n 5 "$T/$1.out"; return 1; }
    sort -o "$T/$1" "$T/$1"
}
checks both && checks jspi --wasm jspi && checks asyncify --wasm asyncify; check "web-test.sh: it runs with the stand-ins" $?
[ "$(cat "$T/both")" = "$(cat "$T/jspi" "$T/asyncify" | sort)" ]; check "web-test.sh: the two parts make the checks of the whole, each once" $?
[ "$(grep -c -e '--wasm jspi' "$T/jspi")" -eq "$(wc -l <"$T/jspi")" ] && [ "$(wc -l <"$T/jspi")" -gt 30 ]; check "web-test.sh: --wasm jspi checks that build alone" $?
only='web-load-test|--check nopromising'
[ "$(grep -v web-test-size "$T/jspi" | sed 's/jspi/asyncify/g' | sort)" = "$(grep -vE -e "$only" "$T/asyncify")" ]; check "web-test.sh: --wasm asyncify makes the same checks of the other build" $?
[ "$(grep -cE -e "$only" "$T/asyncify")" -eq 2 ]; check "web-test.sh: and the two that are for Asyncify alone" $?
[ "$(grep -c web-test-size "$T/jspi")" -eq 3 ] && ! grep -q web-test-size "$T/asyncify"; check "web-test.sh: the display size is checked with JSPI alone" $?
[ "$(grep -cE -e '--check (sss|sssnet|keepalive)( |$)|--name (curl_qb64_probe|http_queue_test)' "$T/jspi")" -eq 6 ]; check "web-test.sh: SSS and HTTP are among them" $?
"$ROOT/scripts/web-test.sh" --wasm other </dev/null >/dev/null 2>&1; [ $? -eq 2 ]; check "web-test.sh: another build is refused" $?

[ "$fail" -eq 0 ] || { echo "$fail ci-parts test(s) failed"; exit 1; }
echo "all ci-parts tests passed"
