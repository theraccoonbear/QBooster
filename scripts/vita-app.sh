#!/usr/bin/env bash
# Build a program as a native PS Vita app (.vpk) through the sdl2 backend over
# vitasdk's SDL2, linked statically (docs/adr/1442-*.md). Runs in vitasdk's
# image: QBOOSTER_DEV_TARGET=vita scripts/dev.sh scripts/vita-app.sh ...
#
# usage: scripts/vita-app.sh --title-id ID [--name NAME] [--title TITLE] [--icon FILE.png]
#                            [--data DIR]... [--arg ARG]... PROGRAM.c
#
#   PROGRAM.c      C that qbooster wrote already (scripts/sss-game.sh keeps
#                  build/sss-game/sss.c), its parts beside it if it is split
#   --title-id ID  the application's title ID: four capital letters and five
#                  digits (the system installs it under ux0:app/ID)
#   --name NAME    letters, digits, '_' and '-': the .vpk's file name and the
#                  app's directory on the memory card, ux0:data/NAME (its
#                  _STARTDIR$, where it keeps its files); default the
#                  program's file name without its extension
#   --title TITLE  the title the LiveArea shows (default NAME)
#   --icon FILE    the LiveArea's icon, a 128x128 PNG (default none, the
#                  system's)
#   --data DIR     copy DIR (symlinks followed, under its own name) into the
#                  .vpk, so that app0:/ is the program's directory, where its
#                  relative paths resolve
#   --arg ARG      an argument the app passes the program before any the
#                  launcher gives (the LiveArea gives none)
#
# Steps:
#   1. the runtime: make TARGET=vita BACKEND=sdl2 (build/vita-sdl2/libqbrt.a);
#   2. the program's C, and the app's name and arguments, compiled with the
#      flags make TARGET=vita BACKEND=sdl2 print-cflags prints (none of them
#      -fPIC: the Vita's loader takes no GOT, docs/adr/1430-*.md), and linked
#      with the runtime and SDL2, the libraries SDL2's sdl2-config names
#      static (vitaGL and the system stubs) into build/vita-sdl2/NAME/NAME.elf.
#      Every compile and the link must print nothing. QBooster's own code, the
#      program's objects and the runtime, goes through scripts/vita-fp-check.sh
#      (no fused multiply-add, no NEON floating-point arithmetic, scalar double
#      arithmetic present so the check is not vacuous) and must hold the write
#      of the FPSCR that puts the program thread in IEEE mode; and the linked
#      program, the libraries' code included, holds no fused multiply-add;
#   3. vita-elf-create, vita-make-fself (a safe eboot.bin), vita-mksfoex and
#      vita-pack-vpk: build/vita-sdl2/NAME.vpk, one file holding eboot.bin,
#      sce_sys/param.sfo (and icon0.png) and each --data directory.
#
# Environment: WERROR (passed to make), QBOOSTER_JOBS (parallel compiles,
# default: the number of CPUs), QBOOSTER_COMPILE_TIMEOUT (seconds per step,
# default 1800).
set -uo pipefail

ROOT=$(cd "$(dirname "$0")/.." && pwd -P)
# shellcheck source=scripts/native-app-lib.sh
. "$ROOT/scripts/native-app-lib.sh"
COMPILE_TIMEOUT=${QBOOSTER_COMPILE_TIMEOUT:-1800}
JOBS=${QBOOSTER_JOBS:-$(nproc 2>/dev/null || echo 1)}
VBUILD=build/vita-sdl2

die() { echo "vita-app: $*" >&2; exit 2; }
usage="usage: $0 --title-id ID [--name NAME] [--title TITLE] [--icon FILE.png] [--data DIR]... [--arg ARG]... PROGRAM.c"

name='' title='' tid='' icon='' data=() args=()
while [ $# -gt 0 ]; do
    case $1 in
    --title-id) [ $# -ge 2 ] || die "--title-id needs an ID"; tid=$2; shift ;;
    --name) [ $# -ge 2 ] || die "--name needs a name"; name=$2; shift ;;
    --title) [ $# -ge 2 ] || die "--title needs a title"; title=$2; shift ;;
    --icon) [ $# -ge 2 ] || die "--icon needs a file"; [ -f "$2" ] || die "no file $2"
        icon=$(cd "$(dirname "$2")" && pwd -P)/$(basename "$2"); shift ;;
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
[ -n "$name" ] || name=$(basename "$src" .c)
case $name in
'' | *[!A-Za-z0-9_-]*) die "an app name is letters, digits, '_' and '-', not '$name'" ;;
esac
[ -n "$title" ] || title=$name
BIN=$VITASDK/bin

cd "$ROOT" || exit 2
mkdir -p "$VBUILD"
mk=(make --no-print-directory -s TARGET=vita BACKEND=sdl2)
timeout "$COMPILE_TIMEOUT" "${mk[@]}" -j "$JOBS" all >"$VBUILD/make.log" 2>&1 ||
    { tail -n 30 "$VBUILD/make.log" >&2; die "make TARGET=vita BACKEND=sdl2 failed"; }
CC=$("${mk[@]}" print-cc)
CFLAGS=$("${mk[@]}" print-cflags)
LIBS=$("${mk[@]}" print-libs)
case " $CFLAGS " in
*" -fPIC "* | *" -fpic "* | *" -fPIE "* | *" -fpie "*) die "the flags make the code position-independent: the Vita's loader takes no GOT" ;;
esac
work=$ROOT/$VBUILD/$name
rm -rf "$work"
mkdir -p "$work/obj"

