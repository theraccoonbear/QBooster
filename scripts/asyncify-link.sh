#!/usr/bin/env bash
# Link (or compile and link) a program for make TARGET=wasm WASM=asyncify with
# the ASYNCIFY_ONLY list qbooster wrote for it (qbooster --asyncify-list;
# docs/adr/1064-*.md).
#
# usage: scripts/asyncify-link.sh LIST EMCC ARGS...
#
# Runs EMCC ARGS... -sASYNCIFY_ONLY=@LIST. LLVM and Binaryen inline some
# listed functions into their callers, and Binaryen warns about each listed
# name it no longer finds:
#   warning: Asyncify onlylist contained a non-existing function name: 'NAME'
# An inlined function's code is inside its callers, which reach the yield
# through it and so are listed themselves: nothing on the way to the yield is
# left uninstrumented, and the module is the one a list without those names
# gives. Those warnings, and only those, are dropped (the names go to
# LIST.gone); any other output is printed and fails the link, so a clean link
# prints nothing. The exit status is EMCC's, or 1 for other output.
set -uo pipefail

LIST=${1:?usage: asyncify-link.sh LIST EMCC ARGS...}
shift
[ $# -gt 0 ] || { echo "usage: asyncify-link.sh LIST EMCC ARGS..." >&2; exit 2; }
LOG=$LIST.log
PAT='^warning: Asyncify onlylist contained a non-existing function name: '

"$@" "-sASYNCIFY_ONLY=@$LIST" >"$LOG" 2>&1
status=$?
if [ "$status" -ne 0 ]; then
    cat "$LOG"
    exit "$status"
fi
sed -n "s/$PAT'\\(.*\\)'\$/\\1/p" "$LOG" | sort -u >"$LIST.gone"
if grep -v "$PAT" "$LOG" | grep -q .; then
    cat "$LOG"
    exit 1
fi
exit 0
