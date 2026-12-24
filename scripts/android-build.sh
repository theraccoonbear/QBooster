#!/usr/bin/env bash
# Build an Android APK of one program (docs/adr/1072-*.md): the program's C and
# the runtime with the sdl2 backend, cross-compiled with the NDK into
# lib/ABI/libmain.so beside SDL2's libSDL2.so, SDL's Java side with
# runtime/backends/android/QbrtActivity.java, and the program's files as
# assets, put together with the SDK's build tools (no Gradle) and signed with
# a debug key. Run it in the dev image's android stage:
#   QBOOSTER_DEV_TARGET=android scripts/dev.sh scripts/android-build.sh ...
#
# usage: scripts/android-build.sh [-o OUT.apk] [--name NAME] [--package ID]
#            [--label LABEL] [--assets DIR] [--abi "ABI ..."] [--http mbedtls|none]
#            PROGRAM.bas|PROGRAM.c
#
#   PROGRAM.bas  translated by build/qbooster in the .bas file's directory
#   PROGRAM.c    C that qbooster wrote already (scripts/sss-game.sh keeps
#                build/sss-game/sss.c), compiled as it is
#   --name NAME  the program's name (letters, digits, '_' and '-'): argv[0]'s
#                file name and the APK's file name; default the program's file
#                name without its extension
#   --package ID the application id (default qbrt.app.NAME, '-' as '_')
#   --label L    the name the launcher shows (default NAME); letters, digits,
#                spaces and . _ - only
#   --assets DIR every file under DIR, packed as the APK's assets and copied
#                into the app's internal storage (the program's directory) at
#                the first start after they change
#   --abi LIST   the ABIs to build (default "arm64-v8a x86_64")
#   --abi-c ABI=FILE.c  C for that ABI in place of PROGRAM (may be repeated): a program whose
#                embedded data differs by ABI (docs/adr/1486-*.md) is translated once per ABI
#   --http B     the HTTP backend (default mbedtls: HTTP and HTTPS over sockets and the
#                vendored Mbed TLS, roots from Android's system store, and the INTERNET
#                permission in the manifest; none: no HTTP and no permission), ADR-1520
#   -o OUT       default build/android/NAME.apk
#
# The runtime is built per ABI by `make BACKEND=sdl2 HTTP=B` into build/android/ABI/
# with the NDK's clang for API level 21 and -fPIC; the program and the entry
# (runtime/backends/android/qbrt_android.c) are compiled with the flags that
# build prints (make print-cflags). Every C compile must print nothing. The
# APK is debuggable: `adb shell run-as ID` reads its files, and the launching
# intent may give arguments and environment (QbrtActivity.java). The debug key
# is build/android/debug.keystore, made on first use.
#
# Environment: ANDROID_HOME (the SDK: one NDK under ndk/, one build-tools
# version, one platform), QBOOSTER_ANDROID_SDL (SDL2's source with
# lib/ABI/libSDL2.so), WERROR (passed to make), QBOOSTER_COMPILE_TIMEOUT
# (seconds per compile, default 900).
set -uo pipefail

ROOT=$(cd "$(dirname "$0")/.." && pwd -P)
COMPILE_TIMEOUT=${QBOOSTER_COMPILE_TIMEOUT:-900}
MIN_API=21
TARGET_API=36
OUTDIR=build/android

die() { echo "android-build: $*" >&2; exit 2; }
usage="usage: $0 [-o OUT.apk] [--name NAME] [--package ID] [--label LABEL] [--assets DIR] [--abi LIST] [--abi-c ABI=FILE.c]... [--http mbedtls|none] PROGRAM.bas|PROGRAM.c"

