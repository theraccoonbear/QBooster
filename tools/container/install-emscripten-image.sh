#!/usr/bin/env bash
# Install Emscripten and node into the emscripten stage of the dev image (run
# by tools/container/Containerfile; docs/adr/1083-*.md, issue #64).
#
# usage: install-emscripten-image.sh DEST
#
# Both come as release archives at exact versions, each checked against the
# SHA-256 below before it is unpacked; a changed archive fails the build:
#   - Emscripten's prebuilt release (clang, wasm-ld, binaryen, emscripten and
#     its prebuilt system libraries), the archive emsdk installs for that
#     version, from the release hash in emsdk's emscripten-releases-tags.json;
#   - node from nodejs.org, a release whose V8 runs JSPI without a flag;
#   - Chrome for Testing's headless shell (the Stable release on the day it
#     was pinned), for the browser tests of #66 (scripts/web-test.sh), in
#     DEST/chrome; every library it links must be in the image.
# Then a config file pointing emcc at both, one compile per build mode so the
# system libraries the Makefile's TARGET=wasm builds use are in the cache, and
# FROZEN_CACHE, so emcc never writes into the image at run time (it fails
# instead, naming the missing library).
set -euo pipefail

EMSCRIPTEN_VERSION=7.0.5
EMSCRIPTEN_RELEASE=0c579737e35d4ae5609d3984dbda51ac113f7dff
EMSCRIPTEN_SHA256=7f9040402eddaa48a673ba1d4268a83b3271222fe6534d7d579f8607e715ebd0
NODE_VERSION=26.15.0
NODE_SHA256=8cca2e7a67e8e7d21ba7929638b18c5ad1c77a3229c1105b687dd1522b7c3fc6
CHROME_VERSION=159.0.8154.107
CHROME_SHA256=1d9dc38e80e56bf5e2924cb884b0a28323657c10def0a600649c95b48a245fad

DEST=${1:?usage: install-emscripten-image.sh DEST}
work=$(mktemp -d)

fetch() { # URL SHA256 FILE
    curl -fsSL --retry 6 --retry-connrefused --connect-timeout 30 --max-time 900 -o "$3" "$1"
    printf '%s  %s\n' "$2" "$3" | sha256sum -c -
}

mkdir -p "$DEST"
fetch "https://storage.googleapis.com/webassembly/emscripten-releases-builds/linux/$EMSCRIPTEN_RELEASE/wasm-binaries.tar.xz" \
    "$EMSCRIPTEN_SHA256" "$work/emscripten.tar.xz"
tar -xJf "$work/emscripten.tar.xz" -C "$DEST"
fetch "https://nodejs.org/dist/v$NODE_VERSION/node-v$NODE_VERSION-linux-x64.tar.xz" "$NODE_SHA256" "$work/node.tar.xz"
mkdir -p "$DEST/node"
tar -xJf "$work/node.tar.xz" -C "$DEST/node" --strip-components=1
fetch "https://storage.googleapis.com/chrome-for-testing-public/$CHROME_VERSION/linux64/chrome-headless-shell-linux64.zip" \
    "$CHROME_SHA256" "$work/chrome.zip"
python3 -m zipfile -e "$work/chrome.zip" "$work/chrome"
mv "$work/chrome/chrome-headless-shell-linux64" "$DEST/chrome"
chmod +x "$DEST/chrome/chrome-headless-shell"
if ldd "$DEST/chrome/chrome-headless-shell" | grep 'not found'; then
    echo "install-emscripten-image: chrome-headless-shell needs the libraries above" >&2
    exit 1
fi
timeout 60 "$DEST/chrome/chrome-headless-shell" --version </dev/null

cat >"$DEST/emscripten.cfg" <<EOF
LLVM_ROOT = '$DEST/install/bin'
BINARYEN_ROOT = '$DEST/install'
NODE_JS = '$DEST/node/bin/node'
EOF
export EM_CONFIG=$DEST/emscripten.cfg
export PATH=$DEST/install/emscripten:$DEST/node/bin:$PATH

printf '#include <stdio.h>\nint main(void) { puts("warm"); return 0; }\n' >"$work/warm.c"
for mode in "" "-sJSPI" "-sASYNCIFY"; do
    # shellcheck disable=SC2086
    timeout 900 emcc -std=c99 -O2 -ffp-contract=off -fwrapv $mode -sNODERAWFS=1 -sEXIT_RUNTIME=1 \
        -sALLOW_MEMORY_GROWTH=1 -o "$work/warm.js" "$work/warm.c" </dev/null
    [ "$(timeout 30 node "$work/warm.js" </dev/null)" = warm ] ||
        { echo "install-emscripten-image: warm-up program misbehaved ($mode)" >&2; exit 1; }
done
echo "FROZEN_CACHE = True" >>"$DEST/emscripten.cfg"
rm -rf "$work"
echo "install-emscripten-image: emcc $EMSCRIPTEN_VERSION ($(emcc --version </dev/null | head -n 1)), node $(node --version </dev/null) in $DEST"
