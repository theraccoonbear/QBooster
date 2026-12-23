#!/usr/bin/env bash
# SSS for Windows as one executable with SDL2 linked statically (docs/adr/1462-*.md).
# MSYS2's UCRT64 environment with MinGW-w64 gcc, make, curl, zip and sha256sum (the
# `windows` CI job's; docs/adr/1344-*.md).
#
# usage: scripts/windows-sss.sh
#
# Builds in build/windows (QBOOSTER_WINDOWS_DIR):
#   1. SDL2 from its release source (pinned below with its SHA-256, checked before it
#      is unpacked; the release the Android, iOS, Steam Deck and macOS builds use) as
#      a static library with its own configure script, in sdl2/, kept while its stamp
#      (release, compiler) is unchanged. The installed sdl2-config is then edited so
#      that a program is a console program that defines its own main: without
#      -mwindows (a program of the windows subsystem has no standard output, and
#      SSS's --version, --help and test runs print to it) and without -lSDL2main
#      (SDL_MAIN_HANDLED: the runtime calls SDL_SetMainReady itself). Everything else
#      sdl2-config names is a Windows system library;
#   2. the runtime with BACKEND=sdl2 and SDL2_CONFIG naming that sdl2-config, and
#      SSS's game with scripts/sss-game.sh (its --version and --help are checked
#      against the qb64pe build's there). The Makefile links programs -static
#      (ADR-1344): libgcc, libwinpthread and the C runtime's MinGW parts are in the
#      executable;
#   3. dist/sss.exe, that executable, and dist/sss-windows-x86_64.zip holding only it.
# SSS embeds its data ($EMBED), so the executable is all there is.
# scripts/single-binary-check.sh --os windows then checks that it imports only
# Windows' own DLLs.
#
# Prints the zip's path on its last stdout line.
# Environment: SSS_DIR (scripts/fetch-sss.sh), QBOOSTER_WINDOWS_DIR (default build/windows).
set -euo pipefail

SDL_VERSION=2.32.10
SDL_SHA256=5f5993c530f084535c65a6879e9b26ad441169b3e25d789d83287040a9ca5165
SDL_URL=https://github.com/libsdl-org/SDL/releases/download/release-$SDL_VERSION/SDL2-$SDL_VERSION.tar.gz

ROOT=$(cd "$(dirname "$0")/.." && pwd -P)
die() { echo "windows-sss: $*" >&2; [ -z "${GITHUB_ACTIONS:-}" ] || echo "::error::windows-sss: $*"; exit 2; }

[ $# -eq 0 ] || die "usage: $0"
case $(uname -s) in MINGW* | MSYS*) ;; *) die "needs MSYS2 on Windows" ;; esac
CC=${CC:-gcc}
case $("$CC" -dumpmachine) in *-w64-*) ;; *) die "needs MinGW-w64 gcc ($CC is $("$CC" -dumpmachine))" ;; esac

TOP=${QBOOSTER_WINDOWS_DIR:-$ROOT/build/windows}
SDL=$TOP/sdl2
STAMP="SDL2 $SDL_VERSION $SDL_SHA256 static $("$CC" --version | head -n 1) $("$CC" -dumpmachine)"

# 1. SDL2
if [ -x "$SDL/bin/sdl2-config" ] && [ "$(cat "$SDL/stamp" 2>/dev/null)" = "$STAMP" ]; then
    echo "windows-sss: $SDL is current ($STAMP)" >&2
