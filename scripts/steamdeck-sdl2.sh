#!/usr/bin/env bash
# SDL2 for the Linux and Steam Deck download (docs/adr/1380-*.md, docs/adr/1462-*.md):
# SDL's release source, the version the Android build uses, built in the Steam
# Runtime SDK image as a static library, so that a program linked with it needs
# nothing but glibc. SDL's CMake build loads X11, Wayland, PulseAudio, PipeWire,
# ALSA, libdecor, libudev and D-Bus with dlopen when it finds their headers (the
# image has them), so the system's copies are used when they exist and none is
# needed to start. The image's own libSDL2 links X11, Wayland, PulseAudio,
# libdecor and others directly, which a program could not rely on.
#
# usage: scripts/steamdeck-sdl2.sh --fetch   on the host, with network: the source
#                                            tarball into build/steamdeck/, checked
#                                            against its SHA-256
#        QBOOSTER_DEV_TARGET=steamrt scripts/dev.sh scripts/steamdeck-sdl2.sh
#                                            build and install it into
#                                            build/steamdeck/sdl2 (idempotent)
#
# Builds then link it statically through
#   SDL2_CONFIG=$PWD/build/steamdeck/sdl2/bin/sdl2-config
# (the Makefile then links what sdl2-config --static-libs names).
#
# A fetch that fails is retried after 10, 30 and 60 s.
set -euo pipefail

ROOT=$(cd "$(dirname "$0")/.." && pwd -P)
SDL_VERSION=2.32.10
SDL_SHA256=5f5993c530f084535c65a6879e9b26ad441169b3e25d789d83287040a9ca5165
OUT="$ROOT/build/steamdeck"
TARBALL="$OUT/SDL2-$SDL_VERSION.tar.gz"
PREFIX="$OUT/sdl2"

die() { echo "steamdeck-sdl2: $*" >&2; exit 2; }

if [ "${1:-}" = --fetch ]; then
    mkdir -p "$OUT"
    if [ -f "$TARBALL" ] && echo "$SDL_SHA256  $TARBALL" | sha256sum -c --status; then
        echo "steamdeck-sdl2: $TARBALL is current"
        exit 0
    fi
    url="https://github.com/libsdl-org/SDL/releases/download/release-$SDL_VERSION/SDL2-$SDL_VERSION.tar.gz"
    for delay in 10 30 60 none; do
        rm -f "$TARBALL.part"
        if timeout 600 curl -fsSL --retry 0 -o "$TARBALL.part" "$url" </dev/null; then
            break
        fi
        [ "$delay" = none ] && die "cannot fetch $url"
        echo "steamdeck-sdl2: fetch failed; retrying in ${delay}s" >&2
        sleep "$delay"
    done
    echo "$SDL_SHA256  $TARBALL.part" | sha256sum -c --status || die "$url does not have the pinned SHA-256"
    mv "$TARBALL.part" "$TARBALL"
    echo "steamdeck-sdl2: fetched $TARBALL"
    exit 0
fi
[ $# -eq 0 ] || die "usage: $0 [--fetch]"

stamp="$SDL_VERSION $SDL_SHA256 static $(cc --version | head -n 1)"
if [ -f "$PREFIX/lib/libSDL2.a" ] && [ "$(cat "$PREFIX/stamp" 2>/dev/null)" = "$stamp" ]; then
    echo "steamdeck-sdl2: $PREFIX is current"
    exit 0
fi
[ -f "$TARBALL" ] || die "no $TARBALL: run scripts/steamdeck-sdl2.sh --fetch first"
echo "$SDL_SHA256  $TARBALL" | sha256sum -c --status || die "$TARBALL does not have the pinned SHA-256"

work="$OUT/sdl2-build"
rm -rf "$work" "$PREFIX"
mkdir -p "$work/src"
tar -xzf "$TARBALL" -C "$work/src" --strip-components=1
log="$OUT/sdl2-build.log"
{
    cmake -S "$work/src" -B "$work/build" -DCMAKE_BUILD_TYPE=Release -DCMAKE_INSTALL_PREFIX="$PREFIX" \
        -DCMAKE_INSTALL_LIBDIR=lib -DSDL_SHARED=OFF -DSDL_STATIC=ON -DSDL_TEST=OFF \
        -DSDL_DEPS_SHARED=ON -DSDL_RPATH=OFF &&
        cmake --build "$work/build" -j "$(nproc)" &&
        cmake --install "$work/build"
} </dev/null >"$log" 2>&1 || { tail -n 40 "$log" >&2; die "the SDL2 build failed (log: $log)"; }
rm -rf "$work"
[ -f "$PREFIX/lib/libSDL2.a" ] && [ -x "$PREFIX/bin/sdl2-config" ] || die "$PREFIX lacks lib/libSDL2.a or bin/sdl2-config"

# what a program linking it statically needs: glibc's libraries only
libs=$("$PREFIX/bin/sdl2-config" --static-libs)
bad=$(tr ' ' '\n' <<<"$libs" | sed -n 's/^-l//p' | grep -vxE 'c|m|dl|pthread|rt|SDL2|SDL2main' || true)
[ -z "$bad" ] || die "SDL2 linked statically would need more than glibc: $(echo $bad) (sdl2-config --static-libs: $libs)"
printf '%s\n' "$stamp" >"$PREFIX/stamp"
echo "steamdeck-sdl2: SDL $SDL_VERSION in $PREFIX"
