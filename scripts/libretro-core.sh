#!/usr/bin/env bash
# Build a libretro core of one program (docs/adr/1069-*.md): the program's C,
# the runtime built with BACKEND=libretro and its name, linked into a shared
# library a libretro frontend loads.
#
# usage: scripts/libretro-core.sh [-o OUT] [--name NAME] PROGRAM.bas|PROGRAM.c
#
#   PROGRAM.bas  translated by build/qbooster in the .bas file's directory
#   PROGRAM.c    C that qbooster wrote already (scripts/sss-game.sh keeps
#                build/sss-game/sss.c), compiled as it is (a split program's
#                parts beside it, in parallel: scripts/cc-program.sh)
#   --name NAME  the core's name (letters, digits, '_' and '-'): its
#                library_name and the directory it makes under the frontend's
#                save directory; default the program's file name without its
#                extension
#   -o OUT       default build/libretro/cores/NAME_libretro.so (.dylib on macOS,
#                .dll on Windows)
#
# The runtime is built by `make BACKEND=libretro BUILD=build/libretro`
# (position-independent, apart from the default build/), and the program is
# compiled with the flags that build prints (make print-cflags). Both
# compiles must print nothing. On Linux only the retro_* symbols are exported.
#
# Environment: CC, WERROR (passed to make), QBOOSTER_COMPILE_TIMEOUT (seconds
# per compile, default 900).
set -uo pipefail

ROOT=$(cd "$(dirname "$0")/.." && pwd -P)
CC=${CC:-cc}
COMPILE_TIMEOUT=${QBOOSTER_COMPILE_TIMEOUT:-900}
LRBUILD=build/libretro

die() { echo "libretro-core: $*" >&2; exit 2; }

out= name=
while [ $# -gt 0 ]; do
    case $1 in
    -o) [ $# -ge 2 ] || die "-o needs a file"; out=$2; shift ;;
    --name) [ $# -ge 2 ] || die "--name needs a name"; name=$2; shift ;;
    -*) die "usage: $0 [-o OUT] [--name NAME] PROGRAM.bas|PROGRAM.c" ;;
    *) break ;;
    esac
    shift
done
[ $# -eq 1 ] || die "usage: $0 [-o OUT] [--name NAME] PROGRAM.bas|PROGRAM.c"
src=$1
[ -f "$src" ] || die "no file $src"
src=$(cd "$(dirname "$src")" && pwd -P)/$(basename "$src")
base=$(basename "$src")
base=${base%.*}
[ -n "$name" ] || name=$base
case $name in
'' | *[!A-Za-z0-9_-]*) die "a core name is letters, digits, '_' and '-', not '$name'" ;;
esac
case $(uname -s):$("$CC" -dumpmachine 2>/dev/null) in
Darwin:*) ext=dylib ;;
*:*-w64-*) ext=dll ;;
*) ext=so ;;
esac
[ -n "$out" ] || out=$ROOT/$LRBUILD/cores/${name}_libretro.$ext
case $out in /*) ;; *) out=$PWD/$out ;; esac

cd "$ROOT" || exit 2
mkdir -p "$LRBUILD"
timeout 900 make --no-print-directory -s BACKEND=libretro BUILD=$LRBUILD all >"$LRBUILD/make.log" 2>&1 ||
    { tail -n 30 "$LRBUILD/make.log" >&2; die "make BACKEND=libretro failed"; }
CFLAGS=$(make --no-print-directory -s BACKEND=libretro BUILD=$LRBUILD print-cflags)
LIBS=$(make --no-print-directory -s BACKEND=libretro BUILD=$LRBUILD print-libs)
work=$ROOT/$LRBUILD/work/$name
mkdir -p "$work" "$(dirname "$out")"

case $src in
*.bas)
    (cd "$(dirname "$src")" && timeout 120 "$ROOT/build/qbooster" "$src" -o "$work/$name.c") </dev/null \
        >"$work/qbooster.log" 2>&1 || { cat "$work/qbooster.log" >&2; die "qbooster rejected $src"; }
    [ ! -s "$work/qbooster.log" ] || { cat "$work/qbooster.log" >&2; die "qbooster printed diagnostics for $src"; }
    csrc=$work/$name.c
    ;;
*.c) csrc=$src ;;
*) die "$src is neither .bas nor .c" ;;
esac

# shellcheck disable=SC2086 # CFLAGS and LIBS are word lists
timeout 120 "$CC" $CFLAGS "-DQBRT_LIBRETRO_NAME=\"$name\"" -c -o "$work/name.o" runtime/backends/libretro/name.c \
    </dev/null >"$work/cc.log" 2>&1 || { tail -n 30 "$work/cc.log" >&2; die "the name compile failed"; }
[ ! -s "$work/cc.log" ] || { head -n 30 "$work/cc.log" >&2; die "the compiler printed diagnostics"; }

if [ "$ext" = dylib ]; then
    link=(-dynamiclib -Wl,-exported_symbol,'_retro_*')
elif [ "$ext" = dll ]; then
    # libretro.h's RETRO_API marks the retro_* functions dllexport, so only they are exported
    link=(-shared)
else
    link=(-shared -Wl,--version-script=runtime/backends/libretro/link.T)
fi
# the program's C, its parts in parallel when qbooster split it (ADR-1309), then the link
rm -rf "$work/obj" && mkdir -p "$work/obj"
# shellcheck disable=SC2086
timeout "$COMPILE_TIMEOUT" scripts/cc-program.sh --objdir "$work/obj" "$out" "$csrc" "$CC" $CFLAGS -Iruntime/core \
    -- "${link[@]}" "$work/name.o" $LIBS </dev/null >"$work/program.log" 2>&1 ||
    { tail -n 30 "$work/program.log" >&2; die "the C compile of $csrc or the link of $out failed"; }
[ ! -s "$work/program.log" ] || { head -n 30 "$work/program.log" >&2; die "the compiler or the linker printed diagnostics"; }
echo "$out"
