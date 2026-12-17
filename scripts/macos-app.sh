#!/usr/bin/env bash
# SSS as a self-contained, unsigned macOS app, zipped for download
# (docs/adr/1462-*.md). macOS with Xcode's command line tools and CMake.
#
# usage: scripts/macos-app.sh [--min VERSION]
#
#   --min   the deployment target (LSMinimumSystemVersion), default 11.0, the
#           first macOS for arm64
#
# Builds for this machine's architecture (uname -m), in build/macos/ARCH:
#   1. SDL2 from its release source (pinned below with its SHA-256, checked before
#      it is unpacked) as a shared library, in sdl2/, kept while its stamp
#      (release, arch, deployment target, Xcode) is unchanged; its install name is
#      its path there, so the unbundled build in sss-game/ runs as it is;
#   2. the runtime with BACKEND=sdl2 against that SDL2 (PKG_CONFIG_PATH), and SSS's
#      game with scripts/sss-game.sh (sss-game/; its --version and --help are
#      checked against the qb64pe build's there), all with MACOSX_DEPLOYMENT_TARGET;
#   3. SSS.app: Contents/MacOS/sss, Contents/Frameworks/libSDL2-2.0.0.dylib (its
#      install name @rpath/..., the program's only rpath @executable_path/../Frameworks),
#      Contents/Resources with SDL2's and SSS's licences, Info.plist (bundle ID
#      org.qbooster.sss) and PkgInfo. SSS embeds its data ($EMBED) and has no icon.
#      The library and the app are signed ad hoc (codesign -s -): arm64 macOS runs
#      no code without a valid signature, and install_name_tool voids the linker's;
#   4. SSS-macos-ARCH.zip, written by ditto -c -k --keepParent.
# It fails if the program or the library names a library outside the bundle other
# than /usr/lib/ and /System/Library/ (otool -L), or keeps another rpath.
# scripts/macos-app-test.sh unpacks the zip and launches the app.
#
# Prints the zip's path on its last stdout line.
# Environment: SSS_DIR (scripts/fetch-sss.sh), QBOOSTER_MACOS_DIR (default build/macos).
set -euo pipefail

SDL_VERSION=2.32.10
SDL_SHA256=5f5993c530f084535c65a6879e9b26ad441169b3e25d789d83287040a9ca5165
SDL_URL=https://github.com/libsdl-org/SDL/releases/download/release-$SDL_VERSION/SDL2-$SDL_VERSION.tar.gz
SDL_LIB=libSDL2-2.0.0.dylib
BUNDLE_ID=org.qbooster.sss

ROOT=$(cd "$(dirname "$0")/.." && pwd -P)
die() { echo "macos-app: $*" >&2; exit 2; }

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
STAMP="SDL2 $SDL_VERSION $SDL_SHA256 $ARCH $MIN $XCODE"

# 1. SDL2
if [ -f "$SDL/lib/$SDL_LIB" ] && [ "$(cat "$SDL/stamp" 2>/dev/null)" = "$STAMP" ]; then
    echo "macos-app: $SDL is current ($STAMP)" >&2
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
        -DCMAKE_BUILD_TYPE=Release -DSDL_SHARED=ON -DSDL_STATIC=OFF -DSDL_TEST=OFF -DCMAKE_INSTALL_PREFIX="$SDL" -DCMAKE_INSTALL_NAME_DIR="$SDL/lib" \
        </dev/null >"$TOP/sdl2-cmake.log" 2>&1 || { tail -n 40 "$TOP/sdl2-cmake.log" >&2; die "cmake configure failed"; }
    timeout 1800 cmake --build "$BLD" -j "$(sysctl -n hw.ncpu)" </dev/null >"$TOP/sdl2-build.log" 2>&1 ||
        { tail -n 40 "$TOP/sdl2-build.log" >&2; die "the SDL2 build failed"; }
    timeout 300 cmake --install "$BLD" </dev/null >"$TOP/sdl2-install.log" 2>&1 ||
        { tail -n 40 "$TOP/sdl2-install.log" >&2; die "cmake --install failed"; }
    [ -f "$SDL/lib/$SDL_LIB" ] && [ -f "$SDL/lib/pkgconfig/sdl2.pc" ] || die "$SDL lacks lib/$SDL_LIB or lib/pkgconfig/sdl2.pc"
    cp "$SRC/LICENSE.txt" "$SDL/LICENSE-SDL2.txt"
    rm -rf "$SRC" "$BLD"
    printf '%s\n' "$STAMP" >"$SDL/stamp"
    echo "macos-app: built SDL2 $SDL_VERSION for $ARCH (macOS $MIN) in $SDL" >&2
fi

# 2. the runtime and SSS against it
cd "$ROOT"
export PKG_CONFIG_PATH=$SDL/lib/pkgconfig${PKG_CONFIG_PATH:+:$PKG_CONFIG_PATH}
timeout 600 make --no-print-directory -s build/qbooster </dev/null >/dev/null || die "make build/qbooster failed"
SSS_GAME_OUT=$TOP/sss-game timeout 3600 make --no-print-directory BUILD="$TOP/rt" BACKEND=sdl2 WERROR=1 sss-game </dev/null ||
    die "make sss-game failed"
