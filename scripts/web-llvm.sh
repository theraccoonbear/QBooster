#!/usr/bin/env bash
# Build Clang and LLD as WebAssembly for the page that builds programs, from
# LLVM's sources (docs/adr/1728-*.md), into build/web-llvm. In CI only: an LLVM
# build takes all processors for 20 minutes and more (.github/workflows/web-llvm.yml).
#
# usage: scripts/web-llvm.sh key            print the name of this build in the Actions cache:
#                                           a hash over every input
#        scripts/web-llvm.sh fetch          put the pinned archives in build/web-llvm-src (network)
#        scripts/web-llvm.sh build [NAME]   build in build/web-llvm-work-NAME (default: a), without network,
#                                           and verify; refuses to start unless GITHUB_ACTIONS is true
#        scripts/web-llvm.sh verify         every file of the manifest is there with its SHA-256, and no other,
#                                           the id over them is the one in tools/web-llvm/manifest.id, and the
#                                           manifest says nothing else than the pins and options here
#        scripts/web-llvm.sh manifest       print the manifest for the files whose names, sizes and SHA-256 are on
#                                           standard input, sorted, with tabs between them
#
# build/web-llvm gets:
#   clang.mjs, clang.wasm   one program for both tools (tools/web-llvm/): started as clang or, by its
#                           name, as wasm-ld
#   licenses/               the licence texts of what is in it
#   manifest.json           source, options, versions, the size and SHA-256 of each file, and an id over all
#
# The LLVM commit is the one that the pinned Emscripten's own Clang and LLD were built from
# (tools/container/install-emscripten-image.sh): the build stops when they differ. A new
# Emscripten so needs a new EMSCRIPTEN, COMMIT and LLVM_SHA256 here.
#
# Stages: LLVM's table generators for this machine, with the image's C++ compiler; then the program with
# em++, against headers made by those generators. The bytes do not depend on the build's directory.
#
# The result is published as a part of the browser IDE on this repository's Pages site, from where
# scripts/fetch-web-llvm.sh gets it, and nowhere else: no release, package or CI artifact of its own may hold it
# (docs/adr/1767-*.md, scripts/web-unpublished-test.sh).
set -euo pipefail

# as emcc --version says it
EMSCRIPTEN='7.0.5 (8a4769663e53a3b44b1da03809cb079b45e032a4)'
COMMIT=57e4f60633e86b57c995d8415ee79b26f9f30c7c
# of the unpacked tar, so that it does not depend on how GitHub compresses the archive
LLVM_SHA256=3fb08caee28cbb607f8b1d4c810a590af901b78aa717041825c7c748fe33fd9f
CMAKE_VERSION=4.5.2
CMAKE_SHA256=0a00a79ae6bf9f829d9b88a9b1a770db7a5d6fc188cc18cdec698916ec9c257a
NINJA_VERSION=1.13.2
NINJA_SHA256=5749cbc4e668273514150a80e387a957f933c6ed3f5f11e03fb30955e2bbead6

ROOT=$(cd "$(dirname "$0")/.." && pwd -P)
SRC=$ROOT/build/web-llvm-src OUT=$ROOT/build/web-llvm PIN=tools/web-llvm/manifest.id
# everything that can change the result: this script and the project; the image's Emscripten and node; the
# image's system and packages (python runs em++, g++ builds the generators)
INPUTS=(scripts/web-llvm.sh tools/web-llvm/CMakeLists.txt tools/web-llvm/main.cpp
    tools/container/install-emscripten-image.sh tools/container/Containerfile tools/container/pinned-packages.txt)

# for both stages
COMMON=(-DCMAKE_BUILD_TYPE=Release -DLLVM_TARGETS_TO_BUILD=WebAssembly -DLLVM_ENABLE_ASSERTIONS=OFF
    -DLLVM_INCLUDE_TESTS=OFF -DLLVM_INCLUDE_EXAMPLES=OFF -DLLVM_INCLUDE_BENCHMARKS=OFF -DLLVM_INCLUDE_DOCS=OFF
    -DLLVM_ENABLE_ZLIB=OFF -DLLVM_ENABLE_ZSTD=OFF -DLLVM_ENABLE_LIBXML2=OFF -DLLVM_ENABLE_LIBEDIT=OFF
    -DLLVM_ENABLE_BINDINGS=OFF -DCLANG_ENABLE_STATIC_ANALYZER=OFF -DCLANG_ENABLE_CIR=OFF)
