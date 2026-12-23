#!/usr/bin/env bash
# SSS for macOS as one executable with SDL2 linked statically (docs/adr/1462-*.md).
# macOS with Xcode's command line tools and CMake.
#
# usage: scripts/macos-sss.sh [--min VERSION]
#
#   --min   the deployment target, default 11.0, the first macOS for arm64
#
# Builds for this machine's architecture (uname -m), in build/macos/ARCH:
#   1. SDL2 from its release source (pinned below with its SHA-256, checked before
#      it is unpacked; the release the Android, iOS and Steam Deck builds use) as a
#      static library, in sdl2/, kept while its stamp (release, arch, deployment
#      target, Xcode) is unchanged;
#   2. the runtime with BACKEND=sdl2 and SDL2_CONFIG naming that SDL2's sdl2-config,
#      so programs link its --static-libs (libSDL2.a, the system frameworks and
#      libraries), and SSS's game with scripts/sss-game.sh (sss-game/; its --version
#      and --help are checked against the qb64pe build's there), all with
#      MACOSX_DEPLOYMENT_TARGET;
#   3. dist/sss, that executable, and dist/sss-macos-ARCH.zip holding only it (zip
#      keeps its execute permission through the workflow artifact).
# SSS embeds its data ($EMBED), so the executable is all there is, as qb64pe's build
# of SSS is one executable. The linker signs it ad hoc, which arm64 macOS needs to
# run it; nothing else signs it. scripts/single-binary-check.sh then checks that it
# needs nothing but the system's libraries.
#
# Prints the zip's path on its last stdout line.
# Environment: SSS_DIR (scripts/fetch-sss.sh), QBOOSTER_MACOS_DIR (default build/macos).
set -euo pipefail

SDL_VERSION=2.32.10
SDL_SHA256=5f5993c530f084535c65a6879e9b26ad441169b3e25d789d83287040a9ca5165
SDL_URL=https://github.com/libsdl-org/SDL/releases/download/release-$SDL_VERSION/SDL2-$SDL_VERSION.tar.gz

ROOT=$(cd "$(dirname "$0")/.." && pwd -P)
die() { echo "macos-sss: $*" >&2; exit 2; }

MIN=11.0
while [ $# -gt 0 ]; do
    case $1 in
    --min) MIN=${2:?}; shift ;;
    *) die "usage: $0 [--min VERSION]" ;;
    esac
    shift
done
[ "$(uname -s)" = Darwin ] || die "needs macOS"
command -v cmake >/dev/null || die "needs cmake"
ARCH=$(uname -m)
export MACOSX_DEPLOYMENT_TARGET=$MIN

TOP=${QBOOSTER_MACOS_DIR:-$ROOT/build/macos}/$ARCH
SDL=$TOP/sdl2
XCODE=$( (xcodebuild -version 2>/dev/null || pkgutil --pkg-info=com.apple.pkg.CLTools_Executables) </dev/null | tr '\n' ' ')
STAMP="SDL2 $SDL_VERSION $SDL_SHA256 static $ARCH $MIN $XCODE"

# 1. SDL2
if [ -x "$SDL/bin/sdl2-config" ] && [ "$(cat "$SDL/stamp" 2>/dev/null)" = "$STAMP" ]; then
    echo "macos-sss: $SDL is current ($STAMP)" >&2
