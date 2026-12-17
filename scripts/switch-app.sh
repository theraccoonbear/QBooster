#!/usr/bin/env bash
# Build a program as a native Nintendo Switch homebrew app (.nro) through the
# sdl2 backend over devkitPro's switch-sdl2 (docs/adr/1383-*.md). Runs in
# devkitPro's devkitA64 image:
#   QBOOSTER_DEV_TARGET=switch scripts/dev.sh scripts/switch-app.sh ...
#
# usage: scripts/switch-app.sh [--name NAME] [--title TITLE] [--author AUTHOR] [--version VERSION]
#                              [--icon FILE.jpg] [--romfs DIR]... [--arg ARG]... PROGRAM.c
#
#   PROGRAM.c        C that qbooster wrote already (scripts/sss-game.sh keeps
#                    build/sss-game/sss.c), its parts beside it if it is split
#   --name NAME      letters, digits, '_' and '-': the .nro's file name and the
#                    app's directory on the SD card, sdmc:/switch/NAME (its
#                    _STARTDIR$, where it keeps its files); default the
#                    program's file name without its extension
#   --title TITLE    the title the homebrew menu shows (default NAME)
#   --author AUTHOR  the author it shows (default QBooster)
#   --version V      the version it shows (default 1.0.0)
#   --icon FILE.jpg  the icon, a 256x256 JPEG (default libnx's default_icon.jpg,
#                    as libnx's switch_rules uses)
#   --romfs DIR      copy DIR (symlinks followed, under its own name) into the
#                    app's RomFS, packed into the .nro; romfs:/ is then the
#                    program's directory, where its relative paths resolve
#   --arg ARG        an argument the app passes the program before any the
#                    launcher gives (the homebrew menu gives none)
#
# Steps:
#   1. the runtime: make TARGET=switch BACKEND=sdl2 (build/switch-sdl2/libqbrt.a);
#   2. the program's C, and the app's name and arguments, compiled with the
#      flags make TARGET=switch BACKEND=sdl2 print-cflags prints, and linked
#      with the runtime, SDL2 and libnx (libnx's switch.specs) into
#      build/switch-sdl2/NAME/NAME.elf. Every compile and the link must print
#      nothing, and neither the program's objects nor the runtime may hold a
#      fused multiply-add instruction (-ffp-contract=off, docs/adr/0002-*.md);
#   3. nacptool and elf2nro: build/switch-sdl2/NAME.nro.
#
# Environment: WERROR (passed to make), QBOOSTER_JOBS (parallel compiles,
# default: the number of CPUs), QBOOSTER_COMPILE_TIMEOUT (seconds per step,
# default 1800).
set -uo pipefail

ROOT=$(cd "$(dirname "$0")/.." && pwd -P)
COMPILE_TIMEOUT=${QBOOSTER_COMPILE_TIMEOUT:-1800}
JOBS=${QBOOSTER_JOBS:-$(nproc 2>/dev/null || echo 1)}
SBUILD=build/switch-sdl2

die() { echo "switch-app: $*" >&2; exit 2; }
usage="usage: $0 [--name NAME] [--title TITLE] [--author AUTHOR] [--version VERSION] [--icon FILE.jpg] [--romfs DIR]... [--arg ARG]... PROGRAM.c"

name='' title='' author=QBooster version=1.0.0 icon='' romfs=() args=()
while [ $# -gt 0 ]; do
    case $1 in
    --name) [ $# -ge 2 ] || die "--name needs a name"; name=$2; shift ;;
    --title) [ $# -ge 2 ] || die "--title needs a title"; title=$2; shift ;;
    --author) [ $# -ge 2 ] || die "--author needs a name"; author=$2; shift ;;
    --version) [ $# -ge 2 ] || die "--version needs a version"; version=$2; shift ;;
    --icon) [ $# -ge 2 ] || die "--icon needs a file"; [ -f "$2" ] || die "no file $2"
        icon=$(cd "$(dirname "$2")" && pwd -P)/$(basename "$2"); shift ;;
    --romfs) [ $# -ge 2 ] || die "--romfs needs a directory"; [ -d "$2" ] || die "no directory $2"
        romfs+=("$(cd "$2" && pwd -P)"); shift ;;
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
[ -n "$name" ] || name=$(basename "$src" .c)
case $name in
'' | *[!A-Za-z0-9_-]*) die "an app name is letters, digits, '_' and '-', not '$name'" ;;
esac
[ -n "$title" ] || title=$name
[ -n "$icon" ] || icon=$DEVKITPRO/libnx/default_icon.jpg
BIN=$DEVKITPRO/devkitA64/bin
TOOLS=$DEVKITPRO/tools/bin

