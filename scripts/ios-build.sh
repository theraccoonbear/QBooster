#!/usr/bin/env bash
# Build an iOS app of one program (docs/adr/1073-*.md): the program's C and the
# runtime built with make TARGET=ios (the sdl2 backend, SDL2 from
# scripts/ios-sdl2.sh), linked into NAME.app with an Info.plist and the given
# data files. macOS with Xcode only.
#
# usage: scripts/ios-build.sh [--sdk iphonesimulator|iphoneos] [--name NAME]
#                             [--bundle-id ID] [-o APP] [--ipa IPA] PROGRAM.bas|PROGRAM.c [DATA ...]
#
#   PROGRAM.bas  translated by build/qbooster (plain `make` builds it) in the
#                .bas file's directory
#   PROGRAM.c    C that qbooster wrote already (scripts/sss-game.sh keeps
#                build/sss-game/sss.c), compiled as it is
#   DATA         files or directories copied into the bundle, which is the
#                program's current directory when it starts (the executable's
#                directory, as on the desktop); $EMBED data is in the program
#   --sdk        iphonesimulator (default) or iphoneos
#   --name NAME  the executable and the app's name (letters, digits, '_' and
#                '-'); default the program's file name without its extension
#   --bundle-id  default org.qbooster.NAME ('_' becomes '-')
#   -o APP       default build/ios/SDK/apps/NAME.app
#   --ipa IPA    also write the app as IPA (Payload/NAME.app, zipped); with
#                --sdk iphoneos only. Unsigned, it is what a sideloading tool
#                such as AltStore or SideStore signs with a free Apple ID
#
# Both compiles must print nothing. A simulator app is signed ad hoc (codesign
# -s -), which is all the simulator asks. A device app (--sdk iphoneos) is
# signed only when QBOOSTER_IOS_IDENTITY names a code-signing identity in the
# keychain and QBOOSTER_IOS_PROFILE a provisioning profile that covers the
# bundle ID and the device (see docs/adr/1073-*.md); without them it is built
# and left unsigned, which proves the device build but does not install.
#
# Environment: QBOOSTER_IOS_IDENTITY, QBOOSTER_IOS_PROFILE, IOS_MIN (default
# 14.0), WERROR (passed to make), QBOOSTER_COMPILE_TIMEOUT (seconds per
# compile, default 900).
set -uo pipefail

ROOT=$(cd "$(dirname "$0")/.." && pwd -P)
COMPILE_TIMEOUT=${QBOOSTER_COMPILE_TIMEOUT:-900}
IOS_MIN=${IOS_MIN:-14.0}
die() { echo "ios-build: $*" >&2; exit 2; }
usage="usage: $0 [--sdk iphonesimulator|iphoneos] [--name NAME] [--bundle-id ID] [-o APP] [--ipa IPA] PROGRAM.bas|PROGRAM.c [DATA ...]"

sdk=iphonesimulator out= name= bid= ipa=
while [ $# -gt 0 ]; do
    case $1 in
    --ipa) [ $# -ge 2 ] || die "$usage"; ipa=$2; shift ;;
    --sdk) [ $# -ge 2 ] || die "$usage"; sdk=$2; shift ;;
    --name) [ $# -ge 2 ] || die "$usage"; name=$2; shift ;;
    --bundle-id) [ $# -ge 2 ] || die "$usage"; bid=$2; shift ;;
    -o) [ $# -ge 2 ] || die "$usage"; out=$2; shift ;;
    -*) die "$usage" ;;
    *) break ;;
    esac
    shift
done
[ $# -ge 1 ] || die "$usage"
case $sdk in
iphonesimulator) platform=iPhoneSimulator ;;
iphoneos) platform=iPhoneOS ;;
*) die "--sdk must be iphonesimulator or iphoneos" ;;
esac
[ -z "$ipa" ] || [ "$sdk" = iphoneos ] || die "--ipa needs --sdk iphoneos"
[ "$(uname -s)" = Darwin ] || die "needs macOS with Xcode"
src=$1
shift
[ -f "$src" ] || die "no file $src"
src=$(cd "$(dirname "$src")" && pwd -P)/$(basename "$src")
data=()
for d in "$@"; do
    [ -e "$d" ] || die "no file or directory $d"
    data+=("$(cd "$(dirname "$d")" && pwd -P)/$(basename "$d")")
