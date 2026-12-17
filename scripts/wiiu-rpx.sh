#!/usr/bin/env bash
# Build a program as a libretro core for the Wii U and link it into RetroArch's
# Wii U port as a homebrew .rpx (docs/adr/1431-*.md). Runs in devkitPro's
# devkitPPC image: QBOOSTER_DEV_TARGET=wiiu scripts/dev.sh scripts/wiiu-rpx.sh ...
#
# usage: scripts/wiiu-rpx.sh [--name NAME] [--sd] [--data DIR]... [--arg ARG]... PROGRAM.c
#
#   PROGRAM.c      C that qbooster wrote already (scripts/sss-game.sh keeps
#                  build/sss-game/sss.c), its parts beside it if it is split
#   --name NAME    the core's name (letters, digits, '_' and '-'): its
#                  library_name and the files' names; default the program's
#                  file name without its extension
#   --sd           also lay out the files to copy to an SD card in
#                  build/wiiu/NAME/sd: wiiu/apps/NAME/ with NAME.rpx, NAME.elf,
#                  each --data DIR (symlinks followed, under DIR's own name) and
#                  NAME.args, the content to load in RetroArch: the program's
#                  directory, holding its arguments (the --arg values) one per line
#
# Steps:
#   1. the runtime: make TARGET=wiiu (build/wiiu/libqbrt.a);
#   2. the core: the program's C and the core's name compiled with the flags
#      make TARGET=wiiu print-cflags prints, partially linked with the runtime
#      into one object whose only global definitions are the retro_* entry
#      points and newlib's __syscall_* hooks (backends/libretro/wiiu.c), archived
#      as build/wiiu/NAME/libretro_wiiu.a. Every compile must print nothing, and
#      the core must hold no fused multiply-add instruction (fmadd, fmsub,
#      fnmadd, fnmsub, their single forms, the paired-single ps_madd family;
#      -ffp-contract=off, docs/adr/0002-*.md) and must hold fmul;
#   3. RetroArch from build/retroarch (scripts/fetch-retroarch.sh, at the
#      commit pinned in tools/switch/retroarch.ref), exported afresh into
#      build/wiiu/NAME/retroarch. Its elf2rpl is built from its own source with
#      the image's host compilers and the crc32 of RetroArch's bundled zlib (the
#      image has no zlib headers); then make -f Makefile.wiiu links
#      libretro_wiiu.a into retroarch_wiiu.rpx.elf, which elf2rpl turns into
#      build/wiiu/NAME.rpx (uncompressed: the image has no wiiurpxtool), and
#      into retroarch_wiiu.elf for the Homebrew Launcher: build/wiiu/NAME.elf.
#      readrpl must read the .rpx. build/wiiu/NAME/fma.txt lists the functions
#      of the linked program that hold fused multiply-adds (newlib's libm, libc
#      and libgcc, and RetroArch's own code, built with its own flags).
#
# Environment: WERROR (passed to make), QBOOSTER_JOBS (parallel compiles,
# default: the number of CPUs), QBOOSTER_COMPILE_TIMEOUT (seconds per step,
# default 1800).
set -uo pipefail

ROOT=$(cd "$(dirname "$0")/.." && pwd -P)
COMPILE_TIMEOUT=${QBOOSTER_COMPILE_TIMEOUT:-1800}
JOBS=${QBOOSTER_JOBS:-$(nproc 2>/dev/null || echo 1)}
WBUILD=build/wiiu
# objdump's mnemonics, with the record form's '.'; POSIX classes, for grep -E and awk alike
FUSED='[[:space:]](fn?m(add|sub)s?|ps_n?m(add|sub)|ps_madds[01])\.?[[:space:]]'

die() { echo "wiiu-rpx: $*" >&2; exit 2; }
usage="usage: $0 [--name NAME] [--sd] [--data DIR]... [--arg ARG]... PROGRAM.c"

name='' sd='' data=() args=()
while [ $# -gt 0 ]; do
    case $1 in
    --name) [ $# -ge 2 ] || die "--name needs a name"; name=$2; shift ;;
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
[ -n "${DEVKITPPC:-}" ] || die "DEVKITPPC is not set: run it in QBOOSTER_DEV_TARGET=wiiu scripts/dev.sh"
src=$1
case $src in *.c) ;; *) die "$src is not a .c file" ;; esac
[ -f "$src" ] || die "no file $src"
src=$(cd "$(dirname "$src")" && pwd -P)/$(basename "$src")
base=$(basename "$src" .c)
[ -n "$name" ] || name=$base
case $name in
'' | *[!A-Za-z0-9_-]*) die "a core name is letters, digits, '_' and '-', not '$name'" ;;
esac
BIN=$DEVKITPPC/bin

cd "$ROOT" || exit 2
[ -f build/retroarch/Makefile.wiiu ] || die "no RetroArch in build/retroarch: run scripts/fetch-retroarch.sh first"
mkdir -p "$WBUILD"
timeout "$COMPILE_TIMEOUT" make --no-print-directory -s TARGET=wiiu -j "$JOBS" all >"$WBUILD/make.log" 2>&1 ||
    { tail -n 30 "$WBUILD/make.log" >&2; die "make TARGET=wiiu failed"; }
CC=$(make --no-print-directory -s TARGET=wiiu print-cc)
CFLAGS=$(make --no-print-directory -s TARGET=wiiu print-cflags)
work=$ROOT/$WBUILD/$name
rm -rf "$work"
mkdir -p "$work/obj"

# shellcheck disable=SC2086 # CFLAGS is a word list
timeout 120 "$CC" $CFLAGS "-DQBRT_LIBRETRO_NAME=\"$name\"" -c -o "$work/name.o" runtime/backends/libretro/name.c \
    </dev/null >"$work/cc.log" 2>&1 || { tail -n 30 "$work/cc.log" >&2; die "the name compile failed"; }