# for the program: speed over size (-O2), no threads (a page has no shared memory), nothing that loads code
PROGRAM=("-DLLVM_ENABLE_PROJECTS=clang;lld" -DCMAKE_CXX_FLAGS_RELEASE=-O2\ -DNDEBUG -DCMAKE_C_FLAGS_RELEASE=-O2\ -DNDEBUG
    -DLLVM_ENABLE_THREADS=OFF -DLLVM_ENABLE_PIC=OFF -DLLVM_ENABLE_PLUGINS=OFF -DCLANG_PLUGIN_SUPPORT=OFF
    -DLLVM_BUILD_TOOLS=OFF -DLLVM_INCLUDE_UTILS=OFF -DLLVM_ENABLE_CRASH_OVERRIDES=OFF
    -DLLVM_HOST_TRIPLE=wasm32-unknown-emscripten -DLLVM_DEFAULT_TARGET_TRIPLE=wasm32-unknown-emscripten
    -DLLVM_FORCE_VC_REPOSITORY=https://github.com/llvm/llvm-project "-DLLVM_FORCE_VC_REVISION=$COMMIT")

die() { echo "web-llvm: $*" >&2; exit 1; }
sha() { sha256sum | cut -d' ' -f1; }

fetch() { # URL FILE SHA256 [FILTER]: the sum is of what FILTER makes of the file
    local got
    if [ ! -f "$SRC/$2" ]; then
        timeout 1500 curl -fsSL --retry 6 --retry-connrefused --connect-timeout 30 -o "$SRC/$2.part" "$1" </dev/null ||
            die "cannot download $1"
        mv "$SRC/$2.part" "$SRC/$2"
    fi
    got=$("${4:-cat}" <"$SRC/$2" | sha)
    [ "$got" = "$3" ] || { rm -f "$SRC/$2"; die "$1 has the SHA-256 $got, not the pinned $3"; }
    echo "web-llvm: $2 has the pinned SHA-256"
}

run_logged() { # LOG CMD...: the output goes to LOG; a line now and then, and the end of it after a failure
    local log=$1 start=$SECONDS
    shift
    if ! "$@" </dev/null 2>&1 | tee "$log" | awk 'NR % 250 == 0 { print substr($0, 1, 150); fflush() }'; then
        grep -nE 'FAILED|error|Error' "$log" | cut -c1-400 | head -n 40 >&2 || true
        tail -n 40 "$log" | cut -c1-1000 >&2
        die "$1 failed after $((SECONDS - start)) s"
    fi
    echo "web-llvm: ${log##*/}: $((SECONDS - start)) s"
}

build() { # WORK: where emcc is
    local work=$1 emscripten llvm version f name
    emscripten=$(dirname "$(command -v emcc)")
    llvm=$(cd "$emscripten/../bin" && pwd -P)
    version=$("$llvm/clang" --version </dev/null | head -n 1)
    case $version in *" $COMMIT)") ;; *) die "Emscripten's own compiler is $version, not commit $COMMIT: change the pins here with it" ;; esac
    version=$(emcc --version </dev/null | head -n 1 | sed 's/^emcc ([^)]*) //')
    [ "$version" = "$EMSCRIPTEN" ] || die "Emscripten is $version, not $EMSCRIPTEN: change the pins here with it"
    [ ! -e "$OUT" ] || die "$OUT is there already"
    echo "web-llvm: $(nproc) processors, $(free -m | awk '/^Mem/ { print $2 }') MB of memory, $(df -BM --output=avail "$ROOT" | tail -n 1 | tr -d ' ') free"

    rm -rf "$work"
    mkdir -p "$work/llvm-project" "$work/tools"
    tar -xzf "$SRC/llvm-project.tar.gz" -C "$work/llvm-project" --strip-components=1 \
        --exclude='*/llvm/test' --exclude='*/clang/test' --exclude='*/lld/test' \
        "llvm-project-$COMMIT"/{llvm,clang,lld,cmake,third-party,libc,libunwind}
    tar -xzf "$SRC/cmake.tar.gz" -C "$work/tools" --strip-components=1
    python3 -m zipfile -e "$SRC/ninja.zip" "$work/tools/bin"
    chmod +x "$work/tools/bin/ninja"
    export PATH=$work/tools/bin:$PATH

    local source=$work/llvm-project/llvm
    run_logged "$work/generators-configure.log" cmake -G Ninja -S "$source" -B "$work/generators" "${COMMON[@]}" \
        -DLLVM_ENABLE_PROJECTS=clang
    run_logged "$work/generators.log" ninja -C "$work/generators" llvm-tblgen llvm-min-tblgen clang-tblgen

    # paths in the sources (assertions, error messages) are written without the directory
    local map="-ffile-prefix-map=$work=/web-llvm -ffile-prefix-map=$ROOT=/web-llvm"
    run_logged "$work/configure.log" emcmake cmake -G Ninja -S "$source" -B "$work/program" "${COMMON[@]}" "${PROGRAM[@]}" \
        "-DCMAKE_C_FLAGS=$map" "-DCMAKE_CXX_FLAGS=$map" "-DLLVM_NATIVE_TOOL_DIR=$work/generators/bin" \
        -DLLVM_EXTERNAL_PROJECTS=web-llvm "-DLLVM_EXTERNAL_WEB_LLVM_SOURCE_DIR=$ROOT/tools/web-llvm"
    run_logged "$work/program.log" ninja -C "$work/program" web-llvm
    echo "web-llvm: $(du -sm "$work" | cut -f1) MB in $work"
    if grep -lF "$ROOT" "$work"/program/bin/clang.{mjs,wasm}; then
        die "the files above have the build's directory in them"
    fi

    local new=$work/result
    mkdir -p "$new/licenses"
    cp "$work"/program/bin/clang.{mjs,wasm} "$new/"
    chmod 644 "$new"/clang.*
    for f in LLVM=$source/LICENSE.TXT Clang=$source/../clang/LICENSE.TXT LLD=$source/../lld/LICENSE.TXT \
        LLVM-Support=$source/include/llvm/Support/LICENSE.TXT LLVM-BLAKE3=$source/lib/Support/BLAKE3/LICENSE \
        LLVM-regex=$source/lib/Support/COPYRIGHT.regex Emscripten=$emscripten/LICENSE \
        musl=$emscripten/system/lib/libc/musl/COPYRIGHT libcxx=$emscripten/system/lib/libcxx/LICENSE.TXT \
        libcxxabi=$emscripten/system/lib/libcxxabi/LICENSE.TXT compiler-rt=$emscripten/system/lib/compiler-rt/LICENSE.TXT; do
        name=${f%%=*}
        cp "${f#*=}" "$new/licenses/$name.txt"
    done
    # parts of LLVM's support library that have a notice of their own in the source only
    for f in ConvertUTF.cpp MD5.cpp xxhash.cpp regstrlcpy.c UnicodeNameToCodepointGenerated.cpp=UNICODE,\ INC.\ LICENSE; do
        name=LLVM-${f%%.*}
        case $f in *=*) notice "$source/lib/Support/${f%%=*}" "${f#*=}" ;; *) notice "$source/lib/Support/$f" Copyright ;; esac >"$new/licenses/$name.txt"
        grep -q Copyright "$new/licenses/$name.txt" || die "${f%%=*} has no copyright notice at its start"
    done
    files "$new" | manifest >"$new.json"
    mv "$new.json" "$new/manifest.json"
    mv "$new" "$OUT"
}

