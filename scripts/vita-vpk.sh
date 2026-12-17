#!/usr/bin/env bash
# Build a program as a libretro core for the PS Vita and link it into RetroArch
# as a .vpk (docs/adr/1430-*.md). Runs in vitasdk's image:
# QBOOSTER_DEV_TARGET=vita scripts/dev.sh scripts/vita-vpk.sh ...
#
# usage: scripts/vita-vpk.sh --title-id ID [--name NAME] [--title TITLE] [--ux0] [--data DIR]... [--arg ARG]... PROGRAM.c
#
#   PROGRAM.c      C that qbooster wrote already (scripts/sss-game.sh keeps
#                  build/sss-game/sss.c), its parts beside it if it is split
#   --title-id ID  the application's title ID: four capital letters and five
#                  digits (the system installs it under ux0:app/ID)
#   --name NAME    the core's name (letters, digits, '_' and '-'): its
#                  library_name and the .vpk's file name; default the program's
#                  file name without its extension
#   --title TITLE  the title the LiveArea shows (default NAME)
#   --ux0          also lay out the files to copy to the memory card in
#                  build/vita/NAME/ux0: NAME.vpk, and in data/NAME/ each
#                  --data DIR (symlinks followed, under DIR's own name) and
#                  NAME.args, the content to load in RetroArch: the program's
#                  directory, holding its arguments (the --arg values) one per
#                  line
#
# Steps:
#   1. the runtime: make TARGET=vita (build/vita/libqbrt.a);
#   2. the core: the program's C and the core's name compiled with the flags
#      make TARGET=vita print-cflags prints, partially linked with the runtime
#      into one object whose only global definitions are the retro_* entry
#      points, archived as build/vita/NAME/libretro_vita.a. Every compile must
#      print nothing; the core must hold no fused multiply-add and no NEON
#      floating-point arithmetic (NEON flushes subnormals to zero), and must
#      hold scalar VFP arithmetic, so the check is not vacuous, and the write
#      of the FPSCR that puts the program thread in IEEE mode;
#   3. RetroArch from build/retroarch (scripts/fetch-retroarch.sh, at the
#      commit pinned in tools/switch/retroarch.ref), exported afresh into
#      build/vita/NAME/retroarch and built with make -f Makefile.vita, which
#      links libretro_vita.a: build/vita/NAME.vpk.
#
# Environment: WERROR (passed to make), QBOOSTER_JOBS (parallel compiles,
# default: the number of CPUs), QBOOSTER_COMPILE_TIMEOUT (seconds per step,
# default 1800).
set -uo pipefail

ROOT=$(cd "$(dirname "$0")/.." && pwd -P)
COMPILE_TIMEOUT=${QBOOSTER_COMPILE_TIMEOUT:-1800}
JOBS=${QBOOSTER_JOBS:-$(nproc 2>/dev/null || echo 1)}
VBUILD=build/vita

die() { echo "vita-vpk: $*" >&2; exit 2; }
usage="usage: $0 --title-id ID [--name NAME] [--title TITLE] [--ux0] [--data DIR]... [--arg ARG]... PROGRAM.c"

name='' title='' tid='' ux0='' data=() args=()
while [ $# -gt 0 ]; do
    case $1 in
    --title-id) [ $# -ge 2 ] || die "--title-id needs an ID"; tid=$2; shift ;;
    --name) [ $# -ge 2 ] || die "--name needs a name"; name=$2; shift ;;
    --title) [ $# -ge 2 ] || die "--title needs a title"; title=$2; shift ;;
    --ux0) ux0=1 ;;
    --data) [ $# -ge 2 ] || die "--data needs a directory"; [ -d "$2" ] || die "no directory $2"
        data+=("$(cd "$2" && pwd -P)"); shift ;;
    --arg) [ $# -ge 2 ] || die "--arg needs a value"; args+=("$2"); shift ;;
    -*) die "$usage" ;;
    *) break ;;
    esac
    shift
done
[ $# -eq 1 ] || die "$usage"
[ -n "${VITASDK:-}" ] || die "VITASDK is not set: run it in QBOOSTER_DEV_TARGET=vita scripts/dev.sh"
[[ $tid =~ ^[A-Z]{4}[0-9]{5}$ ]] || die "--title-id needs four capital letters and five digits, not '$tid'"
src=$1
case $src in *.c) ;; *) die "$src is not a .c file" ;; esac
[ -f "$src" ] || die "no file $src"
src=$(cd "$(dirname "$src")" && pwd -P)/$(basename "$src")
base=$(basename "$src" .c)
[ -n "$name" ] || name=$base
case $name in
'' | *[!A-Za-z0-9_-]*) die "a core name is letters, digits, '_' and '-', not '$name'" ;;
esac
[ -n "$title" ] || title=$name
BIN=$VITASDK/bin

