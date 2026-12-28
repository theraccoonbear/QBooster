#!/usr/bin/env bash
# Checks the kit for compiling QBooster's C in a page (scripts/web-kit.sh,
# docs/adr/1728-*.md) against emcc: a kit that no longer matches the runtime,
# qbooster's C or Emscripten fails here.
#
# usage: scripts/web-kit-test.sh [--compiler own] [--cases all|sample] [-j N] [NAME...]
#
# Builds the kit, then:
#   1. every conformance case compiles at -O0 with the kit's headers alone and
#      links with the kit, printing nothing, and its module and the glue agree
#      on imports and exports (scripts/web-kit-test.mjs cases);
#   2. each program NAME (default: the list below) is built by
#      scripts/web-build.sh, and emcc's own glue for it must be contained in
#      the kit's: imports, exports, JSPI lists and code, and the address range
#      of its read-only data. Memory limits, stack, flags for arithmetic and
#      the runtime must be the normal build's too (web-kit-test.mjs glue);
#      deepcable is also translated in parts (qbooster --split-size), which
#      the kit must link from an object each (web-kit-test.mjs split);
#   3. breaks made in copies of the kit are all found, and so is a native compiler that fails, prints or has
#      another result in any step, by the comparison of step 1 (web-kit-test.mjs broken);
#   4. a program written here, whose module-level code has more than the 50,000
#      locals that a browser allows a function when it is compiled at -O0, is
#      refused so, and accepted as the page compiles it (web-kit-test.mjs
#      locals). It has no normal build, which takes minutes. At its end are
#      conformance/fp_const_calls.bas, whose values change when Clang evaluates
#      or fuses them, and a subtraction that must keep the sign of a NaN;
#   5. in headless Chrome, the program compiled at -O0 and linked with the kit
#      by the image's own Clang and LLD must do what the normal build does. The
#      page is the normal build's, with the kit's glue and module in place of
#      emcc's. Both must pass the program's check of scripts/web-test.mjs, and
#      for a program that ends, output, stderr, exit status, canvas and whether
#      it played audio must be the same. The program of step 4 must print what
#      it counted, qb64pe's output of the case, and that the signs are equal.
# Nothing is downloaded. The compiler that runs in a page is tested only with --compiler own: all of this
# then uses the Clang and LLD in build/web-llvm (scripts/web-llvm.sh), under node, in place of the image's,
# and in steps 1 and 4 both must make the same modules, byte for byte, in step 1 also the same object by the
# second compile that step 4 needs.
#
# --cases: whether step 1 takes every conformance case or only those of scripts/web-kit-sample.txt. The default
# is all, and with --compiler own the sample; scripts/web-kit-cases.sh says when CI takes all. The log says which.
# -j N: compiles at a time in step 1 (default: QBOOSTER_JOBS, else the number of
# CPUs). Runs where emcc and Chrome's headless shell are:
#   QBOOSTER_DEV_TARGET=emscripten scripts/dev.sh make TARGET=wasm web-kit-test
set -uo pipefail

ROOT=$(cd "$(dirname "$0")/.." && pwd -P)
KIT=$ROOT/build/web-kit
OUT=$ROOT/build/web-kit-test
CHROME=${QBOOSTER_CHROME:-/opt/emsdk/chrome/chrome-headless-shell}
JOBS=${QBOOSTER_JOBS:-$(nproc)}
die() { echo "web-kit-test: $*" >&2; exit 2; }
CASES=
while [ $# -gt 0 ]; do
    case $1 in
    --compiler)
        [ "${2:-}" = own ] || die "--compiler takes own"
        [ -f "$ROOT/build/web-llvm/clang.wasm" ] || die "no build/web-llvm: scripts/web-llvm.sh builds it, in CI only"
        export QBOOSTER_KIT_LLVM=$ROOT/build/web-llvm
        CASES=${CASES:-sample}
        ;;
    --cases)
        case ${2:-} in all | sample) CASES=$2 ;; *) die "--cases takes all or sample" ;; esac
        ;;
    -j)
        [ $# -ge 2 ] || die "-j needs a number"
        JOBS=$2
        ;;
    *) break ;;
    esac
    shift 2
done
SAMPLE=()
[ "$CASES" != sample ] || SAMPLE=(scripts/web-kit-sample.txt)
case $JOBS in '' | *[!0-9]* | 0) die "-j needs a positive number" ;; esac
PROGRAMS=("$@")
# strings, files, random files, graphics, a saved image, sound, errors, embedded data, keys, mouse,
# frames; the page's title; HTTP; a whole game
[ ${#PROGRAMS[@]} -gt 0 ] || PROGRAMS=(strings str_mid_instr file_io random_strings gfx_putimage gfx_pal_save
    play_func on_error embed_basic win_keys_hit win_mouse win_display_frames title http_keepalive deepcable)

[ -x "$CHROME" ] || die "no Chrome at $CHROME (set QBOOSTER_CHROME; the emscripten stage of the dev image has one)"
for t in emcc node python3; do command -v "$t" >/dev/null 2>&1 || die "no $t here"; done
cd "$ROOT" || exit 2
rm -rf "$OUT"
mkdir -p "$OUT" || exit 2

# NAME: its source, the check of web-test.mjs and that check's arguments
program() {
    case $1 in
    deepcable) echo "apps/deepcable/deepcable.bas deepcable" ;;
    http_keepalive) echo "runtime/tests/browser/http_keepalive.bas keepalive" ;;
    title) echo "runtime/tests/browser/title.bas title --name title --expected runtime/tests/browser/title.txt" ;;
    *) echo "conformance/$1.bas case --case conformance/$1.bas --expected conformance/expected/$1.txt" ;;
    esac
}

