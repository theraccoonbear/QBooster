#!/usr/bin/env bash
# Install the Android build toolchain into the android stage of the dev image,
# or the emulator into the android-emu stage (run by
# tools/container/Containerfile; docs/adr/1072-*.md, issue #72).
#
# usage: install-android-image.sh build SDK_ROOT SDL_ROOT
#        install-android-image.sh emulator SDK_ROOT
#
# Every archive comes at an exact version and is checked against the SHA-256
# below before it is unpacked; a changed archive fails the build. The Android
# archives are the ones Google's SDK repository index
# (https://dl.google.com/android/repository/repository2-3.xml and
# sys-img/android/sys-img2-3.xml) lists for these versions; each SHA-256 was
# taken from an archive whose SHA-1 matched the index.
#
# build:    the NDK, the build tools (aapt2, d8, zipalign, apksigner), the
#           platform's android.jar, and SDL2's release source; then SDL2 built
#           with the NDK as libSDL2.so for each ABI in ABIS, into
#           SDL_ROOT/lib/ABI/. No Gradle: scripts/android-build.sh calls the
#           build tools directly.
# emulator: platform-tools (adb), the emulator and the AOSP x86_64 system image
#           of API level 34.
set -euo pipefail

NDK_VERSION=29.0.14206865
NDK_SHA256=4abbbcdc842f3d4879206e9695d52709603e52dd68d3c1fff04b3b5e7a308ecf
BUILD_TOOLS_VERSION=37.0.0
BUILD_TOOLS_SHA256=01af179347cbcd9c208b7f8171f7b21f6dd1d2f85bcd15e88caa51d5d7b86060
PLATFORM=android-36
PLATFORM_SHA256=37607369a28c5b640b3a7998868d45898ebcb777565a0e85f9acf36f29631d2e
SDL_VERSION=2.32.10
SDL_SHA256=5f5993c530f084535c65a6879e9b26ad441169b3e25d789d83287040a9ca5165
PLATFORM_TOOLS_VERSION=37.0.3
PLATFORM_TOOLS_SHA256=214548146cadb2ca3508143d8a1d4be4c59de5bb837253e3ede89ed74cf450d1
EMULATOR_BUILD=16970787
EMULATOR_SHA256=a4405349d8a9c52136ab7861e5331dc40e85574bd91cb8889a298a2ff4c52e26
SYSIMG_API=34
SYSIMG_SHA256=b57f6386af25b0fe5488e77196b43c03778c6760e6f4311611d090391b9cb2b3
ABIS="arm64-v8a x86_64"
# The lowest API level the programs are built for (the NDK's lowest).
MIN_API=21

REPO=https://dl.google.com/android/repository
work=$(mktemp -d)

fetch() { # URL SHA256 FILE
    curl -fsSL --retry 3 -o "$3" "$1"
    printf '%s  %s\n' "$2" "$3" | sha256sum -c -
}

# Unpacks zip $1 and moves its single top directory to $2.
unpack() {
    local tmp top
    tmp=$(mktemp -d "$work/unzip.XXXXXX")
    unzip -q "$1" -d "$tmp"
    top=$(find "$tmp" -mindepth 1 -maxdepth 1)
    [ "$(printf '%s\n' "$top" | wc -l)" = 1 ] && [ -d "$top" ] ||
        { echo "install-android-image: $1 has no single top directory" >&2; exit 1; }
    mkdir -p "$(dirname "$2")"
    mv "$top" "$2"
    rm -rf "$tmp" "$1"
}

case ${1:-} in
build)
    SDK=${2:?usage: install-android-image.sh build SDK_ROOT SDL_ROOT}
    SDL=${3:?usage: install-android-image.sh build SDK_ROOT SDL_ROOT}
    fetch "$REPO/android-ndk-r29-linux.zip" "$NDK_SHA256" "$work/ndk.zip"
    unpack "$work/ndk.zip" "$SDK/ndk/$NDK_VERSION"
    # Not used to build: the debugger and its Python, the host musl toolchain, simpleperf.
    llvm=$SDK/ndk/$NDK_VERSION/toolchains/llvm/prebuilt/linux-x86_64
    rm -rf "$llvm"/lib/liblldb.so* "$llvm"/bin/lldb* "$llvm/python3" "$llvm/musl" "$SDK/ndk/$NDK_VERSION/simpleperf"
    fetch "$REPO/build-tools_r37_linux.zip" "$BUILD_TOOLS_SHA256" "$work/bt.zip"
    unpack "$work/bt.zip" "$SDK/build-tools/$BUILD_TOOLS_VERSION"
    fetch "$REPO/platform-36_r02.zip" "$PLATFORM_SHA256" "$work/platform.zip"
    unpack "$work/platform.zip" "$SDK/platforms/$PLATFORM"
    fetch "https://github.com/libsdl-org/SDL/releases/download/release-$SDL_VERSION/SDL2-$SDL_VERSION.tar.gz" \
        "$SDL_SHA256" "$work/sdl.tar.gz"
    mkdir -p "$SDL"
    tar -xzf "$work/sdl.tar.gz" -C "$SDL" --strip-components=1
    rm -f "$work/sdl.tar.gz"
    # SDL's own Android.mk, as its android-project builds it; the C++ of its
    # HIDAPI driver links the NDK's static libc++, so no libc++_shared.so ships.
    timeout 1800 "$SDK/ndk/$NDK_VERSION/ndk-build" -j "$(nproc)" \
        NDK_PROJECT_PATH="$work/sdl-build" APP_BUILD_SCRIPT="$SDL/Android.mk" \
        APP_ABI="$ABIS" APP_PLATFORM="android-$MIN_API" APP_STL=c++_static \
        NDK_OUT="$work/sdl-build/obj" NDK_LIBS_OUT="$work/sdl-build/libs" </dev/null >"$work/sdl-build.log" 2>&1 ||
        { tail -n 40 "$work/sdl-build.log" >&2; exit 1; }
    for abi in $ABIS; do
        mkdir -p "$SDL/lib/$abi"
        cp "$work/sdl-build/libs/$abi/libSDL2.so" "$SDL/lib/$abi/"
    done
    echo "install-android-image: NDK $NDK_VERSION, build-tools $BUILD_TOOLS_VERSION, $PLATFORM, SDL $SDL_VERSION ($ABIS) in $SDK and $SDL"
    ;;
emulator)
    SDK=${2:?usage: install-android-image.sh emulator SDK_ROOT}
    fetch "$REPO/platform-tools_r$PLATFORM_TOOLS_VERSION-linux.zip" "$PLATFORM_TOOLS_SHA256" "$work/pt.zip"
    unpack "$work/pt.zip" "$SDK/platform-tools"
    fetch "$REPO/emulator-linux_x64-$EMULATOR_BUILD.zip" "$EMULATOR_SHA256" "$work/emu.zip"
    unpack "$work/emu.zip" "$SDK/emulator"
    fetch "$REPO/sys-img/android/x86_64-${SYSIMG_API}_r04.zip" "$SYSIMG_SHA256" "$work/sysimg.zip"
    unpack "$work/sysimg.zip" "$SDK/system-images/android-$SYSIMG_API/default/x86_64"
    echo "install-android-image: platform-tools $PLATFORM_TOOLS_VERSION, emulator build $EMULATOR_BUILD, system image android-$SYSIMG_API default x86_64 in $SDK"
    ;;
*)
    sed -n 5,7p "$0" | sed 's/^# \{0,1\}//' >&2
    exit 2
    ;;
esac
rm -rf "$work"