out= name= pkg= label= assets= abis="arm64-v8a x86_64" http=mbedtls
ABIC=() # ABI=FILE.c pairs
while [ $# -gt 0 ]; do
    case $1 in
    -o) [ $# -ge 2 ] || die "-o needs a file"; out=$2; shift ;;
    --name) [ $# -ge 2 ] || die "--name needs a name"; name=$2; shift ;;
    --package) [ $# -ge 2 ] || die "--package needs an id"; pkg=$2; shift ;;
    --label) [ $# -ge 2 ] || die "--label needs a label"; label=$2; shift ;;
    --assets) [ $# -ge 2 ] || die "--assets needs a directory"; assets=$2; shift ;;
    --abi) [ $# -ge 2 ] || die "--abi needs a list"; abis=$2; shift ;;
    --http) [ $# -ge 2 ] || die "--http needs mbedtls or none"; http=$2; shift ;;
    --abi-c) [ $# -ge 2 ] && [ -f "${2#*=}" ] && [ "${2%%=*}" != "$2" ] || die "--abi-c needs ABI=FILE.c"
        ABIC+=("${2%%=*}=$(cd "$(dirname "${2#*=}")" && pwd -P)/$(basename "${2#*=}")"); shift ;;
    -*) die "$usage" ;;
    *) break ;;
    esac
    shift
done
[ $# -eq 1 ] || die "$usage"
src=$1
[ -f "$src" ] || die "no file $src"
src=$(cd "$(dirname "$src")" && pwd -P)/$(basename "$src")
base=$(basename "$src")
base=${base%.*}
[ -n "$name" ] || name=$base
case $name in
'' | *[!A-Za-z0-9_-]*) die "a name is letters, digits, '_' and '-', not '$name'" ;;
esac
[ -n "$pkg" ] || pkg=qbrt.app.${name//-/_}
[[ $pkg =~ ^[A-Za-z][A-Za-z0-9_]*(\.[A-Za-z][A-Za-z0-9_]*)+$ ]] || die "not an application id: '$pkg'"
[ -n "$label" ] || label=$name
[[ $label =~ ^[A-Za-z0-9\ ._-]+$ ]] || die "a label is letters, digits, spaces and . _ - only, not '$label'"
if [ -n "$assets" ]; then
    [ -d "$assets" ] || die "no directory $assets"
    assets=$(cd "$assets" && pwd -P)
fi
case $http in
mbedtls) rtlib=libqbrt-mbedtls.a ;;
none) rtlib=libqbrt.a ;;
*) die "--http is mbedtls or none, not '$http'" ;;
esac
[ -n "$out" ] || out=$ROOT/$OUTDIR/$name.apk
case $out in /*) ;; *) out=$PWD/$out ;; esac

SDK=${ANDROID_HOME:-}
SDL=${QBOOSTER_ANDROID_SDL:-}
[ -n "$SDK" ] && [ -d "$SDK" ] || die "ANDROID_HOME names no SDK; run in the android stage (QBOOSTER_DEV_TARGET=android scripts/dev.sh $0 ...)"
[ -n "$SDL" ] && [ -f "$SDL/include/SDL.h" ] || die "QBOOSTER_ANDROID_SDL names no SDL2 source"
only() { # the single entry matching a glob, or nothing
    [ $# -eq 1 ] && [ -e "$1" ] && echo "$1"
}
NDK=$(only "$SDK"/ndk/*) || die "expected one NDK under $SDK/ndk"
BT=$(only "$SDK"/build-tools/*) || die "expected one version under $SDK/build-tools"
JAR=$(only "$SDK"/platforms/*/android.jar) || die "expected one platform under $SDK/platforms"
LLVM=$NDK/toolchains/llvm/prebuilt/linux-x86_64/bin

cd "$ROOT" || exit 2
work=$ROOT/$OUTDIR/work/$name
rm -rf "$work"
mkdir -p "$work" "$(dirname "$out")"

