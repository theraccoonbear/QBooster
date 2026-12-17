#!/usr/bin/env bash
# Check qbooster's ASYNCIFY_ONLY lists against Binaryen's own analysis
# (make TARGET=wasm WASM=asyncify; docs/adr/1064-*.md). Run where emcc is
# (QBOOSTER_DEV_TARGET=emscripten scripts/dev.sh scripts/asyncify-check.sh).
#
# usage: scripts/asyncify-check.sh [-j N] [--watchdog] [NAME...]
#
# Binaryen's ASYNCIFY_ADVISE with ASYNCIFY_IGNORE_INDIRECT names every
# function that can reach the yield import (qbrt_plat_ctx_yield) through
# direct calls. Links are at -O0, so no function is inlined away.
#   1. The runtime: the whole runtime archive linked with every function kept.
#      Its set, less main (which reaches qbrt_end only in straight-through
#      mode, where nothing yields), must equal qbooster --asyncify-runtime less
#      qbrt_em_program (which reaches the program through a pointer).
#   2. Each conformance case NAME given (by default every conformance/*.bas;
#      --watchdog translates them as conformance.sh --watchdog does): its set must be
#      contained in the list qbooster writes for it, less main. The list may
#      hold more: the functions reached through pointers (the program's entry,
#      and the module code re-entered by qbrt_check under ON ERROR).
set -uo pipefail

ROOT=$(cd "$(dirname "$0")/.." && pwd -P)
cd "$ROOT" || exit 2
JOBS=${QBOOSTER_JOBS:-$(nproc 2>/dev/null || echo 1)}
QB_FLAGS=()
while [ $# -gt 0 ]; do
    case $1 in
    -j) JOBS=${2:?-j needs a number}; shift 2 ;;
    --watchdog) QB_FLAGS=(--watchdog); shift ;;
    *) break ;;
    esac
done
OUT="$ROOT/build/asyncify-check"
rm -rf "$OUT" && mkdir -p "$OUT"
MK=(make --no-print-directory -s TARGET=wasm WASM=asyncify)
timeout 900 "${MK[@]}" all >"$OUT/make.log" 2>&1 || { tail -n 30 "$OUT/make.log"; echo "asyncify-check: build failed"; exit 2; }
LIB=$("${MK[@]}" print-libs)
ADVISE=(-O0 -sASYNCIFY_IGNORE_INDIRECT -sASYNCIFY_ADVISE)

advised() { # LOG: the functions Binaryen says can change the state, less main
    sed -n 's/^\[asyncify\] \([^ ]*\) can change the state.*/\1/p' "$1" | grep -vx main | sort -u
}

fail=0
printf 'void qbrt_program(void);\nvoid qbrt_program(void) {\n}\n' >"$OUT/empty.c"
# shellcheck disable=SC2086
if ! timeout 300 emcc "${ADVISE[@]}" -o "$OUT/runtime" "$OUT/empty.c" -Wl,--whole-archive $LIB -Wl,--no-whole-archive \
    -Wl,--export-all >"$OUT/runtime.log" 2>&1; then
    tail -n 20 "$OUT/runtime.log"
    echo "asyncify-check: runtime link failed"
    exit 2
fi
advised "$OUT/runtime.log" >"$OUT/runtime.binaryen"
build/qbooster --asyncify-runtime | grep -vx qbrt_em_program | sort -u >"$OUT/runtime.qbooster"
if cmp -s "$OUT/runtime.binaryen" "$OUT/runtime.qbooster"; then
    echo "pass runtime ($(wc -l <"$OUT/runtime.qbooster") functions)"
else
    echo "FAIL runtime: qbooster's table (+) differs from Binaryen's analysis (-)"
    diff "$OUT/runtime.binaryen" "$OUT/runtime.qbooster" | sed -n 's/^</-/p; s/^>/+/p'
    fail=1
fi

check_case() { # NAME
    local name=$1 o="$OUT/$1"
    if ! timeout 30 build/qbooster ${QB_FLAGS[@]+"${QB_FLAGS[@]}"} --asyncify-list "$o.only" "conformance/$name.bas" -o "$o.c" >"$o.log" 2>&1; then
        echo "FAIL $name: qbooster: $(head -n 2 "$o.log")"
        return 1
    fi
    # shellcheck disable=SC2086
    if ! timeout 300 emcc "${ADVISE[@]}" -Iruntime/core -o "$o" "$o.c" $LIB >"$o.log" 2>&1; then
        echo "FAIL $name: link failed: $(tail -n 2 "$o.log")"
        return 1
    fi
    advised "$o.log" | grep -vxF -f "$o.only" >"$o.missing"
    if [ -s "$o.missing" ]; then
        echo "FAIL $name: can reach the yield but not in qbooster's list: $(tr '\n' ' ' <"$o.missing")"
        return 1
    fi
    echo "pass $name ($(wc -l <"$o.only") listed)"
}

names=("$@")
if [ ${#names[@]} -eq 0 ]; then
    for f in conformance/*.bas; do
        names+=("$(basename "$f" .bas)")
    done
fi
for i in "${!names[@]}"; do
    check_case "${names[$i]}" >"$OUT/$i.res" 2>&1 &
    if [ $((i % JOBS)) -eq $((JOBS - 1)) ]; then
        wait
    fi
done
wait
for i in "${!names[@]}"; do
    cat "$OUT/$i.res"
    grep -q '^FAIL' "$OUT/$i.res" && fail=1
done
[ "$fail" -eq 0 ] && echo "asyncify-check: qbooster's lists cover Binaryen's analysis"
exit "$fail"
