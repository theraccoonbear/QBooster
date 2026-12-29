#!/usr/bin/env bash
# Tests of scripts/web-llvm.sh in a made-up checkout with stand-ins for every tool (docs/adr/1728-*.md):
# nothing of LLVM is built, fetched or read. Run by make test; no network.
#
# usage: scripts/web-llvm-script-test.sh
#
#   1. build refuses to start outside CI, with emcc on the PATH (in the dev container) or without, before any
#      tool is run and before anything is written; in CI it starts the container and passes that on;
#   2. verify accepts only the files whose id is in tools/web-llvm/manifest.id: not a changed, missing or
#      added file, nor files with a manifest of their own that fits them, nor a manifest that says something else
#      about the build.
set -uo pipefail

if ! command -v jq >/dev/null; then
    echo "skip web-llvm script tests: jq is not installed"
    exit 0
fi
ROOT=$(cd "$(dirname "$0")/.." && pwd -P)
mkdir -p "$ROOT/build" || exit 2
T=$(mktemp -d "$ROOT/build/web-llvm-script-test.XXXXXX") || exit 2
trap 'rm -rf "$T"' EXIT
fail=0
ok() { # NAME STATUS
    if [ "$2" -eq 0 ]; then echo "ok   $1"; else echo "FAIL $1"; head -n 5 "$T/out"; fail=$((fail + 1)); fi
}

mkdir -p "$T/scripts" "$T/tools/web-llvm" "$T/build/web-llvm-src" "$T/bin" "$T/none" || exit 2
cp "$ROOT/scripts/web-llvm.sh" "$T/scripts/" || exit 2
touch "$T"/build/web-llvm-src/{llvm-project.tar.gz,cmake.tar.gz,ninja.zip}
printf '#!/bin/sh\necho "$0 $*" >>"%s/ran"\nexit 9\n' "$T" >"$T/bin/emcc"
chmod +x "$T/bin/emcc"
for t in clang cmake ninja emcmake tar python3 nproc free podman docker; do cp "$T/bin/emcc" "$T/bin/$t" || exit 2; done
cp "$T/bin/emcc" "$T/scripts/dev.sh"
cp "$T/bin/tar" "$T/none/" && cp "$T/bin/podman" "$T/none/" && cp "$T/bin/docker" "$T/none/" || exit 2
before=$(cd "$T" && find . | LC_ALL=C sort)

refused() { # NAME CMD...
    local name=$1 status
    shift
    rm -f "$T/ran" "$T/out"
    timeout 60 "$@" "$T/scripts/web-llvm.sh" build >"$T/out" 2>&1 </dev/null
    status=$?
    [ "$status" -eq 1 ] && grep -qx 'web-llvm: LLVM is built in CI only (docs/adr/1728-\*.md)' "$T/out" && [ ! -e "$T/ran" ] &&
        rm "$T/out" && [ "$(cd "$T" && find . | LC_ALL=C sort)" = "$before" ]
    ok "refused, with nothing run or written: $name" $?
}
refused "where emcc is" env -u GITHUB_ACTIONS PATH="$T/bin:$PATH"
refused "where emcc is, GITHUB_ACTIONS empty" env GITHUB_ACTIONS= PATH="$T/bin:$PATH"
refused "where emcc is, GITHUB_ACTIONS=false" env GITHUB_ACTIONS=false PATH="$T/bin:$PATH"
refused "where emcc is, CI=true alone" env -u GITHUB_ACTIONS CI=true PATH="$T/bin:$PATH"
refused "without emcc" env -u GITHUB_ACTIONS PATH="$T/none:/usr/bin:/bin"

# in CI, without emcc: only the stand-in for scripts/dev.sh is run
if PATH=/usr/bin:/bin command -v emcc >/dev/null; then
    echo "skip the start of the container: emcc is in /usr/bin"
else
    rm -f "$T/ran"
    timeout 60 env GITHUB_ACTIONS=true PATH="$T/none:/usr/bin:/bin" "$T/scripts/web-llvm.sh" build again >"$T/out" 2>&1 </dev/null
    [ "$(cat "$T/ran")" = "scripts/dev.sh env GITHUB_ACTIONS=true scripts/web-llvm.sh build again" ]
    ok "in CI the container is started, and told that it is CI" $?
