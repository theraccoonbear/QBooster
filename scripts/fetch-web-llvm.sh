#!/usr/bin/env bash
# Put the page's own Clang and LLD (docs/adr/1728-*.md) in build/web-llvm without building them: from the
# branch of this repository's Pages site, where they are a part of the browser IDE (docs/adr/1767-*.md).
#
# usage: scripts/fetch-web-llvm.sh [--or-build]
#
# Nothing is done when build/web-llvm is already the build whose id is in tools/web-llvm/manifest.id. Else a
# version of the IDE is looked for whose compiler has that id (ide/v/VERSION/licenses/compiler/manifest.json). The
# licence texts are beside that file, clang.mjs and clang.wasm are in ide/files/. scripts/web-llvm.sh verify
# then checks every file: only the pinned build is accepted, wherever it comes from.
#
# Exit status 3: no version has it, or the branch cannot be read in three tries. 1: a version says that it has it,
# but its files are other ones. In both cases a build/web-llvm that was there before is left as it is.
#
# --or-build, in CI only: when no version has it, scripts/web-llvm.sh builds it, which takes about 25 minutes and
# adds the line built=true to $GITHUB_OUTPUT. That is so only for a new id. If the build fails too, the run
# says what that means for the site.
#
# Runs on the host or a CI runner, with network: git, gzip, jq and sha256sum. QBOOSTER_PAGES_REMOTE names another
# repository than the origin of this checkout.
set -uo pipefail
export LC_ALL=C GIT_TERMINAL_PROMPT=0

ROOT=$(cd "$(dirname "$0")/.." && pwd -P)
OUT=$ROOT/build/web-llvm
say() { echo "fetch-web-llvm: $*" >&2; }
die() { say "$*"; exit 1; }
[ $# -eq 0 ] || { [ $# -eq 1 ] && [ "$1" = --or-build ]; } || die "usage: $0 [--or-build]"
cd "$ROOT" || exit 1
[ ! -L "$OUT" ] || die "$OUT is a symbolic link; nothing was changed"
if [ -d "$OUT" ] && scripts/web-llvm.sh verify >/dev/null 2>&1; then
    echo "$OUT"
    exit 0
fi

mkdir -p "$ROOT/build" || exit 1
WORK=$(mktemp -d "$ROOT/build/.fetch-web-llvm.XXXXXX") || exit 1
trap 'rm -rf "$WORK"' EXIT
ID=$(grep -v '^#' tools/web-llvm/manifest.id)
[[ $ID =~ ^[0-9a-f]{64}$ ]] || die "tools/web-llvm/manifest.id has no id"
REMOTE=${QBOOSTER_PAGES_REMOTE:-$(git remote get-url origin)} || die "this checkout has no origin"

# commits and directories come with the fetch, a file when it is read
pages() { timeout 900 git -C "$WORK/pages" "$@" </dev/null; }
published() { # the pinned build into $WORK/new. Status 3: no version has it, 2: the branch cannot be read
    local m sha name path from=
    rm -rf "$WORK/pages" "$WORK/new"
    git init -q "$WORK/pages" && pages config core.autocrlf false && pages remote add origin "$REMOTE" &&
        pages fetch -q --no-tags --depth=1 --filter=blob:none origin +refs/heads/gh-pages:refs/heads/pages &&
        pages ls-tree -r --name-only pages ide >"$WORK/paths" || return 2
    while IFS= read -r m; do
        pages cat-file blob "pages:$m" >"$WORK/manifest.json" || return 2
        if [ "$(jq -r .id "$WORK/manifest.json" 2>/dev/null)" = "$ID" ]; then
            from=${m%/*}
            break
        fi
    done < <(grep '^ide/v/[0-9a-f]*/licenses/compiler/manifest\.json$' "$WORK/paths")
    [ -n "$from" ] || return 3

    jq -r '.files | to_entries[] | "\(.value.sha256) \(.key)"' "$WORK/manifest.json" >"$WORK/files" && [ -s "$WORK/files" ] || die "$from/manifest.json has no list of files"
    while read -r sha name; do
        path=
        if [[ $name =~ ^clang\.(mjs|wasm)$ ]]; then path=ide/files/$sha.gz; fi
        if [[ $name =~ ^licenses/[A-Za-z0-9-]+\.txt$ ]]; then path=$from/${name#licenses/}; fi
        [ -n "$path" ] || die "$from/manifest.json: $name is not a file of the compiler"
        grep -qxF -- "$path" "$WORK/paths" || die "$path, for $name, is not in the branch"
        printf '%s %s\n' "$path" "$name"
    done <"$WORK/files" >"$WORK/wanted"
    # all of them in one request
    cut -d ' ' -f 1 "$WORK/wanted" | tr '\n' '\0' | (cd "$WORK/pages" && xargs -0 timeout 900 git checkout -q pages --) || return 2

    mkdir -p "$WORK/new/licenses" && cp "$WORK/manifest.json" "$WORK/new/" || exit 1
    while read -r path name; do
        case "$path" in *.gz) gzip -dc "$WORK/pages/$path" ;; *) cat "$WORK/pages/$path" ;; esac >"$WORK/new/$name" 2>/dev/null || die "$path is damaged"
    done <"$WORK/wanted"
}

for try in 1 2 3; do
    published
    status=$?
    [ "$status" -eq 2 ] || break
    say "try $try: cannot read the branch gh-pages of $REMOTE"
    [ "$try" -eq 3 ] || sleep 3
done
if [ "$status" -eq 0 ]; then
    [ ! -e "$OUT" ] || mv "$OUT" "$WORK/old" || exit 1
    mv "$WORK/new" "$OUT" || exit 1
    if ! scripts/web-llvm.sh verify >"$WORK/log" 2>&1; then
        tail -n 3 "$WORK/log" >&2
        rm -rf "$OUT"
        [ ! -e "$WORK/old" ] || mv "$WORK/old" "$OUT"
        die "a published version says that its compiler has the id $ID, but it is another one"
    fi
    echo "$OUT"
    exit 0
fi
[ "$status" -ne 3 ] || say "no published version has the compiler with the id $ID"
[ "${1:-}" = --or-build ] || exit 3

scripts/web-llvm.sh fetch && scripts/web-llvm.sh build && { echo built=true >>"${GITHUB_OUTPUT:-/dev/null}"; exit 0; }
no="There is no compiler for the browser IDE: the Actions cache and the published site do not have the build of tools/web-llvm/manifest.id, and it could not be built here. This run deploys nothing, so the site keeps the version it has, with its compiler."
echo "::error::$no"
echo "$no" >>"${GITHUB_STEP_SUMMARY:-/dev/null}"
exit 1
