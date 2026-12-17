#!/usr/bin/env bash
# Build SDL2 from source as static libraries for an iOS SDK, for make TARGET=ios
# (docs/adr/1073-*.md). macOS with Xcode and CMake only.
#
# usage: scripts/ios-sdl2.sh [--sdk iphonesimulator|iphoneos] [--arch ARCH] [--min VERSION]
#
#   --sdk   iphonesimulator (default) or iphoneos
#   --arch  arm64 (default)
#   --min   the deployment target, default 14.0 (as make TARGET=ios's IOS_MIN)
#
# The release is pinned below with its SHA-256; the tarball is checked before it
# is unpacked. The prefix, build/ios/sdl2/SDK-ARCH, holds include/SDL2,
# lib/libSDL2.a, lib/libSDL2main.a (SDL's UIKit main) and bin/sdl2-config, which
# finds the prefix from its own place, so the prefix may be restored from a cache.
# A prefix whose stamp names the same release, SDK, arch, deployment target and
# Xcode is kept. Prints the prefix on its last stdout line.
#
# Environment: QBOOSTER_IOS_SDL2_DIR (default build/ios/sdl2).
set -euo pipefail

SDL_VERSION=2.32.10
SDL_SHA256=5f5993c530f084535c65a6879e9b26ad441169b3e25d789d83287040a9ca5165
SDL_URL=https://github.com/libsdl-org/SDL/releases/download/release-$SDL_VERSION/SDL2-$SDL_VERSION.tar.gz

ROOT=$(cd "$(dirname "$0")/.." && pwd -P)
die() { echo "ios-sdl2: $*" >&2; exit 2; }

SDK=iphonesimulator ARCH=arm64 MIN=14.0
while [ $# -gt 0 ]; do
    case $1 in
    --sdk) SDK=${2:?}; shift ;;
    --arch) ARCH=${2:?}; shift ;;
    --min) MIN=${2:?}; shift ;;
    *) die "usage: $0 [--sdk iphonesimulator|iphoneos] [--arch ARCH] [--min VERSION]" ;;
    esac
    shift
done
case $SDK in iphonesimulator | iphoneos) ;; *) die "--sdk must be iphonesimulator or iphoneos" ;; esac
[ "$(uname -s)" = Darwin ] || die "needs macOS with Xcode"
command -v cmake >/dev/null || die "needs cmake"

TOP=${QBOOSTER_IOS_SDL2_DIR:-$ROOT/build/ios/sdl2}
PREFIX=$TOP/$SDK-$ARCH
XCODE=$(xcodebuild -version </dev/null | tr '\n' ' ')
STAMP="SDL2 $SDL_VERSION $SDL_SHA256 $SDK $ARCH $MIN $XCODE"
if [ -x "$PREFIX/bin/sdl2-config" ] && [ "$(cat "$PREFIX/stamp" 2>/dev/null)" = "$STAMP" ]; then
    echo "ios-sdl2: $PREFIX is current ($STAMP)" >&2
    echo "$PREFIX"
    exit 0
fi

mkdir -p "$TOP/dl"
TARBALL=$TOP/dl/SDL2-$SDL_VERSION.tar.gz
if [ ! -f "$TARBALL" ]; then
    timeout 300 curl -fsSL --retry 3 -o "$TARBALL.part" "$SDL_URL" </dev/null
    mv "$TARBALL.part" "$TARBALL"
fi
got=$(shasum -a 256 "$TARBALL" | cut -d' ' -f1)
[ "$got" = "$SDL_SHA256" ] || { rm -f "$TARBALL"; die "SHA-256 of SDL2-$SDL_VERSION.tar.gz is $got, pinned $SDL_SHA256"; }

SRC=$TOP/src-$SDL_VERSION
BLD=$TOP/build-$SDK-$ARCH
rm -rf "$SRC" "$BLD" "$PREFIX"
mkdir -p "$SRC"
tar -xzf "$TARBALL" -C "$SRC" --strip-components 1

timeout 600 cmake -S "$SRC" -B "$BLD" -DCMAKE_SYSTEM_NAME=iOS -DCMAKE_OSX_SYSROOT="$SDK" \
    -DCMAKE_OSX_ARCHITECTURES="$ARCH" -DCMAKE_OSX_DEPLOYMENT_TARGET="$MIN" -DCMAKE_BUILD_TYPE=Release \
    -DSDL_SHARED=OFF -DSDL_STATIC=ON -DSDL_TEST=OFF -DCMAKE_INSTALL_PREFIX="$PREFIX" </dev/null >"$TOP/cmake-$SDK.log" 2>&1 ||
    { tail -n 40 "$TOP/cmake-$SDK.log" >&2; die "cmake configure failed"; }
timeout 1800 cmake --build "$BLD" -j "$(sysctl -n hw.ncpu)" </dev/null >"$TOP/build-$SDK.log" 2>&1 ||
    { tail -n 40 "$TOP/build-$SDK.log" >&2; die "the SDL2 build failed"; }
timeout 300 cmake --install "$BLD" </dev/null >"$TOP/install-$SDK.log" 2>&1 ||
    { tail -n 40 "$TOP/install-$SDK.log" >&2; die "cmake --install failed"; }
[ -x "$PREFIX/bin/sdl2-config" ] && [ -f "$PREFIX/lib/libSDL2.a" ] && [ -f "$PREFIX/lib/libSDL2main.a" ] ||
    die "$PREFIX lacks bin/sdl2-config, lib/libSDL2.a or lib/libSDL2main.a"
rm -rf "$SRC" "$BLD"
printf '%s\n' "$STAMP" >"$PREFIX/stamp"
echo "ios-sdl2: built SDL2 $SDL_VERSION for $SDK $ARCH (iOS $MIN) in $PREFIX" >&2
echo "$PREFIX"
