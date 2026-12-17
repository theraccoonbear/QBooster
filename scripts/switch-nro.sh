#!/usr/bin/env bash
# Build a program as a libretro core for the Nintendo Switch and link it into
# RetroArch as a homebrew .nro (docs/adr/1382-*.md). Runs in devkitPro's
# devkitA64 image: QBOOSTER_DEV_TARGET=switch scripts/dev.sh scripts/switch-nro.sh ...
#
# usage: scripts/switch-nro.sh [--name NAME] [--title TITLE] [--sd] [--data DIR]... [--arg ARG]... PROGRAM.c
#
#   PROGRAM.c      C that qbooster wrote already (scripts/sss-game.sh keeps
#                  build/sss-game/sss.c), its parts beside it if it is split
#   --name NAME    the core's name (letters, digits, '_' and '-'): its
#                  library_name and the .nro's file name; default the program's
#                  file name without its extension
#   --title TITLE  the title the homebrew menu shows (default NAME)
#   --sd           also lay out the files to copy to an SD card in
#                  build/switch/NAME/sd: switch/NAME.nro, and in switch/NAME/
#                  each --data DIR (symlinks followed, under DIR's own name)
#                  and NAME.args, the content to load in RetroArch: the
#                  program's directory, holding its arguments (the --arg
#                  values) one per line
#
# Steps:
#   1. the runtime: make TARGET=switch (build/switch/libqbrt.a);
#   2. the core: the program's C and the core's name compiled with the flags
#      make TARGET=switch print-cflags prints, partially linked with the runtime
#      into one object whose only global definitions are the retro_* entry
#      points (RetroArch links cores with --allow-multiple-definition, so a
#      clash would pass silently), archived as build/switch/NAME/libretro_libnx.a.
#      Every compile must print nothing, and the core must hold no fused
#      multiply-add instruction (-ffp-contract=off, docs/adr/0002-*.md);
#   3. RetroArch from build/retroarch (scripts/fetch-retroarch.sh, at the
#      commit pinned in tools/switch/retroarch.ref), exported afresh into
#      build/switch/NAME/retroarch and built with make -f Makefile.libnx, which
#      links libretro_libnx.a: build/switch/NAME.nro.
#
# Environment: WERROR (passed to make), QBOOSTER_JOBS (parallel compiles,
# default: the number of CPUs), QBOOSTER_COMPILE_TIMEOUT (seconds per step,
# default 1800).
set -uo pipefail

ROOT=$(cd "$(dirname "$0")/.." && pwd -P)
COMPILE_TIMEOUT=${QBOOSTER_COMPILE_TIMEOUT:-1800}
JOBS=${QBOOSTER_JOBS:-$(nproc 2>/dev/null || echo 1)}
SBUILD=build/switch

die() { echo "switch-nro: $*" >&2; exit 2; }
usage="usage: $0 [--name NAME] [--title TITLE] [--sd] [--data DIR]... [--arg ARG]... PROGRAM.c"

name='' title='' sd='' data=() args=()
while [ $# -gt 0 ]; do
    case $1 in
    --name) [ $# -ge 2 ] || die "--name needs a name"; name=$2; shift ;;
    --title) [ $# -ge 2 ] || die "--title needs a title"; title=$2; shift ;;
    --sd) sd=1 ;;
    --data) [ $# -ge 2 ] || die "--data needs a directory"; [ -d "$2" ] || die "no directory $2"
        data+=("$(cd "$2" && pwd -P)"); shift ;;
    --arg) [ $# -ge 2 ] || die "--arg needs a value"; args+=("$2"); shift ;;
    -*) die "$usage" ;;
    *) break ;;
    esac
    shift