cd "$ROOT" || exit 2
[ -f build/retroarch/Makefile.vita ] || die "no RetroArch in build/retroarch: run scripts/fetch-retroarch.sh first"
mkdir -p "$VBUILD"
timeout "$COMPILE_TIMEOUT" make --no-print-directory -s TARGET=vita -j "$JOBS" all >"$VBUILD/make.log" 2>&1 ||
    { tail -n 30 "$VBUILD/make.log" >&2; die "make TARGET=vita failed"; }
CC=$(make --no-print-directory -s TARGET=vita print-cc)
CFLAGS=$(make --no-print-directory -s TARGET=vita print-cflags)
work=$ROOT/$VBUILD/$name
rm -rf "$work"
mkdir -p "$work/obj"

# shellcheck disable=SC2086 # CFLAGS is a word list
timeout 120 "$CC" $CFLAGS "-DQBRT_LIBRETRO_NAME=\"$name\"" -c -o "$work/name.o" runtime/backends/libretro/name.c \
    </dev/null >"$work/cc.log" 2>&1 || { tail -n 30 "$work/cc.log" >&2; die "the name compile failed"; }
[ ! -s "$work/cc.log" ] || { head -n 30 "$work/cc.log" >&2; die "the compiler printed diagnostics"; }

# the program's parts in parallel, then a relocatable link with the runtime
# shellcheck disable=SC2086
timeout "$COMPILE_TIMEOUT" scripts/cc-program.sh -j "$JOBS" --objdir "$work/obj" "$work/core.o" "$src" "$CC" $CFLAGS \
    -Iruntime/core -- -nostdlib -r "$work/name.o" "$VBUILD/libqbrt.a" </dev/null >"$work/program.log" 2>&1 ||
    { tail -n 30 "$work/program.log" >&2; die "the C compile of $src or the link of the core failed"; }
[ ! -s "$work/program.log" ] || { head -n 30 "$work/program.log" >&2; die "the compiler or the linker printed diagnostics"; }

"$BIN/arm-vita-eabi-objcopy" --wildcard --keep-global-symbol='retro_*' "$work/core.o" ||
    die "objcopy could not hide the core's symbols"
others=$("$BIN/arm-vita-eabi-nm" -g --defined-only "$work/core.o" | awk 'NF == 3 && $3 !~ /^retro_/ { print $3 }')
[ -z "$others" ] || { echo "$others" | head -n 20 >&2; die "the core defines global symbols other than retro_*"; }
"$BIN/arm-vita-eabi-nm" -g --defined-only "$work/core.o" | grep -q ' T retro_run$' || die "the core has no retro_run"
scripts/vita-fp-check.sh "$BIN/arm-vita-eabi-objdump" "$work/core.o" || die "the core's floating-point check failed"
fpscr=$("$BIN/arm-vita-eabi-objdump" -d "$work/core.o" | grep -cE $'\tvmsr\tfpscr, ')
[ "$fpscr" -gt 0 ] || die "the core never sets the FPSCR: the program thread's IEEE mode is missing"
"$BIN/arm-vita-eabi-gcc-ar" rcs "$work/libretro_vita.a" "$work/core.o" || die "ar failed"

mkdir -p "$work/retroarch"
git -C build/retroarch archive --format=tar HEAD | tar -x -C "$work/retroarch" || die "cannot export RetroArch"
cp "$work/libretro_vita.a" "$work/retroarch/libretro_vita.a"
# HAVE_VITAGLES=1 is how RetroArch's own CI builds it (.github/workflows/PSVita.yml).
# Its Vita code passes an int as a pointer, an error from GCC 14 on: CFLAGS from
# the environment (which Makefile.vita appends to) makes it a warning again.
timeout "$COMPILE_TIMEOUT" env CFLAGS="-std=gnu17 -fpermissive" \
    make -C "$work/retroarch" -f Makefile.vita -j "$JOBS" HAVE_VITAGLES=1 \
    VITA_TITLE_ID="$tid" VITA_TITLE_NAME="$title" </dev/null >"$work/retroarch.log" 2>&1 ||
    { tail -n 40 "$work/retroarch.log" >&2; die "the RetroArch build failed"; }
[ -f "$work/retroarch/retroarch_vita.vpk" ] || die "RetroArch built no retroarch_vita.vpk"
cp "$work/retroarch/retroarch_vita.vpk" "$VBUILD/$name.vpk"

if [ -n "$ux0" ]; then
    dir=$work/ux0/data/$name
    mkdir -p "$dir"
    cp "$VBUILD/$name.vpk" "$work/ux0/$name.vpk"
    for d in "${data[@]}"; do
        cp -RL "$d" "$dir/" || die "cannot copy $d"
    done
    : >"$dir/$name.args"
    for a in "${args[@]}"; do printf '%s\n' "$a" >>"$dir/$name.args"; done
fi
echo "$ROOT/$VBUILD/$name.vpk"