EXE=$TOP/sss-game/sss
[ -x "$EXE" ] || die "no $EXE"
SSS=${SSS_DIR:+$(SSS_DIR=$SSS_DIR scripts/fetch-sss.sh | tail -n 1)}
[ -n "$SSS" ] || SSS=$(scripts/fetch-sss.sh | tail -n 1)
VERSION=$(tr -d '[:space:]' <"$SSS/VERSION")
[ -n "$VERSION" ] || die "no version in $SSS/VERSION"

# 3. SSS.app
APP=$TOP/SSS.app
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Frameworks" "$APP/Contents/Resources"
cp "$EXE" "$APP/Contents/MacOS/sss"
cp "$SDL/lib/$SDL_LIB" "$APP/Contents/Frameworks/$SDL_LIB"
chmod u+w "$APP/Contents/Frameworks/$SDL_LIB"
cp "$SDL/LICENSE-SDL2.txt" "$APP/Contents/Resources/LICENSE-SDL2.txt"
[ ! -f "$SSS/LICENSE" ] || cp "$SSS/LICENSE" "$APP/Contents/Resources/LICENSE-SSS.txt"

BIN=$APP/Contents/MacOS/sss
LIB=$APP/Contents/Frameworks/$SDL_LIB
# install_name_tool warns that each change voids the signature; codesign below signs again
install_name_tool -id "@rpath/$SDL_LIB" "$LIB"
linked=$(otool -L "$BIN" | awk 'NR > 1 && /libSDL2/ { print $1 }')
[ -n "$linked" ] || die "$EXE does not link SDL2 (otool -L)"
[ "$linked" = "@rpath/$SDL_LIB" ] || install_name_tool -change "$linked" "@rpath/$SDL_LIB" "$BIN"
for f in "$BIN" "$LIB"; do
    for r in $(otool -l "$f" | awk '/cmd LC_RPATH/ { getline; getline; print $2 }'); do
        install_name_tool -delete_rpath "$r" "$f"
    done
done
install_name_tool -add_rpath @executable_path/../Frameworks "$BIN"

cat >"$APP/Contents/Info.plist" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
	<key>CFBundleDevelopmentRegion</key><string>en</string>
	<key>CFBundleDisplayName</key><string>SSS</string>
	<key>CFBundleExecutable</key><string>sss</string>
	<key>CFBundleIdentifier</key><string>$BUNDLE_ID</string>
	<key>CFBundleInfoDictionaryVersion</key><string>6.0</string>
	<key>CFBundleName</key><string>SSS</string>
	<key>CFBundlePackageType</key><string>APPL</string>
	<key>CFBundleShortVersionString</key><string>$VERSION</string>
	<key>CFBundleVersion</key><string>$VERSION</string>
	<key>LSApplicationCategoryType</key><string>public.app-category.arcade-games</string>
	<key>LSMinimumSystemVersion</key><string>$MIN</string>
	<key>NSPrincipalClass</key><string>NSApplication</string>
</dict>
</plist>
EOF
plutil -lint "$APP/Contents/Info.plist" >/dev/null || die "the Info.plist does not parse"
printf 'APPL????' >"$APP/Contents/PkgInfo"

timeout 120 codesign --force --sign - --timestamp=none "$LIB" </dev/null >"$TOP/sign.log" 2>&1 ||
    { cat "$TOP/sign.log" >&2; die "codesign of $SDL_LIB failed"; }
timeout 120 codesign --force --sign - --timestamp=none "$APP" </dev/null >>"$TOP/sign.log" 2>&1 ||
    { cat "$TOP/sign.log" >&2; die "codesign of SSS.app failed"; }
timeout 120 codesign --verify --deep --strict "$APP" </dev/null >>"$TOP/sign.log" 2>&1 ||
    { cat "$TOP/sign.log" >&2; die "SSS.app's signature does not verify"; }

# nothing outside the bundle but the system's libraries
bad=0
for f in "$BIN" "$LIB"; do
    while read -r dep; do
        case $dep in
        "@rpath/$SDL_LIB" | /usr/lib/* | /System/Library/*) ;;
        *) echo "macos-app: ${f#"$APP"/} links $dep" >&2; bad=1 ;;
        esac
    done < <(otool -L "$f" | awk 'NR > 1 { print $1 }')
done
rpaths=$(otool -l "$BIN" "$LIB" | awk '/cmd LC_RPATH/ { getline; getline; print $2 }')
[ "$rpaths" = @executable_path/../Frameworks ] || { echo "macos-app: rpaths: $rpaths" >&2; bad=1; }
[ "$bad" = 0 ] || die "SSS.app is not self-contained"

# 4. the zip
ZIP=$TOP/SSS-macos-$ARCH.zip
rm -f "$ZIP"
(cd "$TOP" && timeout 300 ditto -c -k --keepParent SSS.app "$ZIP") </dev/null || die "ditto failed"
{
    echo "### SSS.app ($ARCH, macOS $MIN or later)"
    echo
    echo '```'
    echo "SDL2 $SDL_VERSION; SSS $VERSION; $XCODE"
    otool -L "$BIN" "$LIB"
    otool -l "$BIN" | awk '/LC_BUILD_VERSION/ { f = 1 } f && /minos/ { print "minos " $2; exit }'
    ls -l "$ZIP"
    echo '```'
} | tee -a "${GITHUB_STEP_SUMMARY:-/dev/null}" >&2
echo "$ZIP"
