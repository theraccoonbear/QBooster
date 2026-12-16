#!/usr/bin/env bash
# Compile one C file and link it, reusing a cached object when the compile's
# every input is unchanged (docs/adr/1307-*.md).
#
# usage: scripts/cc-cached.sh EXE SRC.c [FLAGS...] -- [LIBS...]
#
# Runs, with CC (default cc):
#   $CC FLAGS -c -o EXE.o SRC.c       the compile, or a copy of the cached object
#   $CC FLAGS -o EXE EXE.o LIBS       the link, always
# then removes EXE.o. Diagnostics go to stderr; the exit status is the first
# failing step's. Without QBOOSTER_CC_CACHE this is the plain compile and link.
#
# QBOOSTER_CC_CACHE=DIR keeps objects in DIR, each named by the SHA-256 of
# everything the compile reads:
#   - the compile's argument list (CC, FLAGS, the source path) and the
#     GCC_EXEC_PREFIX and COMPILER_PATH environment variables;
#   - the compiler's identity: `$CC -v` and the bytes of the driver, cc1 and
#     the assembler it runs;
#   - the translation unit as `$CC FLAGS -E` preprocesses it, which holds every
#     header's text and the values of __DATE__, __TIME__ and __FILE__.
# A hit copies the object; it is what the compile would write, so the link
# and everything after it are unchanged. Only a compile that succeeds and
# prints nothing is stored, so a hit never has diagnostics to replay; a
# failing or warning compile runs every time. A preprocessing failure falls
# back to the plain compile. Entries are written to a temporary name and
# renamed, so concurrent callers (scripts/sss-tests.sh -j N) are safe.
# Each hit or store appends the entry's name to DIR/.used, each store also to
# DIR/.stored (scripts/cc-cache-prune.sh).
set -uo pipefail

[ $# -ge 2 ] || { echo "usage: scripts/cc-cached.sh EXE SRC.c [FLAGS...] -- [LIBS...]" >&2; exit 2; }
CC=${CC:-cc}
exe=$1 src=$2
shift 2
flags=()
while [ $# -gt 0 ] && [ "$1" != -- ]; do
    flags+=("$1")
    shift
done
[ $# -gt 0 ] && shift
obj="$exe.o"

sha() { { sha256sum 2>/dev/null || shasum -a 256; } | cut -d' ' -f1; }

# the bytes of program $1 as the compiler finds it ("" when it is not a file)
prog_sum() {
    local p=$1
    case $p in */*) ;; *) p=$(command -v "$p" 2>/dev/null) || return 0 ;; esac
    [ -f "$p" ] && sha <"$p"
}

key() {
    local pre status
    pre=$(mktemp) || return 1
    "$CC" ${flags[@]+"${flags[@]}"} -E "$src" >"$pre" 2>/dev/null
    status=$?
    if [ "$status" -ne 0 ]; then
        rm -f "$pre"
        return 1
    fi
    {
        echo "cc-cached 1"
        printf '%s\0' "$CC" ${flags[@]+"${flags[@]}"} -c "$src"
        printf '\nGCC_EXEC_PREFIX=%s\nCOMPILER_PATH=%s\n' "${GCC_EXEC_PREFIX:-}" "${COMPILER_PATH:-}"
        "$CC" -v 2>&1
        prog_sum "$CC"
        prog_sum "$("$CC" -print-prog-name=cc1 2>/dev/null)"
        prog_sum "$("$CC" -print-prog-name=as 2>/dev/null)"
        sha <"$pre"
    } | sha
    rm -f "$pre"
}

compile() {
    "$CC" ${flags[@]+"${flags[@]}"} -c -o "$obj" "$src"
}

rm -f "$obj"
status=0
if [ -z "${QBOOSTER_CC_CACHE:-}" ]; then
    compile || status=$?
elif ! k=$(key) || [ -z "$k" ]; then
    compile || status=$?
elif [ -f "$QBOOSTER_CC_CACHE/$k.o" ]; then
    cp "$QBOOSTER_CC_CACHE/$k.o" "$obj" || status=$?
    [ "$status" -ne 0 ] || echo "$k" >>"$QBOOSTER_CC_CACHE/.used"
else
    log=$(mktemp) || exit 2
    compile >"$log" 2>&1 || status=$?
    cat "$log" >&2
    if [ "$status" -eq 0 ] && [ ! -s "$log" ] && mkdir -p "$QBOOSTER_CC_CACHE" &&
        cp "$obj" "$QBOOSTER_CC_CACHE/$k.o.$$" && mv -f "$QBOOSTER_CC_CACHE/$k.o.$$" "$QBOOSTER_CC_CACHE/$k.o"; then
        echo "$k" >>"$QBOOSTER_CC_CACHE/.used"
        echo "$k" >>"$QBOOSTER_CC_CACHE/.stored"
    fi
    rm -f "$log"
fi
if [ "$status" -eq 0 ]; then
    "$CC" ${flags[@]+"${flags[@]}"} -o "$exe" "$obj" "$@" || status=$?
fi
rm -f "$obj"
exit "$status"
