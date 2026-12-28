#!/usr/bin/env bash
# Build the kit for compiling QBooster's C inside a browser page
# (docs/adr/1728-*.md): everything but the compiler that turns the C of any
# program into a module the browser page runs. Nothing in it depends on the
# program.
#
# usage: scripts/web-kit.sh [OUT]     (default build/web-kit; emptied first)
#
# OUT gets:
#   manifest.json   the argument lists for clang and wasm-ld, the versions, what
#                   the glue imports and exports, and the size and SHA-256 of
#                   every other file; its "id" is one hash over all of that
#   lib/            the browser runtime for JSPI and Emscripten's system
#                   libraries, and glue-imports.stub, the JavaScript symbols a
#                   program may import
#   runtime/ sys/ clang/   the headers the generated C includes: the runtime's,
#                   the C library's, the compiler's
#   glue/program.js one JavaScript file for every program; it loads program.wasm
#                   from its own directory, or the module that the page's
#                   Module.instantiateWasm gives it
#   licenses/       the licence texts that go with these files
#
# The kit follows emcc instead of restating it. One program is compiled and
# linked by emcc, and the arguments, headers and libraries are read from the
# commands emcc runs for it. The glue is emcc's for a link that keeps the whole
# runtime, so it has every import a program can need. One thing in emcc's glue
# belongs to a single module, the address range of the read-only data (the
# string cache of Emscripten's libstrings.js); the kit's glue reads it from the
# exports of the module it runs.
#
# scripts/web-kit-test.sh checks all this against what emcc makes for real
# programs. Runs where emcc is:
#   QBOOSTER_DEV_TARGET=emscripten scripts/dev.sh make TARGET=wasm web-kit
set -uo pipefail

ROOT=$(cd "$(dirname "$0")/.." && pwd -P)
die() { echo "web-kit: $*" >&2; exit 2; }
[ $# -le 1 ] || die "usage: $0 [OUT]"
command -v emcc >/dev/null 2>&1 || die "no emcc here; run it with QBOOSTER_DEV_TARGET=emscripten scripts/dev.sh"
OUT=$(realpath -m "${1:-$ROOT/build/web-kit}")
WORK=$OUT.obj
LLVM=$(cd "$(dirname "$(command -v emcc)")/../bin" && pwd -P)
cd "$ROOT" || exit 2
rm -rf "$OUT" "$WORK"
mkdir -p "$OUT" "$WORK/glue" "$WORK/debug" || exit 2

# a step that must succeed and, for the ones whose output is not kept, print nothing
step() { # LOG CMD...
    local log=$1
    shift
    timeout 900 "$@" </dev/null >"$log" 2>&1 || { tail -n 30 "$log" >&2; die "$* failed"; }
}
quiet() {
    step "$@"
    [ ! -s "$1" ] || { head -n 30 "$1" >&2; die "${*:2} printed output"; }
}

quiet "$WORK/make.log" make --no-print-directory -s TARGET=wasm BACKEND=browser WASM=jspi all
CFLAGS=$(make --no-print-directory -s TARGET=wasm BACKEND=browser print-cflags)
LIBS=$(make --no-print-directory -s TARGET=wasm BACKEND=browser WASM=jspi print-libs)
RT=build/wasm/libqbrt-browser-jspi.a

# any program will do: the includes are the same in all
echo 'PRINT "kit"' >"$WORK/program.bas"
quiet "$WORK/qbooster.log" build/qbooster "$WORK/program.bas" -o "$WORK/program.c"
# shellcheck disable=SC2086
step "$WORK/compile.log" emcc -v $CFLAGS -Iruntime/core -c -o "$WORK/program.o" "$WORK/program.c"
# shellcheck disable=SC2086
step "$WORK/headers.txt" emcc $CFLAGS -Iruntime/core -M "$WORK/program.c"
# EMCC_DEBUG keeps the list of JavaScript symbols emcc hands to wasm-ld, and logs the command
# shellcheck disable=SC2086
step "$WORK/link.log" env EMCC_DEBUG=1 EMCC_TEMP_DIR="$WORK/debug" emcc $CFLAGS -o "$WORK/program.js" "$WORK/program.o" $LIBS
stubs=("$WORK"/debug/emscripten_temp/*libemscripten_js_symbols.so)
if [ ${#stubs[@]} -ne 1 ] || [ ! -f "${stubs[0]}" ]; then
    die "emcc left no list of JavaScript symbols in $WORK/debug"
fi
cp "${stubs[0]}" "$WORK/js-symbols.stub" || exit 2
# shellcheck disable=SC2086
quiet "$WORK/glue.log" emcc $CFLAGS -o "$WORK/glue/program.js" "$WORK/program.o" \
    -Wl,--no-gc-sections -Wl,--whole-archive "$RT" -Wl,--no-whole-archive $LIBS

step "$WORK/resource-dir.txt" "$LLVM/clang" -print-resource-dir
jq -n --arg emscripten "$(emcc --version </dev/null | head -n 1 | sed 's/^emcc ([^)]*) //')" \
    --arg clang "$("$LLVM/clang" --version </dev/null | head -n 1)" \
    --arg lld "$("$LLVM/wasm-ld" --version </dev/null | head -n 1)" \
    '{$emscripten, $clang, $lld}' >"$WORK/versions.json" || die "cannot read the tools' versions"

node scripts/web-kit.mjs pack "$OUT" "$WORK" </dev/null || exit 2
node scripts/web-kit.mjs verify "$OUT" </dev/null || exit 2
echo "web-kit: $OUT: $(jq -r '"\(.files | length) files, \([.files[].size] | add) bytes, \(.glue.imports | length) imports, id \(.id[0:16])"' "$OUT/manifest.json")"