case $src in
*.bas)
    timeout 600 make --no-print-directory -s all >"$work/make.log" 2>&1 || { tail -n 30 "$work/make.log" >&2; die "make failed"; }
    (cd "$(dirname "$src")" && timeout 120 "$ROOT/build/qbooster" "$src" -o "$work/$name.c") </dev/null \
        >"$work/qbooster.log" 2>&1 || { cat "$work/qbooster.log" >&2; die "qbooster rejected $src"; }
    [ ! -s "$work/qbooster.log" ] || { cat "$work/qbooster.log" >&2; die "qbooster printed diagnostics for $src"; }
    csrc=$work/$name.c
    ;;
*.c) csrc=$src ;;
*) die "$src is neither .bas nor .c" ;;
esac

# compile OUT.log CMD...: runs a compile that must print nothing
compile() {
    local log=$1
    shift
    timeout "$COMPILE_TIMEOUT" "$@" </dev/null >"$log" 2>&1 || { cat "$log" >&2; die "compile failed: $*"; }
    [ ! -s "$log" ] || { cat "$log" >&2; die "the compile printed output: $*"; }
}

stage=$work/apk
mkdir -p "$stage/lib"
for abi in $abis; do
    case $abi in
    arm64-v8a) triple=aarch64-linux-android ;;
    x86_64) triple=x86_64-linux-android ;;
    *) die "unknown ABI $abi (arm64-v8a or x86_64)" ;;
    esac
    [ -f "$SDL/lib/$abi/libSDL2.so" ] || die "no $SDL/lib/$abi/libSDL2.so"
    cc="$LLVM/clang --target=$triple$MIN_API"
    margs=(BACKEND=sdl2 HTTP="$http" BUILD="$OUTDIR/$abi" CC="$cc" AR="$LLVM/llvm-ar" CFLAGS="-O2 -fPIC"
        SDL2_CFLAGS="-I$SDL/include" SDL2_LIBS="-L$SDL/lib/$abi -lSDL2")
    [ -z "${WERROR:-}" ] || margs+=(WERROR=1)
    timeout 900 make --no-print-directory -s "${margs[@]}" "$OUTDIR/$abi/$rtlib" >"$work/make-$abi.log" 2>&1 ||
        { tail -n 30 "$work/make-$abi.log" >&2; die "make BACKEND=sdl2 for $abi failed"; }
    [ ! -s "$work/make-$abi.log" ] || { cat "$work/make-$abi.log" >&2; die "make BACKEND=sdl2 for $abi printed output"; }
    read -ra cflags <<<"$(make --no-print-directory -s "${margs[@]}" print-cflags)"
    obj=$work/$abi
    mkdir -p "$obj" "$stage/lib/$abi"
    abisrc=$csrc
    for p in ${ABIC[@]+"${ABIC[@]}"}; do [ "${p%%=*}" = "$abi" ] && abisrc=${p#*=}; done
    compile "$obj/program.log" $cc "${cflags[@]}" -Iruntime/core -c -o "$obj/program.o" "$abisrc"
    compile "$obj/entry.log" $cc "${cflags[@]}" -I"$SDL/include" "-DQBRT_ANDROID_NAME=\"$name\"" \
        -c -o "$obj/entry.o" runtime/backends/android/qbrt_android.c
    compile "$obj/link.log" $cc -shared -o "$stage/lib/$abi/libmain.so" "$obj/program.o" "$obj/entry.o" \
        "$OUTDIR/$abi/$rtlib" -L"$SDL/lib/$abi" -lSDL2 -llog -lm -Wl,--no-undefined
    cp "$SDL/lib/$abi/libSDL2.so" "$stage/lib/$abi/"
    "$LLVM/llvm-strip" --strip-unneeded "$stage/lib/$abi/libmain.so"
done

# SDL's Java side and the activity, as dex
javas=("$SDL"/android-project/app/src/main/java/org/libsdl/app/*.java runtime/backends/android/QbrtActivity.java)
mkdir -p "$work/classes" "$work/dex"
timeout 300 javac --release 11 -nowarn -Xlint:none -encoding UTF-8 -classpath "$JAR" -d "$work/classes" \
    "${javas[@]}" </dev/null >"$work/javac.log" 2>&1 || { cat "$work/javac.log" >&2; die "javac failed"; }
mapfile -t classes < <(find "$work/classes" -name '*.class' | sort)
timeout 300 "$BT/d8" --release --min-api "$MIN_API" --lib "$JAR" --output "$work/dex" "${classes[@]}" \
    </dev/null >"$work/d8.log" 2>&1 || { cat "$work/d8.log" >&2; die "d8 failed"; }
cp "$work/dex/classes.dex" "$stage/"

# The manifest, SDL's launcher icon and the assets
internet=
[ "$http" = none ] || internet='<uses-permission android:name="android.permission.INTERNET" />'
sed -e "s/@PACKAGE@/$pkg/g" -e "s/@LABEL@/$label/g" -e "s|@INTERNET@|$internet|" \
    runtime/backends/android/AndroidManifest.xml >"$work/AndroidManifest.xml"
mkdir -p "$work/res"
for d in "$SDL"/android-project/app/src/main/res/mipmap-*; do
    timeout 120 "$BT/aapt2" compile -o "$work/res" "$d/ic_launcher.png" </dev/null >"$work/aapt2-compile.log" 2>&1 ||
        { cat "$work/aapt2-compile.log" >&2; die "aapt2 compile failed"; }
done
link=(link -o "$work/unsigned.apk" -I "$JAR" --manifest "$work/AndroidManifest.xml"
    --min-sdk-version "$MIN_API" --target-sdk-version "$TARGET_API" --debug-mode
    --version-code 1 --version-name "$(git -C "$ROOT" describe --always --dirty 2>/dev/null || echo 0)")
if [ -n "$assets" ]; then
    mkdir -p "$work/assets"
    cp -R "$assets"/. "$work/assets/"
    (cd "$work/assets" && find . -type f ! -name qbrt-assets.txt | sed 's#^\./##' | LC_ALL=C sort) >"$work/asset-list"
    {
        (cd "$work/assets" && tr '\n' '\0' <"$work/asset-list" | xargs -0 -r sha256sum) | sha256sum | cut -c1-64
        cat "$work/asset-list"
    } >"$work/assets/qbrt-assets.txt"
    link+=(-A "$work/assets")
fi
timeout 300 "$BT/aapt2" "${link[@]}" "$work"/res/*.flat </dev/null >"$work/aapt2-link.log" 2>&1 ||
    { cat "$work/aapt2-link.log" >&2; die "aapt2 link failed"; }
(cd "$stage" && zip -q -X -r "$work/unsigned.apk" classes.dex lib) || die "zip failed"
timeout 300 "$BT/zipalign" -P 16 -f 4 "$work/unsigned.apk" "$work/aligned.apk" </dev/null >"$work/zipalign.log" 2>&1 ||
    { cat "$work/zipalign.log" >&2; die "zipalign failed"; }

ks=$ROOT/$OUTDIR/debug.keystore
if [ ! -f "$ks" ]; then
    timeout 120 keytool -genkeypair -keystore "$ks" -storepass android -keypass android -alias androiddebugkey \
        -keyalg RSA -keysize 2048 -validity 10000 -dname "CN=Android Debug,O=Android,C=US" </dev/null \
        >"$work/keytool.log" 2>&1 || { cat "$work/keytool.log" >&2; die "keytool failed"; }
fi
timeout 300 "$BT/apksigner" sign --ks "$ks" --ks-pass pass:android --key-pass pass:android \
    --out "$out" "$work/aligned.apk" </dev/null >"$work/apksigner.log" 2>&1 ||
    { cat "$work/apksigner.log" >&2; die "apksigner failed"; }
timeout 300 "$BT/apksigner" verify "$out" </dev/null >"$work/verify.log" 2>&1 ||
    { cat "$work/verify.log" >&2; die "the signed APK does not verify"; }
rm -f "$out.idsig"
echo "android-build: $out ($pkg; $abis; $(wc -c <"$out") bytes)"
