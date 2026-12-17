#!/usr/bin/env bash
# Pack a program built with BACKEND=sdl2 in the Steam Runtime SDK image into a
# tarball that runs on SteamOS (Steam Deck) with no other libraries
# (docs/adr/1380-*.md).
#
# usage: QBOOSTER_DEV_TARGET=steamrt scripts/dev.sh env \
#            PKG_CONFIG_PATH=$PWD/build/steamdeck/sdl2/lib/pkgconfig \
#            scripts/steamdeck-pack.sh --name NAME [--arg ARG ...] PROGRAM
#
# PROGRAM is linked against the SDL2 of scripts/steamdeck-sdl2.sh, which is
# the one bundled.
#
# Writes build/steamdeck/NAME/ and build/steamdeck/NAME-steamdeck-x86_64.tar.gz,
# which unpacks to NAME/:
#   NAME          the program
#   NAME.sh       tools/steamdeck/launch.sh: puts lib/ first on the library
#                 path and runs NAME with NAME.args before its own arguments
#   NAME.args     each --arg, one per line
#   lib/          libSDL2-2.0.so.0 and SDL2's licence
#
# Then checks the result: every library NAME and the bundled SDL2 need is
# either bundled or one of glibc's (libc, libm, libdl, libpthread, librt,
# the dynamic loader), and no symbol needs a glibc newer than the image's.
# Any other dependency fails the pack.
set -euo pipefail

ROOT=$(cd "$(dirname "$0")/.." && pwd -P)
die() { echo "steamdeck-pack: $*" >&2; exit 2; }

NAME=
ARGS=()
while [ $# -gt 0 ]; do
    case $1 in
    --name) NAME=${2:?}; shift 2 ;;
    --arg) ARGS+=("${2:?}"); shift 2 ;;
    -*) die "usage: $0 --name NAME [--arg ARG ...] PROGRAM" ;;
    *) break ;;
    esac
done
[ -n "$NAME" ] && [ $# -eq 1 ] || die "usage: $0 --name NAME [--arg ARG ...] PROGRAM"
PROG=$1
[ -x "$PROG" ] || die "no program $PROG"

sdl=$(pkg-config --variable=libdir sdl2)/libSDL2-2.0.so.0
licence=$(pkg-config --variable=prefix sdl2)/LICENSE-SDL2.txt
[ -e "$sdl" ] && [ -f "$licence" ] ||
    die "no SDL2 from scripts/steamdeck-sdl2.sh: set PKG_CONFIG_PATH=$ROOT/build/steamdeck/sdl2/lib/pkgconfig"

OUT="$ROOT/build/steamdeck"
DIR="$OUT/$NAME"
TAR="$OUT/$NAME-steamdeck-x86_64.tar.gz"
rm -rf "$DIR" "$TAR"
mkdir -p "$DIR/lib"
cp "$PROG" "$DIR/$NAME"
cp "$ROOT/tools/steamdeck/launch.sh" "$DIR/$NAME.sh"
chmod 755 "$DIR/$NAME" "$DIR/$NAME.sh"
: >"$DIR/$NAME.args"
for a in ${ARGS[@]+"${ARGS[@]}"}; do printf '%s\n' "$a" >>"$DIR/$NAME.args"; done
cp -L "$sdl" "$DIR/lib/libSDL2-2.0.so.0"
chmod 644 "$DIR/lib/libSDL2-2.0.so.0"
cp "$licence" "$DIR/lib/LICENSE-SDL2.txt"

# glibc's own version: the newest GLIBC_ symbol version any file may need
glibc=$(getconf GNU_LIBC_VERSION | awk '{print $2}')
fail=0
for f in "$DIR/$NAME" "$DIR/lib/libSDL2-2.0.so.0"; do
    while read -r lib; do
        case $lib in
        libc.so.6 | libm.so.6 | libdl.so.2 | libpthread.so.0 | librt.so.1 | ld-linux-x86-64.so.2) ;;
        libSDL2-2.0.so.0) [ -e "$DIR/lib/$lib" ] || { echo "steamdeck-pack: ${f##*/} needs $lib, not bundled" >&2; fail=1; } ;;
        *) echo "steamdeck-pack: ${f##*/} needs $lib, which is neither bundled nor glibc's" >&2; fail=1 ;;
        esac
    done < <(readelf -d "$f" | sed -n 's/.*(NEEDED).*\[\(.*\)\]/\1/p')
    newest=$(objdump -T "$f" | grep -o 'GLIBC_[0-9.]*' | sed 's/GLIBC_//' | sort -V | tail -n 1)
    echo "steamdeck-pack: ${f##*/} needs glibc $newest or newer (image: $glibc)"
    [ "$(printf '%s\n%s\n' "$newest" "$glibc" | sort -V | tail -n 1)" = "$glibc" ] ||
        { echo "steamdeck-pack: ${f##*/} needs glibc $newest, newer than the image's $glibc" >&2; fail=1; }
done
[ "$fail" = 0 ] || exit 1

tar -C "$OUT" --owner=0 --group=0 --numeric-owner -czf "$TAR" "$NAME"
echo "steamdeck-pack: $TAR ($(du -k "$TAR" | cut -f1) KB): SDL $(pkg-config --modversion sdl2), glibc $glibc"
