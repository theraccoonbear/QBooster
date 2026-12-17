#!/usr/bin/env bash
# Compile one C file into an object, reusing a cached object when the
# compile's every input is unchanged (docs/adr/1307-*.md). scripts/cc-program.sh
# compiles each part of a program through it when QBOOSTER_CC_CACHE is set.
#
# usage: scripts/cc-cached.sh OBJ SRC.c CC [ARG...]
#
# Runs CC ARG... -c -o OBJ SRC.c, or, with QBOOSTER_CC_CACHE=DIR, copies the
# object from DIR when DIR has one for the same inputs. Diagnostics go to
# stderr; the exit status is the compile's.
#
# Each entry of DIR is named by the SHA-256 of everything the compile reads:
#   - the compile's argument list (CC, ARG..., the source path) and the
#     GCC_EXEC_PREFIX and COMPILER_PATH environment variables;
#   - the compiler's identity: `CC -v` and the bytes of the driver, cc1 and
#     the assembler it runs;
#   - the translation unit as `CC ARG... -E` preprocesses it, which holds every
#     header's text and the values of __DATE__, __TIME__ and __FILE__.
# A hit copies the object, which is what the compile would write. Only a
# compile that succeeds and prints nothing is stored, so a hit never has
# diagnostics to replay; a failing or warning compile runs every time. A
# preprocessing failure falls back to the plain compile. Entries are written to
# a temporary name and renamed, so concurrent callers are safe. Each hit or
# store appends the entry's name to DIR/.used, each store also to DIR/.stored
# (scripts/ci-cc-cache.sh).
set -uo pipefail

[ $# -ge 3 ] || { echo "usage: scripts/cc-cached.sh OBJ SRC.c CC [ARG...]" >&2; exit 2; }
obj=$1 src=$2
shift 2
cmd=("$@")
CC=${cmd[0]}

compile() { "${cmd[@]}" -c -o "$obj" "$src"; }

[ -n "${QBOOSTER_CC_CACHE:-}" ] || { compile; exit; }

sha() { { sha256sum 2>/dev/null || shasum -a 256; } | cut -d' ' -f1; }

# the bytes of program $1 as the compiler finds it ("" when it is not a file)
prog_sum() {
    local p=$1
    case $p in */*) ;; *) p=$(command -v "$p" 2>/dev/null) || return 0 ;; esac
    [ -f "$p" ] && sha <"$p"
}

key() {
    local pre
    pre=$(mktemp) || return 1
    if ! "${cmd[@]}" -E "$src" >"$pre" 2>/dev/null; then
        rm -f "$pre"
        return 1
    fi
    {
        echo "cc-cached 2"
        printf '%s\0' "${cmd[@]}" -c "$src"
        printf '\nGCC_EXEC_PREFIX=%s\nCOMPILER_PATH=%s\n' "${GCC_EXEC_PREFIX:-}" "${COMPILER_PATH:-}"
        "$CC" -v 2>&1
        prog_sum "$CC"
        prog_sum "$("$CC" -print-prog-name=cc1 2>/dev/null)"
        prog_sum "$("$CC" -print-prog-name=as 2>/dev/null)"
        sha <"$pre"
    } | sha
    rm -f "$pre"
}

dir=$QBOOSTER_CC_CACHE
rm -f "$obj"
if ! k=$(key) || [ -z "$k" ]; then
    compile
    exit
fi
if [ -f "$dir/$k.o" ] && cp "$dir/$k.o" "$obj"; then
    echo "$k" >>"$dir/.used"
    exit 0
fi
log=$(mktemp) || exit 2
status=0
compile >"$log" 2>&1 || status=$?
cat "$log" >&2
if [ "$status" -eq 0 ] && [ ! -s "$log" ] && mkdir -p "$dir" &&
    cp "$obj" "$dir/$k.o.$$" && mv -f "$dir/$k.o.$$" "$dir/$k.o"; then
    echo "$k" >>"$dir/.used"
    echo "$k" >>"$dir/.stored"
fi
rm -f "$log" "$dir/$k.o.$$"
exit "$status"
