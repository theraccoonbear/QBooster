#!/usr/bin/env bash
# Vendors Mbed TLS into third_party/mbedtls/ from its release tarball
# (docs/adr/1505-*.md): the public headers (include/), the library's headers and the
# sources named in third_party/mbedtls/SOURCES.txt (library/), and LICENSE. The tarball is
# fetched from the release URL below and its SHA-256 is checked before anything is
# unpacked; the files written by hand (qbrt_mbedtls_config.h, README.md, SOURCES.txt)
# are left alone.
#
# usage: scripts/vendor-mbedtls.sh [--check]
#   no argument  replace include/, library/ and LICENSE in third_party/mbedtls/
#   --check      unpack to build/vendor-mbedtls/ and diff against third_party/mbedtls/,
#                changing nothing in the tree (exit 1 on any difference)
#
# Updating: change VERSION and SHA256 here (the release's own mbedtls-X.Y.Z-sha256sum.txt
# lists the checksum), run the script, build with make HTTP=mbedtls, link a program that
# makes an HTTPS request and add any new member to SOURCES.txt (the linker map shows which
# archive members a program pulls in), then run the sss-http test.
set -uo pipefail

VERSION=3.6.8
SHA256=bc54b818e87f49c0b3281dd85d24adaede0e63b4e822e3fbd49c005a38b9595b
URL="https://github.com/Mbed-TLS/mbedtls/releases/download/mbedtls-$VERSION/mbedtls-$VERSION.tar.bz2"

ROOT=$(cd "$(dirname "$0")/.." && pwd -P)
DEST="$ROOT/third_party/mbedtls"
WORK="$ROOT/build/vendor-mbedtls"

die() { echo "vendor-mbedtls: $*" >&2; exit 2; }

mode="write"
case "${1:-}" in
    "") ;;
    --check) mode=check ;;
    *) die "usage: scripts/vendor-mbedtls.sh [--check]" ;;
esac

rm -rf "$WORK"
mkdir -p "$WORK/src" "$WORK/out/library"
timeout 300 curl -fsSL --max-time 240 -o "$WORK/mbedtls.tar.bz2" "$URL" </dev/null || die "download failed: $URL"
got=$(sha256sum "$WORK/mbedtls.tar.bz2" | cut -d' ' -f1)
[ "$got" = "$SHA256" ] || die "SHA-256 mismatch for $URL: expected $SHA256, got $got"
tar -xjf "$WORK/mbedtls.tar.bz2" -C "$WORK/src" || die "unpack failed"
SRC="$WORK/src/mbedtls-$VERSION"
[ -d "$SRC/library" ] || die "no library/ in the tarball"

cp -r "$SRC/include" "$WORK/out/include"
cp "$SRC/LICENSE" "$WORK/out/LICENSE"
cp "$SRC"/library/*.h "$WORK/out/library/"
while read -r name; do
    case "$name" in '' | '#'*) continue ;; esac
    [ -f "$SRC/library/$name" ] || die "SOURCES.txt names $name, which the tarball does not have"
    cp "$SRC/library/$name" "$WORK/out/library/$name"
done <"$DEST/SOURCES.txt"

if [ "$mode" = check ]; then
    status=0
    for part in include library LICENSE; do
        diff -r "$WORK/out/$part" "$DEST/$part" >"$WORK/diff.txt" || {
            echo "vendor-mbedtls: $part differs from Mbed TLS $VERSION:" >&2
            head -n 20 "$WORK/diff.txt" >&2
            status=1
        }
    done
    [ "$status" -eq 0 ] && echo "vendor-mbedtls: third_party/mbedtls matches Mbed TLS $VERSION"
    exit "$status"
fi

rm -rf "$DEST/include" "$DEST/library" "$DEST/LICENSE"
cp -r "$WORK/out/include" "$DEST/include"
cp -r "$WORK/out/library" "$DEST/library"
cp "$WORK/out/LICENSE" "$DEST/LICENSE"
echo "vendor-mbedtls: third_party/mbedtls is Mbed TLS $VERSION"