scripts/web-kit.sh "$KIT" || die "cannot build the kit"
failed=0 passed=0
check() { # CMD...: one check, counted
    if "$@" </dev/null; then passed=$((passed + 1)); else failed=$((failed + 1)); fi
}
check timeout 5400 node scripts/web-kit-test.mjs cases "$KIT" "$OUT/cases" "$JOBS" ${SAMPLE[@]+"${SAMPLE[@]}"}

for name in "${PROGRAMS[@]}"; do
    read -r bas _ <<<"$(program "$name")"
    [ -f "$bas" ] || die "no $bas"
    scripts/web-build.sh "$bas" "$OUT/$name" >/dev/null || die "cannot build $name for the browser"
    check timeout 300 node scripts/web-kit-test.mjs glue "$KIT" "$OUT/$name" "$name"
    # the normal page with the kit's glue, which loads program.wasm from its own directory
    mkdir -p "$OUT/$name.kit/jspi" &&
        cp "$OUT/$name/index.html" "$OUT/$name/page.js" "$OUT/$name/config.js" "$OUT/$name.kit/" &&
        cp "$KIT/glue/program.js" "$OUT/$name.kit/jspi/$name.js" || exit 2
    if ! timeout 900 node scripts/web-kit.mjs build "$KIT" "$OUT/$name.kit/jspi/program.wasm" -O0 "$OUT/$name.obj/$name.c" \
        </dev/null >"$OUT/$name.obj/kit.log" 2>&1 || [ -s "$OUT/$name.obj/kit.log" ]; then
        head -n 30 "$OUT/$name.obj/kit.log" >&2
        die "cannot build $name with the kit"
    fi
    if [ "$name" = deepcable ]; then
        mkdir -p "$OUT/$name.split.obj" && cp -r "$OUT/$name.kit" "$OUT/$name.split" && rm "$OUT/$name.split/jspi/program.wasm" || exit 2
        if ! (cd "$(dirname "$bas")" && timeout 300 "$ROOT/build/qbooster" --split-size 20000 "$(basename "$bas")" \
            -o "$OUT/$name.split.obj/$name.c") </dev/null; then
            die "cannot translate $name in parts"
        fi
        check timeout 900 node scripts/web-kit-test.mjs split "$KIT" "$OUT/$name.split.obj/$name.c" "$OUT/$name.split/jspi/program.wasm"
    fi
done
first=${PROGRAMS[0]}
check timeout 600 node scripts/web-kit-test.mjs broken "$KIT" "$OUT/$first" "$first" "$OUT"

# in the page of the first program: a page knows its program's name only
L=$OUT/locals
cp -r "$OUT/$first.kit" "$L" && rm "$L/jspi/program.wasm" || exit 2
{ printf '$CONSOLE:ONLY\nDIM a(9) AS LONG, n AS DOUBLE\n' &&
    printf 'a(1) = a(1) + 1\n%.0s' $(seq 9000) && printf 'PRINT a(1)\n' &&
    grep -v -x -e '$CONSOLE:ONLY' -e SYSTEM conformance/fp_const_calls.bas &&
    printf 'n = 1D+308: n = n * 10: n = n - n\nPRINT STR$(n) = STR$(x * x - n)\nSYSTEM\n'; } >"$L.bas" &&
    { printf ' 9000 \n' && cat conformance/expected/fp_const_calls.txt && printf '%s\n' '-1 '; } >"$L.txt" || exit 2
timeout 300 build/qbooster "$L.bas" -o "$L.c" </dev/null || die "cannot translate locals.bas"
check timeout 900 node scripts/web-kit-test.mjs locals "$KIT" "$L.c" "$L/jspi/program.wasm"

server=
trap 'kill $server 2>/dev/null' EXIT
python3 scripts/web-serve.py --port 0 "$OUT" >"$OUT/server.txt" 2>"$OUT/server.err" </dev/null &
server=$!
for _ in $(seq 100); do
    [ -s "$OUT/server.txt" ] && break
    sleep 0.1
done
base=$(head -n 1 "$OUT/server.txt")
case "$base" in http://127.0.0.1:*) ;; *) die "the server did not start: $(cat "$OUT/server.txt" "$OUT/server.err")" ;; esac

for name in "${PROGRAMS[@]}"; do
    read -r _ kind args <<<"$(program "$name")"
    query="?scale=1"
    [ "$kind" != keepalive ] || query="?args=${base%/}"
    pages=("$name" "$name.kit")
    [ ! -d "$OUT/$name.split" ] || pages+=("$name.split")
    for page in "${pages[@]}"; do
        # shellcheck disable=SC2086
        check timeout 180 node scripts/web-test.mjs --chrome "$CHROME" --url "$base$page/$query" --wasm jspi \
            --check "$kind" $args --report "$OUT/$page.json"
    done
    for page in "${pages[@]:1}"; do
        check cmp "$OUT/$name.json" "$OUT/$page.json"
    done
    [ "$name" != play_func ] || check grep -q '"audio": true' "$OUT/$name.kit.json"
done
check timeout 180 node scripts/web-test.mjs --chrome "$CHROME" --url "${base}locals/?scale=1" --wasm jspi \
    --check case --case "$L.bas" --expected "$L.txt"
echo "web-kit-test: $passed passed, $failed failed"
[ "$failed" -eq 0 ]