done
base=$(basename "$src")
base=${base%.*}
[ -n "$name" ] || name=$base
case $name in '' | *[!A-Za-z0-9_-]*) die "a name is letters, digits, '_' and '-', not '$name'" ;; esac
[ -n "$bid" ] || bid=org.qbooster.$(printf '%s' "$name" | tr _ -)
case $bid in '' | *[!A-Za-z0-9.-]*) die "a bundle ID is letters, digits, '.' and '-', not '$bid'" ;; esac
[ -n "$out" ] || out=$ROOT/build/ios/$sdk/apps/$name.app
case $out in /*) ;; *) out=$PWD/$out ;; esac
case $out in *.app) ;; *) die "-o must name a directory ending in .app" ;; esac

cd "$ROOT" || exit 2
SDL2=$(scripts/ios-sdl2.sh --sdk "$sdk" --min "$IOS_MIN" | tail -n 1) || die "scripts/ios-sdl2.sh failed"
MK=(TARGET=ios IOS_SDK="$sdk" IOS_MIN="$IOS_MIN" IOS_SDL2="$SDL2")
BLD=build/ios/$sdk
mkdir -p "$BLD"
timeout 900 make --no-print-directory -s "${MK[@]}" all </dev/null >"$BLD/make.log" 2>&1 ||
    { tail -n 30 "$BLD/make.log" >&2; die "make TARGET=ios failed"; }
[ ! -s "$BLD/make.log" ] || { head -n 30 "$BLD/make.log" >&2; die "make TARGET=ios printed diagnostics"; }
CC=$(make --no-print-directory -s "${MK[@]}" print-cc)
CFLAGS=$(make --no-print-directory -s "${MK[@]}" print-cflags)
LIBS=$(make --no-print-directory -s "${MK[@]}" print-libs)
work=$ROOT/$BLD/work/$name
mkdir -p "$work"

case $src in
*.bas)
    [ -x build/qbooster ] || die "no build/qbooster; run make first"
    (cd "$(dirname "$src")" && timeout 120 "$ROOT/build/qbooster" "$src" -o "$work/$name.c") </dev/null \
        >"$work/qbooster.log" 2>&1 || { cat "$work/qbooster.log" >&2; die "qbooster rejected $src"; }
    [ ! -s "$work/qbooster.log" ] || { cat "$work/qbooster.log" >&2; die "qbooster printed diagnostics for $src"; }
    csrc=$work/$name.c
    ;;
*.c) csrc=$src ;;
*) die "$src is neither .bas nor .c" ;;
esac

# shellcheck disable=SC2086 # CC, CFLAGS and LIBS are word lists
timeout "$COMPILE_TIMEOUT" $CC $CFLAGS -Iruntime/core -c -o "$work/program.o" "$csrc" </dev/null >"$work/cc.log" 2>&1 ||
    { tail -n 30 "$work/cc.log" >&2; die "the C compile of $csrc failed"; }
[ ! -s "$work/cc.log" ] || { head -n 30 "$work/cc.log" >&2; die "the compiler printed diagnostics"; }

rm -rf "$out"
mkdir -p "$out"
# shellcheck disable=SC2086
timeout 300 $CC $CFLAGS -o "$out/$name" "$work/program.o" $LIBS </dev/null >"$work/link.log" 2>&1 ||
    { tail -n 30 "$work/link.log" >&2; die "linking $out/$name failed"; }
[ ! -s "$work/link.log" ] || { head -n 30 "$work/link.log" >&2; die "the linker printed diagnostics"; }
for d in "${data[@]}"; do
    cp -R "$d" "$out/" || die "cannot copy $d into $out"
done

sdkver=$(xcrun --sdk "$sdk" --show-sdk-version </dev/null)
cat >"$out/Info.plist" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
	<key>CFBundleDevelopmentRegion</key><string>en</string>
	<key>CFBundleDisplayName</key><string>$name</string>
	<key>CFBundleExecutable</key><string>$name</string>
	<key>CFBundleIdentifier</key><string>$bid</string>
	<key>CFBundleInfoDictionaryVersion</key><string>6.0</string>
	<key>CFBundleName</key><string>$name</string>
	<key>CFBundlePackageType</key><string>APPL</string>
	<key>CFBundleShortVersionString</key><string>1.0</string>
	<key>CFBundleVersion</key><string>1</string>
	<key>CFBundleSupportedPlatforms</key><array><string>$platform</string></array>
	<key>DTPlatformName</key><string>$sdk</string>
	<key>DTSDKName</key><string>$sdk$sdkver</string>
	<key>LSRequiresIPhoneOS</key><true/>
	<key>MinimumOSVersion</key><string>$IOS_MIN</string>
	<key>UIDeviceFamily</key><array><integer>1</integer><integer>2</integer></array>
	<key>UILaunchScreen</key><dict/>
	<key>UIRequiresFullScreen</key><true/>
	<key>UIStatusBarHidden</key><true/>
	<key>UIApplicationSupportsIndirectInputEvents</key><true/>
	<key>UIFileSharingEnabled</key><true/>
	<key>LSSupportsOpeningDocumentsInPlace</key><true/>
	<key>UISupportedInterfaceOrientations</key>
	<array>
		<string>UIInterfaceOrientationLandscapeLeft</string>
		<string>UIInterfaceOrientationLandscapeRight</string>
		<string>UIInterfaceOrientationPortrait</string>
	</array>
	<key>UISupportedInterfaceOrientations~ipad</key>
	<array>
		<string>UIInterfaceOrientationLandscapeLeft</string>
		<string>UIInterfaceOrientationLandscapeRight</string>
		<string>UIInterfaceOrientationPortrait</string>
		<string>UIInterfaceOrientationPortraitUpsideDown</string>
	</array>
</dict>
</plist>
EOF
plutil -lint "$out/Info.plist" >/dev/null || die "the Info.plist does not parse"
printf 'APPL????' >"$out/PkgInfo"

if [ "$sdk" = iphonesimulator ]; then
    timeout 120 codesign --force --sign - --timestamp=none "$out" </dev/null >"$work/sign.log" 2>&1 ||
        { cat "$work/sign.log" >&2; die "ad hoc signing failed"; }
elif [ -n "${QBOOSTER_IOS_IDENTITY:-}" ]; then
    [ -f "${QBOOSTER_IOS_PROFILE:-}" ] || die "QBOOSTER_IOS_IDENTITY is set but QBOOSTER_IOS_PROFILE names no provisioning profile"
    cp "$QBOOSTER_IOS_PROFILE" "$out/embedded.mobileprovision" || die "cannot copy the provisioning profile"
    security cms -D -i "$QBOOSTER_IOS_PROFILE" >"$work/profile.plist" </dev/null || die "cannot decode $QBOOSTER_IOS_PROFILE"
    /usr/libexec/PlistBuddy -x -c 'Print :Entitlements' "$work/profile.plist" >"$work/entitlements.plist" </dev/null ||
        die "the provisioning profile has no Entitlements"
    timeout 120 codesign --force --sign "$QBOOSTER_IOS_IDENTITY" --entitlements "$work/entitlements.plist" \
        --timestamp=none "$out" </dev/null >"$work/sign.log" 2>&1 || { cat "$work/sign.log" >&2; die "signing failed"; }
else
    echo "ios-build: $out is not signed (no QBOOSTER_IOS_IDENTITY); it cannot be installed on a device" >&2
fi
if [ -n "$ipa" ]; then
    mkdir -p "$(dirname "$ipa")" || die "cannot create the directory of $ipa"
    ipa=$(cd "$(dirname "$ipa")" && pwd -P)/$(basename "$ipa")
    rm -rf "$work/Payload" "$ipa"
    mkdir "$work/Payload" && cp -R "$out" "$work/Payload/$name.app" || die "cannot copy $out into Payload"
    (cd "$work" && timeout 300 zip -qry "$ipa" Payload </dev/null) || die "cannot write $ipa"
    unzip -Z1 "$ipa" </dev/null | grep -qx "Payload/$name.app/$name" || die "$ipa has no Payload/$name.app/$name"
    echo "ios-build: $ipa: Payload/$name.app, for a tool that signs it (docs/adr/1073-*.md)" >&2
fi
echo "$out"