[ ! -s "$work/cc.log" ] || { head -n 30 "$work/cc.log" >&2; die "the compiler printed diagnostics"; }

# the program's parts in parallel, then a relocatable link with the runtime
# shellcheck disable=SC2086
timeout "$COMPILE_TIMEOUT" scripts/cc-program.sh -j "$JOBS" --objdir "$work/obj" "$work/core.o" "$src" "$CC" $CFLAGS \
    -Iruntime/core -- -nostdlib -r "$work/name.o" "$WBUILD/libqbrt.a" </dev/null >"$work/program.log" 2>&1 ||
    { tail -n 30 "$work/program.log" >&2; die "the C compile of $src or the link of the core failed"; }
[ ! -s "$work/program.log" ] || { head -n 30 "$work/program.log" >&2; die "the compiler or the linker printed diagnostics"; }

"$BIN/powerpc-eabi-objcopy" --wildcard --keep-global-symbol='retro_*' --keep-global-symbol='__syscall_*' "$work/core.o" ||
    die "objcopy could not hide the core's symbols"
others=$("$BIN/powerpc-eabi-nm" -g --defined-only "$work/core.o" | awk 'NF == 3 && $3 !~ /^(retro_|__syscall_)/ { print $3 }')
[ -z "$others" ] || { echo "$others" | head -n 20 >&2; die "the core defines global symbols other than retro_* and __syscall_*"; }
"$BIN/powerpc-eabi-nm" -g --defined-only "$work/core.o" | grep -q ' T retro_run$' || die "the core has no retro_run"
"$BIN/powerpc-eabi-objdump" -d "$work/core.o" >"$work/core.dis" || die "objdump failed"
grep -qE '\sfmuls?\s' "$work/core.dis" || die "no fmul in the core's disassembly: the check below would prove nothing"
fused=$(grep -cE "$FUSED" "$work/core.dis")
[ "$fused" = 0 ] || { grep -E "$FUSED" "$work/core.dis" | head -n 10 >&2; die "the core holds $fused fused multiply-add instructions"; }
rm -f "$work/core.dis"
"$BIN/powerpc-eabi-gcc-ar" rcs "$work/libretro_wiiu.a" "$work/core.o" || die "ar failed"

ra=$work/retroarch
mkdir -p "$ra"
git -C build/retroarch archive --format=tar HEAD | tar -x -C "$ra" || die "cannot export RetroArch"
cp "$work/libretro_wiiu.a" "$ra/libretro_wiiu.a"

e2r=$ra/wiiu/wut/elf2rpl
timeout 300 cc -O2 -I"$ra/libretro-common/include/compat/zlib" -c -o "$e2r/crc32.o" "$ra/deps/libz/libz-crc32.c" \
    </dev/null >"$work/elf2rpl.log" 2>&1 || { tail -n 20 "$work/elf2rpl.log" >&2; die "the crc32 compile failed"; }
timeout 300 g++ -O2 -std=c++14 -DNDEBUG -I"$e2r" -I"$ra/libretro-common/include/compat/zlib" -o "$e2r/elf2rpl" \
    "$e2r/main.cpp" "$e2r/crc32.o" </dev/null >>"$work/elf2rpl.log" 2>&1 ||
    { tail -n 20 "$work/elf2rpl.log" >&2; die "the elf2rpl build failed"; }

timeout "$COMPILE_TIMEOUT" make -C "$ra" -f Makefile.wiiu -j "$JOBS" objs/wiiu/retroarch_wiiu.large.rpx objs/wiiu/retroarch_wiiu.elf \
    </dev/null >"$work/retroarch.log" 2>&1 || { tail -n 40 "$work/retroarch.log" >&2; die "the RetroArch build failed"; }
[ -s "$ra/objs/wiiu/retroarch_wiiu.large.rpx" ] || { tail -n 20 "$work/retroarch.log" >&2; die "elf2rpl made no .rpx"; }
[ -s "$ra/objs/wiiu/retroarch_wiiu.elf" ] || die "RetroArch built no retroarch_wiiu.elf"
"$DEVKITPRO/tools/bin/readrpl" "$ra/objs/wiiu/retroarch_wiiu.large.rpx" >"$work/readrpl.txt" 2>&1 </dev/null ||
    { tail -n 20 "$work/readrpl.txt" >&2; die "readrpl cannot read the .rpx"; }
"$BIN/powerpc-eabi-objdump" -d "$ra/objs/wiiu/retroarch_wiiu.elf" 2>"$work/objdump.log" |
    awk -v re="$FUSED" '/^[0-9a-f]+ <.*>:$/ { fn = $2 } $0 ~ re { n[fn]++ } END { for (f in n) print n[f], f }' |
    sort -k2 >"$work/fma.txt"
cp "$ra/objs/wiiu/retroarch_wiiu.large.rpx" "$WBUILD/$name.rpx"
cp "$ra/objs/wiiu/retroarch_wiiu.elf" "$WBUILD/$name.elf"

if [ -n "$sd" ]; then
    dir=$work/sd/wiiu/apps/$name
    mkdir -p "$dir"
    cp "$WBUILD/$name.rpx" "$WBUILD/$name.elf" "$dir/"
    for d in "${data[@]}"; do
        cp -RL "$d" "$dir/" || die "cannot copy $d"
    done
    : >"$dir/$name.args"
    for a in "${args[@]}"; do printf '%s\n' "$a" >>"$dir/$name.args"; done
fi
echo "$ROOT/$WBUILD/$name.rpx"