native_write_app_c "$work/app.c" "$name" "${args[@]}" || die "cannot write the app's name and arguments"
# shellcheck disable=SC2086 # CFLAGS is a word list
timeout 120 "$CC" $CFLAGS -c -o "$work/app.o" "$work/app.c" </dev/null >"$work/cc.log" 2>&1 ||
    { tail -n 30 "$work/cc.log" >&2; die "the app's name compile failed"; }
[ ! -s "$work/cc.log" ] || { head -n 30 "$work/cc.log" >&2; die "the compiler printed diagnostics"; }

# the program's parts in parallel, then the link; -Wl,-q keeps the relocations
# vita-elf-create reads
link_program() {
    # shellcheck disable=SC2086 # CFLAGS and LIBS are word lists
    timeout "$COMPILE_TIMEOUT" scripts/cc-program.sh -j "$JOBS" --objdir "$work/obj" "$work/$name.elf" "$src" "$CC" $CFLAGS \
        -Iruntime/core -- "$work/app.o" -Wl,-q $LIBS -lstdc++ -lm "$@" </dev/null >"$work/program.log" 2>&1 ||
        { tail -n 30 "$work/program.log" >&2; die "the C compile of $src or the link failed"; }
    [ ! -s "$work/program.log" ] || { head -n 30 "$work/program.log" >&2; die "the compiler or the linker printed diagnostics"; }
}
link_program

# QBooster's own code, the program's objects and the runtime: no fused
# multiply-add, no NEON floating point, and the IEEE mode on the program thread
scripts/vita-fp-check.sh "$BIN/arm-vita-eabi-objdump" "$work"/obj/*.o "$VBUILD/libqbrt.a" ||
    die "the program's and the runtime's floating-point check failed"
fpscr=$("$BIN/arm-vita-eabi-objdump" -d "$VBUILD/libqbrt.a" | grep -cE $'\tvmsr\tfpscr, ')
[ "$fpscr" -gt 0 ] || die "the runtime never sets the FPSCR: the program thread's IEEE mode is missing"

# and no fused multiply-add anywhere in the linked program, the libraries it
# links (SDL2, vitaGL, newlib's libm) included; their NEON code (graphics and
# audio conversion, not the program's arithmetic) is outside the check above
"$BIN/arm-vita-eabi-objdump" -d "$work/$name.elf" >"$work/all.dis" || die "objdump failed on the linked program"
fused=$(grep -cE $'\tvf(n)?m[as](\t|\\.)' "$work/all.dis")
[ "$fused" = 0 ] || die "the linked program holds $fused fused multiply-add instructions"
rm -f "$work/all.dis"

# vita-elf-create appends its SCE data to the end of the first segment, and the
# linker starts the data segment at the next 64 KiB boundary: a program whose
# code ends within 4312 bytes of that boundary fails with "segment 1 overlaps"
# (the same ELF layout at any other size links). 8 KiB of read-only padding
# moves the end by 8 KiB, which puts the next boundary 56 KiB or more away.
if ! "$BIN/vita-elf-create" "$work/$name.elf" "$work/$name.velf" </dev/null >"$work/velf.log" 2>&1; then
    grep -q 'segment 1 overlaps' "$work/velf.log" || { tail -n 30 "$work/velf.log" >&2; die "vita-elf-create failed"; }
    echo "vita-app: the code ends too near a segment boundary for vita-elf-create; relinking with 8 KiB of padding" >&2
    printf '%s\n' 'const char qbrt_vita_pad[8192] = {1};' >"$work/pad.c"
    # shellcheck disable=SC2086 # CFLAGS is a word list
    timeout 120 "$CC" $CFLAGS -c -o "$work/pad.o" "$work/pad.c" </dev/null >"$work/cc.log" 2>&1 ||
        { tail -n 30 "$work/cc.log" >&2; die "the padding compile failed"; }
    link_program "$work/pad.o" -Wl,-u,qbrt_vita_pad
    "$BIN/vita-elf-create" "$work/$name.elf" "$work/$name.velf" </dev/null >"$work/velf.log" 2>&1 ||
        { tail -n 30 "$work/velf.log" >&2; die "vita-elf-create failed after padding"; }
fi
"$BIN/vita-make-fself" -s "$work/$name.velf" "$work/eboot.bin" </dev/null >"$work/fself.log" 2>&1 ||
    { tail -n 30 "$work/fself.log" >&2; die "vita-make-fself failed"; }
"$BIN/vita-mksfoex" -s "TITLE_ID=$tid" "$title" "$work/param.sfo" </dev/null >"$work/sfo.log" 2>&1 ||
    { tail -n 30 "$work/sfo.log" >&2; die "vita-mksfoex failed"; }

pack=("$BIN/vita-pack-vpk" -s "$work/param.sfo" -b "$work/eboot.bin")
[ -z "$icon" ] || pack+=(-a "$icon=sce_sys/icon0.png")
if [ ${#data[@]} -gt 0 ]; then
    mkdir -p "$work/vpk"
    for d in "${data[@]}"; do
        cp -RL "$d" "$work/vpk/" || die "cannot copy $d"
        pack+=(-a "$work/vpk/$(basename "$d")=$(basename "$d")")
    done
fi
rm -f "$VBUILD/$name.vpk"
"${pack[@]}" "$VBUILD/$name.vpk" </dev/null >"$work/vpk.log" 2>&1 ||
    { tail -n 30 "$work/vpk.log" >&2; die "vita-pack-vpk failed"; }
[ -s "$VBUILD/$name.vpk" ] || die "vita-pack-vpk wrote no $VBUILD/$name.vpk"
echo "$ROOT/$VBUILD/$name.vpk"