else
    mkdir -p "$TOP/dl"
    TARBALL=$TOP/dl/SDL2-$SDL_VERSION.tar.gz
    if [ ! -f "$TARBALL" ]; then
        timeout 300 curl -fsSL --retry 3 -o "$TARBALL.part" "$SDL_URL" </dev/null
        mv "$TARBALL.part" "$TARBALL"
    fi
    got=$(shasum -a 256 "$TARBALL" | cut -d' ' -f1)
    [ "$got" = "$SDL_SHA256" ] || { rm -f "$TARBALL"; die "SHA-256 of SDL2-$SDL_VERSION.tar.gz is $got, pinned $SDL_SHA256"; }
    SRC=$TOP/sdl2-src
    BLD=$TOP/sdl2-build
    rm -rf "$SRC" "$BLD" "$SDL"
    mkdir -p "$SRC"
    tar -xzf "$TARBALL" -C "$SRC" --strip-components 1
    timeout 600 cmake -S "$SRC" -B "$BLD" -DCMAKE_OSX_ARCHITECTURES="$ARCH" -DCMAKE_OSX_DEPLOYMENT_TARGET="$MIN" \
        -DCMAKE_BUILD_TYPE=Release -DSDL_SHARED=OFF -DSDL_STATIC=ON -DSDL_TEST=OFF -DCMAKE_INSTALL_PREFIX="$SDL" \
        </dev/null >"$TOP/sdl2-cmake.log" 2>&1 || { tail -n 40 "$TOP/sdl2-cmake.log" >&2; die "cmake configure failed"; }
    timeout 1800 cmake --build "$BLD" -j "$(sysctl -n hw.ncpu)" </dev/null >"$TOP/sdl2-build.log" 2>&1 ||
        { tail -n 40 "$TOP/sdl2-build.log" >&2; die "the SDL2 build failed"; }
    timeout 300 cmake --install "$BLD" </dev/null >"$TOP/sdl2-install.log" 2>&1 ||
        { tail -n 40 "$TOP/sdl2-install.log" >&2; die "cmake --install failed"; }
    [ -x "$SDL/bin/sdl2-config" ] && [ -f "$SDL/lib/libSDL2.a" ] || die "$SDL lacks bin/sdl2-config or lib/libSDL2.a"
    ! ls "$SDL"/lib/*.dylib >/dev/null 2>&1 || die "$SDL has a shared SDL2"
    rm -rf "$SRC" "$BLD"
    printf '%s\n' "$STAMP" >"$SDL/stamp"
    echo "macos-sss: built SDL2 $SDL_VERSION (static) for $ARCH (macOS $MIN) in $SDL" >&2
fi

# 2. the runtime and SSS against it
cd "$ROOT"
timeout 600 make --no-print-directory -s build/qbooster </dev/null >/dev/null || die "make build/qbooster failed"
QBOOSTER_BUILD_TARGET=sss-macos SSS_GAME_OUT=$TOP/sss-game timeout 3600 make --no-print-directory BUILD="$TOP/rt" BACKEND=sdl2 \
    SDL2_CONFIG="$SDL/bin/sdl2-config" WERROR=1 sss-game </dev/null || die "make sss-game failed"
EXE=$TOP/sss-game/sss
[ -x "$EXE" ] || die "no $EXE"

# 3. the executable, and the zip that carries it
DIST=$TOP/dist
ZIP=$DIST/sss-macos-$ARCH.zip
rm -rf "$DIST"
mkdir -p "$DIST"
cp "$EXE" "$DIST/sss"
timeout 120 codesign --verify --strict "$DIST/sss" </dev/null || die "the linker's ad hoc signature does not verify"
(cd "$DIST" && timeout 300 zip -q -X "$ZIP" sss) </dev/null || die "zip failed"
{
    echo "### sss for macOS ($ARCH, macOS $MIN or later), SDL2 $SDL_VERSION linked statically"
    echo
    echo '```'
    echo "$XCODE"
    otool -L "$DIST/sss"
    otool -l "$DIST/sss" | awk '/LC_BUILD_VERSION/ { f = 1 } f && /minos/ { print "minos " $2; exit }'
    codesign -dv "$DIST/sss" 2>&1 | grep -E '^(Signature|CodeDirectory|Format)'
    ls -l "$DIST/sss" "$ZIP"
    echo '```'
} | tee -a "${GITHUB_STEP_SUMMARY:-/dev/null}" >&2
echo "$ZIP"
