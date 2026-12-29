#!/usr/bin/env bash
# Tests of scripts/fetch-web-llvm.sh on local repositories, with stand-ins for the compiler (docs/adr/1728-*.md).
# Run by make test; no network.
#
# usage: scripts/fetch-web-llvm-test.sh
set -uo pipefail

for t in jq git gzip; do
    command -v "$t" >/dev/null || { echo "skip fetch-web-llvm tests: $t is not installed"; exit 0; }
done
ROOT=$(cd "$(dirname "$0")/.." && pwd -P)
mkdir -p "$ROOT/build" || exit 2
T=$(mktemp -d "$ROOT/build/fetch-web-llvm-test.XXXXXX") || exit 2
trap 'rm -rf "$T"' EXIT
export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1
export GIT_AUTHOR_NAME=t GIT_AUTHOR_EMAIL=t@example.org GIT_COMMITTER_NAME=t GIT_COMMITTER_EMAIL=t@example.org
unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE GITHUB_OUTPUT GITHUB_STEP_SUMMARY GITHUB_ACTIONS
fail=0
ok() { # NAME STATUS
    if [ "$2" -eq 0 ]; then echo "ok   $1"; else echo "FAIL $1"; head -n 5 "$T/out"; fail=$((fail + 1)); fi
}
sum() { sha256sum | cut -d ' ' -f 1; }

W=$T/checkout OUT=$T/checkout/build/web-llvm PAGES=$T/pages
mkdir -p "$W/scripts" "$W/tools/web-llvm" || exit 2
cp "$ROOT"/scripts/{fetch-web-llvm,web-llvm}.sh "$W/scripts/" || exit 2