manifest() { # of the list that files() makes, on standard input
    local list
    list=$(cat)
    jq -Rn --arg commit "$COMMIT" --arg source "$LLVM_SHA256" --arg emscripten "$EMSCRIPTEN" \
        --arg options "${COMMON[*]} ${PROGRAM[*]}" --arg id "$(printf '%s\n' "$list" | sha)" \
        '{format: 1, $id, llvm: {$commit, tar_sha256: $source}, $emscripten, $options,
          files: ([inputs / "\t" | {(.[0]): {size: (.[1] | tonumber), sha256: .[2]}}] | add)}' <<<"$list"
}

notice() { # FILE TEXT: the comment at its start, from the line with TEXT
    awk -v from="$2" 'index($0, from) { on = 1 } on { print } on && /\*\// { exit }' "$1"
}

files() { # DIR: name, size and SHA-256 of each file but the manifest; the id is the SHA-256 of this list
    (cd "$1" && find . -type f ! -name manifest.json | sed 's|^\./||' | LC_ALL=C sort | while read -r f; do
        printf '%s\t%s\t%s\n' "$f" "$(wc -c <"$f" | tr -d ' ')" "$(sha <"$f")"
    done)
}

verify() {
    local id pin
    [ -f "$OUT/manifest.json" ] || die "no $OUT/manifest.json"
    diff <(jq -r '.files | to_entries[] | "\(.key)\t\(.value.size)\t\(.value.sha256)"' "$OUT/manifest.json" | LC_ALL=C sort) <(files "$OUT") ||
        die "$OUT is not what its manifest says"
    id=$(files "$OUT" | sha) pin=$(grep -v '^#' "$PIN" || true)
    jq -r '"web-llvm: id \(.id)", (.files | to_entries[] | "web-llvm: \(.value.sha256)  \(.value.size)  \(.key)")' "$OUT/manifest.json"
    [ "$(jq -r .id "$OUT/manifest.json")" = "$id" ] || die "the id of $OUT is $id, not what its manifest says"
    [ "$id" = "$pin" ] || die "$OUT has the id $id, not $pin of $PIN, which says when to change it"
    diff <(jq -S . "$OUT/manifest.json") <(files "$OUT" | manifest | jq -S .) ||
        die "$OUT/manifest.json says something else about the build than scripts/web-llvm.sh"
}

