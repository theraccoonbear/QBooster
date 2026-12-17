#!/usr/bin/env bash
# Compile and link a program qbooster translated, its parts in parallel when
# qbooster split it into several files (docs/adr/1309-split-programs.md).
#
# usage: scripts/cc-program.sh [-j N] [--objdir DIR] [--wrap-link WORD]... OUT FILE.c CC ARG... [-- LINKARG...]
#
# FILE.c is what qbooster -o wrote. When it is a split program's list of
# parts (lines #include "STEM.N.c"), each part is compiled by itself with
# CC ARG... -c, N at a time (default: QBOOSTER_JOBS, else the number of CPUs),
# into STEM.N.o; otherwise FILE.c is compiled into FILE.o (FILE less a final
# .c). The objects go beside the C files, or into DIR. Then
# CC ARG... -o OUT OBJECTS... LINKARG... links them, run as an argument of the
# --wrap-link words when there are any (a link wrapper, such as the wasm
# target's Asyncify link with its list).
#
# With QBOOSTER_CC_CACHE=DIR each compile goes through scripts/cc-cached.sh,
# which reuses the object of an identical earlier compile from DIR
# (docs/adr/1307-*.md); the link always runs.
#
# Prints the output of each compile, in the order of the parts, then the
# link's; prints nothing else when every step is clean. The exit status is 0
# only when every compile and the link succeed.
set -uo pipefail

usage() {
    echo "usage: cc-program.sh [-j N] [--objdir DIR] [--wrap-link WORD]... OUT FILE.c CC ARG... [-- LINKARG...]" >&2
    exit 2
}
JOBS=${QBOOSTER_JOBS:-$(nproc 2>/dev/null || getconf _NPROCESSORS_ONLN 2>/dev/null || echo 1)}
OBJDIR=
WRAP=()
while [ $# -gt 0 ]; do
    case $1 in
    -j) [ $# -ge 2 ] || usage; JOBS=$2; shift 2 ;;
    --objdir) [ $# -ge 2 ] || usage; OBJDIR=$2; shift 2 ;;
    --wrap-link) [ $# -ge 2 ] || usage; WRAP+=("$2"); shift 2 ;;
    *) break ;;
    esac
done
case $JOBS in '' | *[!0-9]* | 0) echo "cc-program: -j needs a positive number" >&2; exit 2 ;; esac
[ $# -ge 3 ] || usage
OUT=$1 SRC=$2
shift 2
ARGS=()
while [ $# -gt 0 ] && [ "$1" != -- ]; do
    ARGS+=("$1")
    shift
done
[ $# -gt 0 ] && shift
LINK=("$@")
[ -f "$SRC" ] || { echo "cc-program: no $SRC" >&2; exit 2; }

dir=$(dirname "$SRC")
srcs=()
while IFS= read -r part; do
    srcs+=("$dir/$part")
done < <(sed -n 's/^#include "\([^"/]*\.[0-9][0-9]*\.c\)"$/\1/p' "$SRC")
[ ${#srcs[@]} -gt 0 ] || srcs=("$SRC")
objs=()
for s in "${srcs[@]}"; do
    o=${s%.c}.o
    [ -z "$OBJDIR" ] || o=$OBJDIR/${o##*/}
    objs+=("$o")
done

CACHED=$(dirname "$0")/cc-cached.sh
compile() { # INDEX
    if [ -n "${QBOOSTER_CC_CACHE:-}" ]; then
        "$CACHED" "${objs[$1]}" "${srcs[$1]}" "${ARGS[@]}" </dev/null >"${objs[$1]}.log" 2>&1
    else
        "${ARGS[@]}" -c -o "${objs[$1]}" "${srcs[$1]}" </dev/null >"${objs[$1]}.log" 2>&1
    fi
}

# compile the parts, at most JOBS at a time; then print their output in order
pids=()
for i in "${!srcs[@]}"; do
    rm -f "${objs[$i]}"
    if [ "$JOBS" -gt 1 ] && [ ${#srcs[@]} -gt 1 ]; then
        while [ "$(jobs -pr | wc -l)" -ge "$JOBS" ]; do
            wait -n
        done
        compile "$i" &
        pids[$i]=$!
    else
        compile "$i"
        pids[$i]=$?
    fi
done
fail=0
for i in "${!srcs[@]}"; do
    if [ "$JOBS" -gt 1 ] && [ ${#srcs[@]} -gt 1 ]; then
        wait "${pids[$i]}"
        status=$?
    else
        status=${pids[$i]}
    fi
    cat "${objs[$i]}.log"
    rm -f "${objs[$i]}.log"
    [ "$status" -eq 0 ] || fail=1
done
[ "$fail" -eq 0 ] || exit 1
${WRAP[@]+"${WRAP[@]}"} "${ARGS[@]}" -o "$OUT" "${objs[@]}" ${LINK[@]+"${LINK[@]}"} </dev/null 2>&1