# A C string literal of $1: backslashes and quotes escaped, other bytes as they are.
c_string() {
    local s=${1//\\/\\\\}
    s=${s//\"/\\\"}
    printf '"%s"' "$s"
}

cd "$ROOT" || exit 2
mkdir -p "$SBUILD"
mk=(make --no-print-directory -s TARGET=switch BACKEND=sdl2)
timeout "$COMPILE_TIMEOUT" "${mk[@]}" -j "$JOBS" all >"$SBUILD/make.log" 2>&1 ||
    { tail -n 30 "$SBUILD/make.log" >&2; die "make TARGET=switch BACKEND=sdl2 failed"; }
CC=$("${mk[@]}" print-cc)
CFLAGS=$("${mk[@]}" print-cflags)
LIBS=$("${mk[@]}" print-libs)
work=$ROOT/$SBUILD/$name
rm -rf "$work"
mkdir -p "$work/obj"

{
    echo "/* written by scripts/switch-app.sh: the app's name and arguments (switch_main.c) */"
    echo "const char qbrt_switch_name[] = $(c_string "$name");"
    printf 'const char *const qbrt_switch_args[] = {'
    for a in "${args[@]}"; do
        case $a in *[$'\n\r']*) die "an --arg holds a line break" ;; esac
        printf '%s, ' "$(c_string "$a")"
    done
    echo '0};'
} >"$work/app.c"
# shellcheck disable=SC2086 # CFLAGS is a word list
timeout 120 "$CC" $CFLAGS -c -o "$work/app.o" "$work/app.c" </dev/null >"$work/cc.log" 2>&1 ||
    { tail -n 30 "$work/cc.log" >&2; die "the app's name compile failed"; }
[ ! -s "$work/cc.log" ] || { head -n 30 "$work/cc.log" >&2; die "the compiler printed diagnostics"; }

# the program's parts in parallel, then the link
# shellcheck disable=SC2086 # CFLAGS and LIBS are word lists
timeout "$COMPILE_TIMEOUT" scripts/cc-program.sh -j "$JOBS" --objdir "$work/obj" "$work/$name.elf" "$src" "$CC" $CFLAGS \
    -Iruntime/core -- "$work/app.o" -specs="$DEVKITPRO/libnx/switch.specs" $LIBS </dev/null >"$work/program.log" 2>&1 ||
    { tail -n 30 "$work/program.log" >&2; die "the C compile of $src or the link failed"; }
[ ! -s "$work/program.log" ] || { head -n 30 "$work/program.log" >&2; die "the compiler or the linker printed diagnostics"; }

# no fused multiply-add in QBooster's code: the program's objects and the runtime
"$BIN/aarch64-none-elf-objdump" -d "$work"/obj/*.o "$SBUILD/libqbrt.a" >"$work/ours.dis" || die "objdump failed"
grep -qE '\sfmul\s' "$work/ours.dis" || die "no fmul in the program's and the runtime's code: the check below would prove nothing"
fused=$(grep -cE '\sf(n)?m(add|sub)\s' "$work/ours.dis")
[ "$fused" = 0 ] || die "the program and the runtime hold $fused fused multiply-add instructions"
rm -f "$work/ours.dis"

timeout 120 "$TOOLS/nacptool" --create "$title" "$author" "$version" "$work/$name.nacp" </dev/null >"$work/nacp.log" 2>&1 ||
    { cat "$work/nacp.log" >&2; die "nacptool failed"; }
nroflags=(--icon="$icon" --nacp="$work/$name.nacp")
if [ ${#romfs[@]} -gt 0 ]; then
    mkdir -p "$work/romfs"
    for d in "${romfs[@]}"; do
        cp -RL "$d" "$work/romfs/" || die "cannot copy $d"
    done
    nroflags+=(--romfsdir="$work/romfs")
fi
timeout "$COMPILE_TIMEOUT" "$TOOLS/elf2nro" "$work/$name.elf" "$SBUILD/$name.nro" "${nroflags[@]}" </dev/null \
    >"$work/nro.log" 2>&1 || { tail -n 30 "$work/nro.log" >&2; die "elf2nro failed"; }
[ -s "$SBUILD/$name.nro" ] || die "elf2nro wrote no $SBUILD/$name.nro"
echo "$ROOT/$SBUILD/$name.nro"
