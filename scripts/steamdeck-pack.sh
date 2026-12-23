#!/usr/bin/env bash
# The Linux x86-64 and Steam Deck download of a program built with BACKEND=sdl2
# in the Steam Runtime SDK image: the program alone, one executable, with SDL2
# linked statically (docs/adr/1380-*.md, docs/adr/1462-*.md).
#
# usage: QBOOSTER_DEV_TARGET=steamrt scripts/dev.sh scripts/steamdeck-pack.sh --name NAME PROGRAM
#
# PROGRAM is linked with the static SDL2 of scripts/steamdeck-sdl2.sh
# (SDL2_CONFIG=$PWD/build/steamdeck/sdl2/bin/sdl2-config).
#
# Writes build/steamdeck/dist/NAME, a copy of PROGRAM, and
# build/steamdeck/NAME-linux-x86_64.tar.gz holding only it (a tar keeps its
# execute permission through the workflow artifact). Fails unless the program
# needs only glibc's libraries (libc, libm, libdl, libpthread, librt, the
# dynamic loader), names no SDL library, and needs no glibc symbol newer than
# the image's. scripts/single-binary-check.sh --os linux then checks the tarball.
set -euo pipefail

ROOT=$(cd "$(dirname "$0")/.." && pwd -P)
die() { echo "steamdeck-pack: $*" >&2; exit 2; }

NAME=
while [ $# -gt 0 ]; do
    case $1 in
    --name) NAME=${2:?}; shift 2 ;;
    -*) die "usage: $0 --name NAME PROGRAM" ;;
    *) break ;;
    esac
done
[ -n "$NAME" ] && [ $# -eq 1 ] || die "usage: $0 --name NAME PROGRAM"
PROG=$1
[ -x "$PROG" ] || die "no program $PROG"

OUT="$ROOT/build/steamdeck"
DIST="$OUT/dist"
TAR="$OUT/$NAME-linux-x86_64.tar.gz"
rm -rf "$DIST" "$TAR"
mkdir -p "$DIST"
cp "$PROG" "$DIST/$NAME"
chmod 755 "$DIST/$NAME"

# glibc's own version: the newest GLIBC_ symbol version the program may need
glibc=$(getconf GNU_LIBC_VERSION | awk '{print $2}')
fail=0
while read -r lib; do
    case $lib in
    libc.so.6 | libm.so.6 | libdl.so.2 | libpthread.so.0 | librt.so.1 | ld-linux-x86-64.so.2) ;;
    *) echo "steamdeck-pack: $NAME needs $lib, which is not glibc's" >&2; fail=1 ;;
    esac
done < <(readelf -d "$DIST/$NAME" | sed -n 's/.*(NEEDED).*\[\(.*\)\]/\1/p')
newest=$(objdump -T "$DIST/$NAME" | grep -o 'GLIBC_[0-9.]*' | sed 's/GLIBC_//' | sort -V | tail -n 1)
echo "steamdeck-pack: $NAME needs glibc $newest or newer (image: $glibc)"
[ "$(printf '%s\n%s\n' "$newest" "$glibc" | sort -V | tail -n 1)" = "$glibc" ] ||
    { echo "steamdeck-pack: $NAME needs glibc $newest, newer than the image's $glibc" >&2; fail=1; }
[ "$fail" = 0 ] || exit 1

tar -C "$DIST" --owner=0 --group=0 --numeric-owner -czf "$TAR" "$NAME"
echo "steamdeck-pack: $TAR ($(du -k "$TAR" | cut -f1) KB): one executable, glibc $newest or newer"
