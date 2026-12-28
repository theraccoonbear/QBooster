#!/usr/bin/env bash
# Checks that no workflow keeps or publishes the page that compiles BASIC, its compiler or its kit
# (docs/adr/1731-*.md): publishing them needs an explicit go-ahead. Run by make test; no network.
#
# usage: scripts/web-unpublished-test.sh
#
# Every path: of a step in .github, a single value or a list, must take in no file of build/web-run,
# build/web-kit or build/web-clang: that covers what is uploaded as an artifact, which is all that the
# site, the PR previews and the releases are made of, and what is cached. Nothing of them may be
# tracked by git either. scripts/apps-check.sh --site checks the finished site itself.
set -uo pipefail

ROOT=$(cd "$(dirname "$0")/.." && pwd -P)
mkdir -p "$ROOT/build" || exit 2
T=$(mktemp -d "$ROOT/build/web-unpublished-test.XXXXXX") || exit 2
trap 'rm -rf "$T"' EXIT
FILES=(build/web-run/index.html build/web-run/clang/llvm.core.wasm build/web-kit/lib/libqbrt.a build/web-kit/manifest.json
    build/web-clang/llvm.core.wasm build/web-clang/clang.mjs)

paths() { # FILE: the values of its path: keys, one a line
    awk '
        inlist { match($0, /^ */); if (NF && RLENGTH > indent) { sub(/^ +/, ""); print; next } if (NF) inlist = 0 }
        /^ *(- )?path: *[|>]/ { match($0, /^ *(- )?/); indent = RLENGTH; inlist = 1; next }
        /^ *(- )?path: / { sub(/^ *(- )?path: */, ""); sub(/ +#.*/, ""); gsub(/["\047]/, ""); print }
    ' "$1"
}
takes() { # DIR: prints each path: under DIR that takes in one of FILES
    local f p file
    while IFS= read -r f; do
        while IFS= read -r p; do
            [ "${p#!}" = "$p" ] || continue
            # an expression can be anything; the workspace is the checkout
            p=$(sed -E 's|\$\{\{ *github\.workspace *\}\}/?||; s|\$\{\{[^}]*\}\}|*|g; s|^\./||; s|/+$||' <<<"$p")
            for file in "${FILES[@]}"; do
                # shellcheck disable=SC2053
                if [ -z "$p" ] || [ "$p" = . ] || [[ $file == $p || $file == $p/* ]]; then
                    echo "$f: path ${p:-.} takes in $file"
                    break
                fi
            done
        done < <(paths "$f")
    done < <(find "$1" -name '*.yml' -o -name '*.yaml')
}

fail=0
ok() { # NAME STATUS
    if [ "$2" -eq 0 ]; then echo "ok   $1"; else echo "FAIL $1"; fail=$((fail + 1)); fi
}

n=$(find "$ROOT/.github" -name '*.yml' | while IFS= read -r f; do paths "$f"; done | wc -l)
[ "$n" -gt 50 ]
ok "the workflows' paths are read ($n)" $?
takes "$ROOT/.github" >"$T/found"
head -n 20 "$T/found"
[ ! -s "$T/found" ]
ok "no workflow takes them in" $?

for p in build/web-run/ build/web-kit 'build/web-clang/*.wasm' build build/ 'build/*' 'build/web*/' . './build/web-run' '"build/web-run"' \
    '${{ github.workspace }}/build/web-kit/' 'build/web-${{ matrix.x }}/'; do
    rm -rf "$T/w" && mkdir "$T/w" || exit 2
    printf 'steps:\n  - uses: x\n    with:\n      name: a\n      path: %s\n' "$p" >"$T/w/a.yml"
    [ -n "$(takes "$T/w")" ]
    ok "found: path: $p" $?
    printf 'steps:\n  - uses: x\n    with:\n      path: |\n        build/other/\n        %s\n      name: a\n' "${p//\"/}" >"$T/w/a.yml"
    [ -n "$(takes "$T/w")" ]
    ok "found in a list: $p" $?
done
printf 'steps:\n  - with:\n      path: build/web/\n  - with:\n      path: |\n        build/web-test/*.png\n        build/web-apps/a/\n' >"$T/w/a.yml"
[ -z "$(takes "$T/w")" ]
ok "other paths are not found" $?

if git -C "$ROOT" rev-parse --git-dir >/dev/null 2>&1; then
    tracked=$(git -C "$ROOT" ls-files -- 'build/*' '*.wasm' '*.tgz' '*.stub')
    [ -z "$tracked" ]
    ok "none is tracked by git ${tracked:0:200}" $?
fi

[ "$fail" -eq 0 ] || { echo "web-unpublished-test: $fail failed" >&2; exit 1; }
echo "web-unpublished-test: ok"
