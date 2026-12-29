#!/usr/bin/env bash
# Tests of what scripts/web-run.sh may replace and remove (docs/adr/1731-*.md), called by
# scripts/web-run-test.sh.
#
# usage: scripts/web-run-pages-test.sh
#
# The script runs in a small tree of its own, made here with mktemp under build/, with stand-ins for the
# compilers, and never on the directories of this checkout. Files put there beforehand, in directories
# with names like those the script uses, must be there afterwards. Needs jq and python3; no network.
set -uo pipefail

ROOT=$(cd "$(dirname "$0")/.." && pwd -P)
mkdir -p "$ROOT/build" || exit 2
S=$(mktemp -d "$ROOT/build/web-run-pages-test.XXXXXX") || exit 2
trap 'rm -rf -- "$S"' EXIT
T=$S/tree P=$S/tree/build/web-run-pages

mkdir -p "$S/bin" "$T/scripts" "$T/tools" "$T/runtime/backends" "$T/compiler/src" "$T/build/web-clang/include" "$T/build/web-clang/licenses" || exit 2
cp "$ROOT/scripts/web-run.sh" "$T/scripts/" || exit 2
cp -r "$ROOT/tools/web-run" "$T/tools/" || exit 2
cp -r "$ROOT/runtime/backends/browser" "$T/runtime/backends/" || exit 2
touch "$T/compiler/src/a.c" "$T/build/web-clang/clang.mjs" "$T/build/web-clang/a.wasm"
cat >"$T/scripts/web-kit.sh" <<'EOF'
#!/bin/sh
mkdir -p "$1/glue" "$1/lib" "$1/runtime" "$1/sys" "$1/clang" "$1/licenses" && echo '{}' >"$1/manifest.json"
EOF
# the compilers: write what follows -o
cat >"$S/bin/emcc" <<'EOF'
#!/bin/sh
[ ! -e "$STUBS_FAIL" ] || exit 1
while [ $# -gt 1 ]; do [ "$1" != -o ] || echo x >"$2"; shift; done
EOF
cp "$S/bin/emcc" "$S/bin/clang" || exit 2
# mv: cannot put a new page in its place while $STUBS_FAIL.mv is there
cat >"$S/bin/mv" <<'EOF'
#!/bin/sh
case "$1" in */new) [ ! -e "$STUBS_FAIL.mv" ] || exit 1 ;; esac
PATH=$STUBS_PATH exec mv "$@"
EOF
chmod +x "$S/bin/"* "$T/scripts/"*
export STUBS_FAIL=$S/fail STUBS_PATH=$PATH

fail=0
ok() { # NAME STATUS
    if [ "$2" -eq 0 ]; then echo "ok   $1"; else echo "FAIL $1"; head -n 5 "$S/log"; fail=$((fail + 1)); fi
}
run() { # ARGS...: web-run.sh in the tree
    PATH=$S/bin:$PATH timeout 60 "$T/scripts/web-run.sh" --build-only "$@" </dev/null >"$S/log" 2>&1
}
# every path of the tree and of what lies beside it, with links and contents, but for the pages NAME...
state() {
    local skip=(-name web-kit) n
    for n in "$@"; do skip+=(-o -path "./tree/build/web-run-pages/$n"); done
    (cd "$S" && find . \( "${skip[@]}" -o -path ./log -o -path './now*' \) -prune -o -type f -exec cksum {} + -o -type l -exec ls -l {} + -o -type d -print | sed 's/^l.* \.\//link .\//' | sort)
}
unchanged() { # WHAT NAME...: since the last keep
    local what=$1
    shift
    state "$@" >"$S/now2"
    diff "$S/now" "$S/now2" >>"$S/log"
    ok "$what" $?
}
refused() { # WHAT MESSAGE ARGS...: exit 2 with the message, and nothing changed
    local what=$1 message=$2 status
    shift 2
    state >"$S/now"
    run "$@"
    status=$?
    [ "$status" -eq 2 ] && grep -qF -- "$message" "$S/log"
    ok "$what: refused" $?
    unchanged "$what: nothing changed"
}

# names, before anything is made
for name in '' . .. a/b ../a a/ A aB a.b .work.x 'a b' 'a*' $'a\nb' é; do
    refused "the name '${name//$'\n'/\\n}'" "--name takes" --name "$name" 2>/dev/null
done
refused "no name" "--name needs a name" --name
refused "a path as in an earlier version" "usage:" --out build/x
[ ! -e "$P" ]
ok "no directory for pages after refused names" $?

# neighbours of the page 'one', of its parent and of the work directory
for d in "$P"/{one.new,one.old,one-2,two,.work.other,new,old} "$P.new" "$P.old" "$T/build"/{web-run,one,one.new,one.old}; do
    mkdir -p "$d" && echo keep >"$d/files.json" || exit 2
done
state one >"$S/now"
run --name one && [ -f "$P/one/index.html" ] && [ -f "$P/one/.made-by-web-run" ]
ok "a page is built" $?
unchanged "a new page: its neighbours stay, and no work directory" one
echo old >"$P/one/stray"
run --name one && [ -f "$P/one/index.html" ] && [ ! -e "$P/one/stray" ]
ok "a page of the script is replaced" $?
unchanged "a replaced page: its neighbours stay, and no work directory" one
run && [ -f "$P/page/index.html" ]
ok "the page without a name" $?
unchanged "the page without a name: its neighbours stay" one page

# builds that fail
touch "$S/fail"
state >"$S/now"
run --name one
[ $? -eq 2 ]
ok "a build that fails" $?
unchanged "a build that fails: the old page stays, and no work directory"
rm "$S/fail"
touch "$S/fail.mv"
state >"$S/now"
run --name one
[ $? -eq 2 ]
ok "a page that cannot be put in place" $?
unchanged "a page that cannot be put in place: the old one is back"
rm "$S/fail.mv"

# what the script did not make
refused "a directory with only a files.json" "is not a page of this script" --name two
mkdir "$P/three" "$P/three/.made-by-web-run"
refused "a directory in place of the mark" "is not a page of this script" --name three
echo keep >"$P/four"
refused "a file at the name" "is not a page of this script" --name four

# links, to a directory in the scratch tree that has the mark
cp -r "$P/one" "$S/target" || exit 2
ln -s "$S/target" "$P/five"
refused "a link at the name" "is a symbolic link" --name five
ln -s "$S/nowhere" "$P/six"
refused "a link to nothing at the name" "is a symbolic link" --name six
mkdir "$P/seven" && ln -s "$S/target/.made-by-web-run" "$P/seven/.made-by-web-run"
refused "a link as the mark" "is a symbolic link" --name seven
mv "$P" "$S/pages" && ln -s "$S/pages" "$P" || exit 2
refused "a link at build/web-run-pages" "web-run-pages is a symbolic link" --name one
rm "$P" && mv "$S/pages" "$P" || exit 2
mv "$T/build/web-kit" "$S/kit" && ln -s "$S/kit" "$T/build/web-kit" || exit 2
refused "a link at build/web-kit" "web-kit is a symbolic link" --name one
rm "$T/build/web-kit" && mv "$S/kit" "$T/build/web-kit" || exit 2
mv "$T/build" "$S/build" && ln -s "$S/build" "$T/build" || exit 2
refused "a link at build" "build is a symbolic link" --name one

[ "$fail" -eq 0 ] || { echo "web-run-pages-test: $fail failed"; exit 1; }
echo "web-run-pages-test: ok"