done
[ $# -eq 1 ] || die "$usage"
[ -n "${DEVKITPRO:-}" ] || die "DEVKITPRO is not set: run it in QBOOSTER_DEV_TARGET=switch scripts/dev.sh"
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
BIN=$DEVKITPRO/devkitA64/bin

cd "$ROOT" || exit 2
[ -f build/retroarch/Makefile.libnx ] || die "no RetroArch in build/retroarch: run scripts/fetch-retroarch.sh first"
mkdir -p "$SBUILD"
timeout "$COMPILE_TIMEOUT" make --no-print-directory -s TARGET=switch -j "$JOBS" all >"$SBUILD/make.log" 2>&1 ||
    { tail -n 30 "$SBUILD/make.log" >&2; die "make TARGET=switch failed"; }
CC=$(make --no-print-directory -s TARGET=switch print-cc)
CFLAGS=$(make --no-print-directory -s TARGET=switch print-cflags)
work=$ROOT/$SBUILD/$name
rm -rf "$work"
mkdir -p "$work/obj"

# shellcheck disable=SC2086 # CFLAGS is a word list
timeout 120 "$CC" $CFLAGS "-DQBRT_LIBRETRO_NAME=\"$name\"" -c -o "$work/name.o" runtime/backends/libretro/name.c \
    </dev/null >"$work/cc.log" 2>&1 || { tail -n 30 "$work/cc.log" >&2; die "the name compile failed"; }
[ ! -s "$work/cc.log" ] || { head -n 30 "$work/cc.log" >&2; die "the compiler printed diagnostics"; }

# the program's parts in parallel, then a relocatable link with the runtime
# shellcheck disable=SC2086
timeout "$COMPILE_TIMEOUT" scripts/cc-program.sh -j "$JOBS" --objdir "$work/obj" "$work/core.o" "$src" "$CC" $CFLAGS \
    -Iruntime/core -- -nostdlib -r "$work/name.o" "$SBUILD/libqbrt.a" </dev/null >"$work/program.log" 2>&1 ||
    { tail -n 30 "$work/program.log" >&2; die "the C compile of $src or the link of the core failed"; }
[ ! -s "$work/program.log" ] || { head -n 30 "$work/program.log" >&2; die "the compiler or the linker printed diagnostics"; }

"$BIN/aarch64-none-elf-objcopy" --wildcard --keep-global-symbol='retro_*' "$work/core.o" ||
    die "objcopy could not hide the core's symbols"
others=$("$BIN/aarch64-none-elf-nm" -g --defined-only "$work/core.o" | awk 'NF == 3 && $3 !~ /^retro_/ { print $3 }')
[ -z "$others" ] || { echo "$others" | head -n 20 >&2; die "the core defines global symbols other than retro_*"; }
"$BIN/aarch64-none-elf-nm" -g --defined-only "$work/core.o" | grep -q ' T retro_run$' || die "the core has no retro_run"
"$BIN/aarch64-none-elf-objdump" -d "$work/core.o" >"$work/core.dis" || die "objdump failed"
grep -qE '\sfmul\s' "$work/core.dis" || die "no fmul in the core's disassembly: the check below would prove nothing"
fused=$(grep -cE '\sf(n)?m(add|sub)\s' "$work/core.dis")
[ "$fused" = 0 ] || die "the core holds $fused fused multiply-add instructions"
rm -f "$work/core.dis"
"$BIN/aarch64-none-elf-gcc-ar" rcs "$work/libretro_libnx.a" "$work/core.o" || die "ar failed"

mkdir -p "$work/retroarch"
git -C build/retroarch archive --format=tar HEAD | tar -x -C "$work/retroarch" || die "cannot export RetroArch"
cp "$work/libretro_libnx.a" "$work/retroarch/libretro_libnx.a"
# Makefile.common picks the Switch drivers by the target's name, so it stays retroarch_switch
timeout "$COMPILE_TIMEOUT" make -C "$work/retroarch" -f Makefile.libnx -j "$JOBS" APP_TITLE="$title" \
    </dev/null >"$work/retroarch.log" 2>&1 || { tail -n 40 "$work/retroarch.log" >&2; die "the RetroArch build failed"; }
[ -f "$work/retroarch/retroarch_switch.nro" ] || die "RetroArch built no retroarch_switch.nro"
cp "$work/retroarch/retroarch_switch.nro" "$SBUILD/$name.nro"

if [ -n "$sd" ]; then
    dir=$work/sd/switch/$name
    mkdir -p "$dir"
    cp "$SBUILD/$name.nro" "$work/sd/switch/$name.nro"
    for d in "${data[@]}"; do
        cp -RL "$d" "$dir/" || die "cannot copy $d"
    done
    : >"$dir/$name.args"
    for a in "${args[@]}"; do printf '%s\n' "$a" >>"$dir/$name.args"; done
fi
echo "$ROOT/$SBUILD/$name.nro"