cd "$ROOT"
case "${1:-} $#" in
"key 1")
    echo "web-llvm-$(for f in "${INPUTS[@]}"; do printf '%s\n' "$f"; cat "$f"; done | sha)"
    ;;
"fetch 1")
    mkdir -p "$SRC"
    fetch "https://github.com/llvm/llvm-project/archive/$COMMIT.tar.gz" llvm-project.tar.gz "$LLVM_SHA256" zcat
    fetch "https://github.com/Kitware/CMake/releases/download/v$CMAKE_VERSION/cmake-$CMAKE_VERSION-linux-x86_64.tar.gz" cmake.tar.gz "$CMAKE_SHA256"
    fetch "https://github.com/ninja-build/ninja/releases/download/v$NINJA_VERSION/ninja-linux.zip" ninja.zip "$NINJA_SHA256"
    ;;
"build 1" | "build 2")
    # before anything else, with emcc here or without: scripts/dev.sh passes it on only below
    [ "${GITHUB_ACTIONS:-}" = true ] || die "LLVM is built in CI only (docs/adr/1728-*.md)"
    name=${2:-a}
    case $name in *[!abcdefghijklmnopqrstuvwxyz0123456789]*) die "NAME has lower-case letters and digits, not '$name'" ;; esac
    if command -v emcc >/dev/null 2>&1; then
        build "$ROOT/build/web-llvm-work-$name"
        verify
    else
        QBOOSTER_DEV_TARGET=emscripten QBOOSTER_DEV_TIMEOUT=${QBOOSTER_DEV_TIMEOUT:-19800} scripts/dev.sh \
            env GITHUB_ACTIONS=true scripts/web-llvm.sh build "$name"
    fi
    ;;
"verify 1") verify ;;
"manifest 1") manifest ;;
*) die "usage: $0 key | fetch | build [NAME] | verify | manifest" ;;
esac