compiler() { # DIR TEXT: a stand-in with its manifest; prints its id
    mkdir -p "$1/licenses" && echo "glue $2" >"$1/clang.mjs" && echo "program $2" >"$1/clang.wasm" && echo licence >"$1/licenses/LLVM.txt" && echo musl >"$1/licenses/musl.txt" || exit 2
    (cd "$1" && for f in clang.mjs clang.wasm licenses/LLVM.txt licenses/musl.txt; do
        printf '%s\t%s\t%s\n' "$f" "$(wc -c <"$f" | tr -d ' ')" "$(sum <"$f")"
    done) >"$T/files.tsv"
    "$ROOT/scripts/web-llvm.sh" manifest <"$T/files.tsv" >"$1/manifest.json" || exit 2
    sum <"$T/files.tsv"
}
publish() { # DIR VERSION: as scripts/web-ide-publish.sh stores it
    local d=$PAGES/ide/v/$2/licenses/compiler f
    mkdir -p "$d" "$PAGES/ide/files" && cp "$1"/licenses/* "$1/manifest.json" "$d/" && echo 'what it is' >"$d/SOURCE.txt" || exit 2
    for f in clang.mjs clang.wasm; do gzip -9n <"$1/$f" >"$PAGES/ide/files/$(sum <"$1/$f").gz" || exit 2; done
}
commit() { git -C "$PAGES" add -A . && git -C "$PAGES" commit -q --allow-empty -m x || exit 2; }
run() { # ARGS...
    QBOOSTER_PAGES_REMOTE=${REMOTE:-file://$PAGES} timeout 100 "$W/scripts/fetch-web-llvm.sh" "$@" >"$T/out" 2>&1 </dev/null
}
clean() { [ -z "$(ls -A "$W/build" | grep -v '^web-llvm$')" ]; }

git init -q -b gh-pages "$PAGES" && git -C "$PAGES" config uploadpack.allowFilter true && git -C "$PAGES" config core.autocrlf false || exit 2
old=$(compiler "$T/old" old) id=$(compiler "$T/new" new)
echo "$id" >"$W/tools/web-llvm/manifest.id"
mkdir -p "$PAGES/ide/v/0000/licenses/compiler" && echo 'before there was a manifest' >"$PAGES/ide/v/0000/licenses/compiler/SOURCE.txt" || exit 2
publish "$T/old" aaaa
commit

run
[ $? -eq 3 ] && grep -qF "no published version has the compiler with the id $id" "$T/out" && [ ! -e "$OUT" ] && clean
ok "only another compiler is published" $?
publish "$T/new" bbbb
commit
run && diff -r "$T/new" "$OUT" >"$T/diff" && [ "$(tail -n 1 "$T/out")" = "$OUT" ] && clean
ok "the published compiler, byte for byte" $?
REMOTE=file://$T/none run
ok "nothing is asked for when it is there" $?
rm -rf "$OUT" && cp -r "$T/old" "$OUT" && run && diff -r "$T/new" "$OUT" >"$T/diff"
ok "an older one is replaced" $?

refused() { # NAME TEXT COMMAND...: what is published is changed by COMMAND
    local name=$1 text=$2 status
    shift 2
    rm -rf "$OUT" && cp -r "$T/old" "$OUT" && (cd "$PAGES" && eval "$*") && commit
    run
    status=$?
    [ $status -eq 1 ] && grep -qF -- "$text" "$T/out" && diff -r "$T/old" "$OUT" >"$T/diff" && clean
    ok "refused, and the one from before is still there: $name" $?
    git -C "$PAGES" revert --no-edit HEAD >/dev/null || exit 2
}
gz=ide/files/$(sum <"$T/new/clang.wasm").gz m=ide/v/bbbb/licenses/compiler
refused "another program" "but it is another one" 'echo other | gzip >$gz'
refused "a damaged file" "is damaged" 'echo other >$gz'
refused "a file that is not there" "is not in the branch" 'git rm -q $gz'
refused "another notice" "but it is another one" 'echo x >>$m/musl.txt'
refused "a manifest without one of the files" "but it is another one" 'jq "del(.files[\"licenses/musl.txt\"])" $m/manifest.json >"$T/m" && cp "$T/m" $m/manifest.json'
refused "a manifest with a file elsewhere" "is not a file of the compiler" 'jq ".files[\"../x.txt\"] = .files[\"clang.mjs\"]" $m/manifest.json >"$T/m" && cp "$T/m" $m/manifest.json'
refused "a manifest with another commit" "but it is another one" 'jq ".llvm.commit = \"1\"" $m/manifest.json >"$T/m" && cp "$T/m" $m/manifest.json'
refused "a manifest without files" "has no list of files" 'jq "{id}" $m/manifest.json >"$T/m" && cp "$T/m" $m/manifest.json'

# a faulty version, and one after it by name that is whole
publish "$T/new" cccc
echo x >>"$PAGES/$m/musl.txt"
commit
rm -rf "$OUT"
run && diff -r "$T/new" "$OUT" >"$T/diff" && grep -qF "$m says" "$T/out" && [ "$(tail -n 1 "$T/out")" = "$OUT" ] && clean
ok "after a faulty version the next one is taken" $?
rm -r "$PAGES/ide/v/cccc" && commit

rm -rf "$OUT"
REMOTE=file://$T/none run
[ $? -eq 3 ] && [ "$(grep -c 'cannot read the branch' "$T/out")" = 3 ] && [ ! -e "$OUT" ] && clean
ok "a branch that cannot be read, in three tries" $?

# --or-build, with stand-ins for the build
stub() { printf '#!/usr/bin/env bash\necho "$*" >>"%s/ran"\n%s\n' "$T" "$1" >"$W/scripts/web-llvm.sh" && chmod +x "$W/scripts/web-llvm.sh" && rm -f "$T"/{ran,output,summary} || exit 2; }
build() { GITHUB_OUTPUT=$T/output GITHUB_STEP_SUMMARY=$T/summary run --or-build; }
stub '[ "$1" != build ] || mkdir -p build/web-llvm'
build && [ ! -e "$T/output" ] && ! grep -qx build "$T/ran"
ok "with --or-build nothing is built that is published" $?
rm -rf "$OUT"
stub 'case $1 in verify) exit 1 ;; build) mkdir -p build/web-llvm ;; esac'
build && [ "$(cat "$T/output")" = built=true ] && [ "$(tr '\n' ' ' <"$T/ran")" = 'verify fetch build ' ] && grep -qF "$m says" "$T/out"
ok "with --or-build, when only a faulty version is published, it is built" $?
rm -rf "$OUT"
echo "$(printf '%064d' 0)" >"$W/tools/web-llvm/manifest.id"
stub '[ "$1" != build ] || mkdir -p build/web-llvm'
build && [ "$(cat "$T/output")" = built=true ] && [ "$(tr '\n' ' ' <"$T/ran")" = 'fetch build ' ]
ok "with --or-build a new one is built" $?
rm -rf "$OUT"
for step in fetch build; do
    stub "[ \"\$1\" != $step ]"
    build
    [ $? -eq 1 ] && [ ! -e "$T/output" ] && grep -q '^::error::.*the site keeps the version it has' "$T/out" && grep -q 'deploys nothing' "$T/summary"
    ok "with --or-build, when its $step fails, the run says what follows" $?
done
run --other
[ $? -eq 1 ] && grep -q '^fetch-web-llvm: usage' "$T/out"
ok "another option is refused" $?

[ "$fail" -eq 0 ] || { echo "fetch-web-llvm-test: $fail failed" >&2; exit 1; }
echo "fetch-web-llvm-test: ok"