else
    mkdir -p "$TOP/dl"
    TARBALL=$TOP/dl/SDL2-$SDL_VERSION.tar.gz
    if [ ! -f "$TARBALL" ]; then
        for delay in 10 30 60 none; do
            rm -f "$TARBALL.part"
            if timeout 600 curl -fsSL --retry 0 -o "$TARBALL.part" "$SDL_URL" </dev/null; then
                break
            fi
            [ "$delay" = none ] && die "cannot fetch $SDL_URL"
            echo "windows-sss: fetch failed; retrying in ${delay}s" >&2
            sleep "$delay"
        done
        mv "$TARBALL.part" "$TARBALL"
    fi
    got=$(sha256sum "$TARBALL" | cut -d' ' -f1)
    [ "$got" = "$SDL_SHA256" ] || { rm -f "$TARBALL"; die "SHA-256 of SDL2-$SDL_VERSION.tar.gz is $got, pinned $SDL_SHA256"; }
    SRC=$TOP/sdl2-src
    BLD=$TOP/sdl2-build
    rm -rf "$SRC" "$BLD" "$SDL"
    mkdir -p "$SRC" "$BLD"
    tar -xzf "$TARBALL" -C "$SRC" --strip-components 1
    (cd "$BLD" && timeout 900 "$SRC/configure" --prefix="$SDL" --disable-shared --enable-static \
        </dev/null >"$TOP/sdl2-configure.log" 2>&1) || { tail -n 40 "$TOP/sdl2-configure.log" >&2; die "SDL2 configure failed"; }
    timeout 1800 make -C "$BLD" -j "$(nproc)" </dev/null >"$TOP/sdl2-build.log" 2>&1 ||
        { tail -n 40 "$TOP/sdl2-build.log" >&2; die "the SDL2 build failed"; }
    timeout 300 make -C "$BLD" install </dev/null >"$TOP/sdl2-install.log" 2>&1 ||
        { tail -n 40 "$TOP/sdl2-install.log" >&2; die "make install failed"; }
    [ -x "$SDL/bin/sdl2-config" ] && [ -f "$SDL/lib/libSDL2.a" ] || die "$SDL lacks bin/sdl2-config or lib/libSDL2.a"
    ! ls "$SDL"/bin/*.dll "$SDL"/lib/*.dll.a >/dev/null 2>&1 || die "$SDL has a shared SDL2"
    sed -i -e 's/ -mwindows//g' -e 's/ -lSDL2main//g' "$SDL/bin/sdl2-config"
    rm -rf "$SRC" "$BLD"
    printf '%s\n' "$STAMP" >"$SDL/stamp"
    echo "windows-sss: built SDL2 $SDL_VERSION (static) in $SDL" >&2
fi
libs=$("$SDL/bin/sdl2-config" --static-libs)
echo "windows-sss: sdl2-config --static-libs: $libs" >&2
case $libs in *-mwindows* | *SDL2main*) die "sdl2-config still names -mwindows or SDL2main: $libs" ;; esac

# 2. the runtime and SSS against it
cd "$ROOT"
timeout 600 make --no-print-directory -s build/qbooster </dev/null >/dev/null || die "make build/qbooster failed"
QBOOSTER_BUILD_TARGET=sss-windows-x86_64 SSS_GAME_OUT=$TOP/sss-game timeout 3600 make --no-print-directory BUILD="$TOP/rt" BACKEND=sdl2 \
    SDL2_CONFIG="$SDL/bin/sdl2-config" WERROR=1 sss-game </dev/null || die "make sss-game failed"
EXE=$TOP/sss-game/sss.exe
[ -f "$EXE" ] || die "no $EXE"

# 3. the executable, and the zip that carries it
DIST=$TOP/dist
ZIP=$DIST/sss-windows-x86_64.zip
rm -rf "$DIST"
mkdir -p "$DIST"
cp "$EXE" "$DIST/sss.exe"
(cd "$DIST" && timeout 300 zip -q -X "$ZIP" sss.exe) </dev/null || die "zip failed"
{
    echo "### sss.exe for Windows (x86-64), SDL2 $SDL_VERSION linked statically"
    echo
    echo '```'
    echo "$STAMP"
    objdump -p "$DIST/sss.exe" | grep -E 'DLL Name|Subsystem'
    ls -l "$DIST/sss.exe" "$ZIP"
    echo '```'
    # what static linking takes into the executable besides SDL2: the toolchain
    # packages that supply libgcc, winpthreads and the MinGW-w64 C runtime, and the
    # licence files they install (THIRD_PARTY_NOTICES.md)
    echo
    echo "### toolchain packages linked statically"
    echo
    echo '```'
    pkgs=$(pacman -Qq | grep -E '^mingw-w64-ucrt-x86_64-(crt|winpthreads|gcc-libs|headers)' || true)
    # shellcheck disable=SC2086
    [ -z "$pkgs" ] || pacman -Qi $pkgs | grep -E '^(Name|Version|Licenses)'
    ls /ucrt64/share/licenses 2>/dev/null || true
    echo '```'
} | tee -a "${GITHUB_STEP_SUMMARY:-/dev/null}" >&2
echo "$ZIP"
