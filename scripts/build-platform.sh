#!/usr/bin/env bash
# Resolves the platform and toolchain a build reports, as KEY=value lines (docs/adr/1486-*.md):
#
#   scripts/build-platform.sh         print BUILD_OS, BUILD_ARCH, BUILD_TARGET and BUILD_CC
#   scripts/build-platform.sh --cc    print only the BUILD_CC value
#
#   BUILD_OS      windows, linux, macos, ios, android, web, switch, vita, wiiu or steamdeck
#   BUILD_ARCH    x86_64, arm64, x86, armv7, ppc or wasm32
#   BUILD_TARGET  the artifact or flavour (table below); `host` for a build with no target
#   BUILD_CC      qbooster-<12 characters of this checkout's commit>, plus -dirty when tracked
#                 files differ from the commit
#
# The target comes from QBOOSTER_BUILD_TARGET (default host). The target fixes the OS and, but
# for the host kinds, the architecture:
#
#   host                 this machine's OS and architecture
#   libretro             this machine's OS and architecture (a core built and tested here)
#   sss-macos            macos, this machine's architecture
#   sss-linux-x86_64     steamdeck, x86_64 (the Steam Deck tarball, the only Linux artifact)
#   sss-windows-x86_64   windows, x86_64
#   sss-apk              android, the ABI's architecture: QBOOSTER_BUILD_ARCH must be arm64 or x86_64
#   sss-ios              ios, arm64
#   web-jspi, web-asyncify   web, wasm32
#   sss-switch, sss-switch-native   switch, arm64
#   sss-vita, sss-vita-native       vita, armv7
#   sss-wiiu             wiiu, ppc
#
# QBOOSTER_BUILD_OS, QBOOSTER_BUILD_ARCH and QBOOSTER_BUILD_CC, when set, replace the derived
# value (a value outside the sets above is an error, as is an unknown target), so a container,
# which has no git access to the checkout, receives BUILD_CC from scripts/dev.sh. None of these
# values is a secret.
set -uo pipefail

ROOT=$(cd "$(dirname "$0")/.." && pwd -P)
die() { echo "build-platform: $*" >&2; exit 2; }

OS_SET=' windows linux macos ios android web switch vita wiiu steamdeck '
ARCH_SET=' x86_64 arm64 x86 armv7 ppc wasm32 '

host_os() {
    case "$(uname -s)" in
    Linux) echo linux ;;
    Darwin) echo macos ;;
    MINGW* | MSYS* | CYGWIN*) echo windows ;;
    *) die "cannot map the host OS '$(uname -s)'; set QBOOSTER_BUILD_OS" ;;
    esac
}

host_arch() {
    case "$(uname -m)" in
    x86_64 | amd64) echo x86_64 ;;
    arm64 | aarch64) echo arm64 ;;
    i[3-6]86) echo x86 ;;
    armv7*) echo armv7 ;;
    ppc | powerpc | ppc64 | ppc64le) echo ppc ;;
    *) die "cannot map the host architecture '$(uname -m)'; set QBOOSTER_BUILD_ARCH" ;;
    esac
}

cc_value() {
    if [ -n "${QBOOSTER_BUILD_CC:-}" ]; then
        printf '%s' "$QBOOSTER_BUILD_CC"
        return
    fi
    local sha dirty=
    sha=$(git -C "$ROOT" rev-parse --short=12 HEAD 2>/dev/null) || sha=unknown
    if [ "$sha" != unknown ] && [ -n "$(git -C "$ROOT" status --porcelain --untracked-files=no 2>/dev/null)" ]; then
        dirty=-dirty
    fi
    printf 'qbooster-%s%s' "$sha" "$dirty"
}

case "${1:-}" in
--cc)
    echo "$(cc_value)"
    exit 0
    ;;
'') ;;
*) die "usage: build-platform.sh [--cc]" ;;
esac

target=${QBOOSTER_BUILD_TARGET:-host}
case "$target" in
host | libretro) os=$(host_os) arch=$(host_arch) ;;
sss-macos) os=macos arch=$(host_arch) ;;
sss-linux-x86_64) os=steamdeck arch=x86_64 ;;
sss-windows-x86_64) os=windows arch=x86_64 ;;
sss-apk)
    os=android
    arch=${QBOOSTER_BUILD_ARCH:-}
    case "$arch" in arm64 | x86_64) ;; *) die "sss-apk needs QBOOSTER_BUILD_ARCH arm64 or x86_64, not '$arch'" ;; esac
    ;;
sss-ios) os=ios arch=arm64 ;;
web-jspi | web-asyncify) os=web arch=wasm32 ;;
sss-switch | sss-switch-native) os=switch arch=arm64 ;;
sss-vita | sss-vita-native) os=vita arch=armv7 ;;
sss-wiiu) os=wiiu arch=ppc ;;
*) die "unknown QBOOSTER_BUILD_TARGET '$target'" ;;
esac
os=${QBOOSTER_BUILD_OS:-$os}
arch=${QBOOSTER_BUILD_ARCH:-$arch}
case "$OS_SET" in *" $os "*) ;; *) die "BUILD_OS '$os' is not one of:$OS_SET" ;; esac
case "$ARCH_SET" in *" $arch "*) ;; *) die "BUILD_ARCH '$arch' is not one of:$ARCH_SET" ;; esac

printf 'BUILD_OS=%s\nBUILD_ARCH=%s\nBUILD_TARGET=%s\nBUILD_CC=%s\n' "$os" "$arch" "$target" "$(cc_value)"