fi

sum() { sha256sum | cut -d ' ' -f 1; }
manifest() { # writes the manifest that fits the files of build/web-llvm, and prints its id
    (cd "$T/build/web-llvm" && for f in clang.mjs clang.wasm licenses/LLVM.txt; do
        [ ! -f "$f" ] || printf '%s\t%s\t%s\n' "$f" "$(wc -c <"$f" | tr -d ' ')" "$(sum <"$f")"
    done) >"$T/files.tsv"
    "$T/scripts/web-llvm.sh" manifest <"$T/files.tsv" >"$T/build/web-llvm/manifest.json"
    sum <"$T/files.tsv"
}
fresh() {
    rm -rf "$T/build/web-llvm" && mkdir -p "$T/build/web-llvm/licenses" || exit 2
    echo glue >"$T/build/web-llvm/clang.mjs"
    echo program >"$T/build/web-llvm/clang.wasm"
    echo licence >"$T/build/web-llvm/licenses/LLVM.txt"
    manifest >"$T/id"
    { echo '# a comment'; cat "$T/id"; } >"$T/tools/web-llvm/manifest.id"
}
verify() { timeout 60 "$T/scripts/web-llvm.sh" verify >"$T/out" 2>&1 </dev/null; }
wrong() { # NAME TEXT
    ! verify && grep -qF "$2" "$T/out"
    ok "not accepted: $1" $?
}
fresh
verify && grep -qx "web-llvm: id $(cat "$T/id")" "$T/out"
ok "the pinned files are accepted" $?
echo x >>"$T/build/web-llvm/clang.wasm"
wrong "a changed file" "is not what its manifest says"
manifest >/dev/null
wrong "a changed file with a manifest that fits it" "manifest.id"
grep -qx "web-llvm: id $(jq -r .id "$T/build/web-llvm/manifest.json")" "$T/out"
ok "the new id is printed" $?
jq --arg id "$(cat "$T/id")" '.id = $id' "$T/build/web-llvm/manifest.json" >"$T/m" && mv "$T/m" "$T/build/web-llvm/manifest.json"
wrong "a changed file with a manifest that has the pinned id" "not what its manifest says"
fresh
rm "$T/build/web-llvm/licenses/LLVM.txt"
wrong "a missing file" "is not what its manifest says"
manifest >/dev/null
wrong "a missing file that the manifest does not have either" "manifest.id"
fresh
echo x >"$T/build/web-llvm/more"
wrong "a file more" "is not what its manifest says"
for change in '.llvm.commit = "1"' '.llvm.tar_sha256 = "1"' '.emscripten = "7.0.4 (1)"' '.options = ""' '.more = 1' 'del(.llvm)'; do
    fresh
    jq "$change" "$T/build/web-llvm/manifest.json" >"$T/m" && mv "$T/m" "$T/build/web-llvm/manifest.json"
    wrong "a manifest with $change" "says something else about the build"
done
for change in '.files = {}' 'del(.files)' 'del(.files["licenses/LLVM.txt"])'; do
    fresh
    jq "$change" "$T/build/web-llvm/manifest.json" >"$T/m" && mv "$T/m" "$T/build/web-llvm/manifest.json"
    wrong "a manifest with $change" "is not what its manifest says"
done
fresh
rm "$T/build/web-llvm/manifest.json"
wrong "no manifest" "no "
fresh
echo '# no id' >"$T/tools/web-llvm/manifest.id"
wrong "no pin" "manifest.id"

pins=$(grep -vc '^#' "$ROOT/tools/web-llvm/manifest.id")
[ "$pins" = 1 ] && grep -v '^#' "$ROOT/tools/web-llvm/manifest.id" | grep -qxE '[0-9a-f]{64}'
ok "tools/web-llvm/manifest.id has one id" $?

[ "$fail" -eq 0 ] || { echo "web-llvm-script-test: $fail failed" >&2; exit 1; }
echo "web-llvm-script-test: ok"
