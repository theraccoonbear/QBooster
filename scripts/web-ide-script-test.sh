#!/usr/bin/env bash
# Tests of scripts/web-ide-source.mjs, on a made-up source, and of what scripts/web-ide.sh replaces and
# removes, in a made-up checkout with stand-ins for the builds. No compiler, no QB64-PE, no network; needs
# node. Everything is in a directory that this test makes under build/. Part of scripts/web-ide-test.sh.
#
# usage: scripts/web-ide-script-test.sh
set -uo pipefail

ROOT=$(cd "$(dirname "$0")/.." && pwd -P)
command -v node >/dev/null 2>&1 || { echo "web-ide-script-test: no node here" >&2; exit 2; }
mkdir -p "$ROOT/build" || exit 2
T=$(mktemp -d "$ROOT/build/web-ide-script-test.XXXXXX") || exit 2
trap 'rm -rf "$T"' EXIT
fail=0
ok() { # NAME STATUS
    if [ "$2" -eq 0 ]; then echo "ok   $1"; else echo "FAIL $1"; fail=$((fail + 1)); fi
}

# --- the scratch copy of the source
SRC=$ROOT/scripts/web-ide-source.mjs
sum() { sha256sum "$1" | cut -d ' ' -f 1; }
fresh() {
    rm -rf "$T/src" "$T/data" "$T/out"
    mkdir -p "$T/src/sub" "$T/data" || exit 2
    printf '%s\n' "PRINT _WORD\$(1, (2)) + \"_WORD\$(3) SHELL\" ' _WORD\$(4)" 'SHELL "ls"' 'x = _KEYWORD: _keyword2 = 1' 'END' >"$T/src/main.bas"
    printf 'a = 1\n_SHELLHIDE "b"\ncaf\xe9$ = ""\n' >"$T/src/sub/two.bas"
    printf 'SUB added\nEND SUB\n' >"$T/data/insert.bas"
    cat >"$T/data/source.json" <<EOF
{ "files": { "main.bas": "$(sum "$T/src/main.bas")", "sub/two.bas": "$(sum "$T/src/sub/two.bas")" },
  "append": "main.bas",
  "insertions": [{ "file": "sub/two.bas", "line": 1, "text": "added" }],
  "standins": [{ "word": "_WORD$", "value": "\"\"", "call": true, "issue": 1, "uses": { "main.bas": 1 } },
    { "word": "_KEYWORD", "value": "0", "issue": 2, "uses": { "main.bas": 1 } }] }
EOF
    node "$SRC" --sites "$T/src" >"$T/data/shell-sites.txt" </dev/null || exit 2
}
copy() { timeout 60 node "$SRC" --data "$T/data" "$T/src" "$T/out" </dev/null >"$T/log" 2>&1; }
refused() { # NAME TEXT: the copy is refused with one line that has TEXT, and nothing is written
    copy
    [ $? -eq 1 ] && grep -qF -- "$2" "$T/log" && [ ! -e "$T/out" ]
    local s=$?
    [ $s -eq 0 ] || head -n 5 "$T/log"
    ok "source: $1" $s
}

fresh
[ "$(cut -d ' ' -f 1 "$T/data/shell-sites.txt" | tr '\n' ' ')" = "main.bas:2 sub/two.bas:2 " ]
ok "source: the SHELL sites, without those in strings and comments" $?
copy
printf '%s\n' "PRINT \"\" + \"_WORD\$(3) SHELL\" ' _WORD\$(4)" 'SHELL "ls"' 'x = 0: _keyword2 = 1' 'END' '' 'SUB added' 'END SUB' >"$T/want"
cmp -s "$T/want" "$T/out/main.bas"
ok "source: stand-ins outside strings and comments, insert.bas at the end" $?
printf 'a = 1\nadded\n_SHELLHIDE "b"\ncaf\xe9$ = ""\n' | cmp -s - "$T/out/sub/two.bas"
ok "source: the insertion, and bytes that are not UTF-8 as they were" $?
copy
[ $? -eq 1 ] && grep -q 'already there; nothing was changed' "$T/log" && cmp -s "$T/want" "$T/out/main.bas"
ok "source: an output that is there is refused" $?
fresh; echo "' more" >>"$T/src/sub/two.bas"
refused "a changed file" "sub/two.bas: not the file the insertions are for"
fresh; rm "$T/src/sub/two.bas"
refused "a missing file" "sub/two.bas: not there, but source.json has an insertion for it"
fresh; echo 'SHELL "rm x"' >"$T/src/new.bas"
refused "a new SHELL" "new.bas:1: a SHELL that is not in shell-sites.txt"
fresh; echo "main.bas:9 $(sum "$T/want")" >>"$T/data/shell-sites.txt"
refused "a SHELL that is gone" "main.bas:9: no longer the SHELL"
fresh; sed -i 's/"line": 1/"line": 40/' "$T/data/source.json"
refused "no line for an insertion" "sub/two.bas: no line 40 to insert after"
fresh; sed -i 's/"issue": 2, "uses": { "main.bas": 1 }/"issue": 2, "uses": { "main.bas": 2 }/' "$T/data/source.json"
refused "another number of uses" "main.bas: 1 uses of _KEYWORD, not 2 as in source.json (#2)"
fresh; sed -i 's/, "sub\/two.bas": "[0-9a-f]*"//' "$T/data/source.json"
refused "a changed file without a SHA-256" "sub/two.bas: changed, but source.json has no SHA-256 for it"

# --- scripts/web-ide.sh in a made-up checkout
W=$T/checkout
stub() { mkdir -p "$(dirname "$1")" && printf '#!/usr/bin/env bash\n%s\n' "$2" >"$1" && chmod +x "$1" || exit 2; }
fresh_checkout() {
    rm -rf "$W" "$T/bin" "$T/qb" "$T/elsewhere"
    mkdir -p "$W/scripts" "$W/tools/web-ide" "$W/build/web-clang" "$T/elsewhere" "$T/qb/source" "$T/qb/settings" "$T/qb/internal/help" \
        "$T/qb/internal/support" "$T/qb/internal/c/parts/core/gl_header_for_parsing" || exit 2
    echo keep >"$T/elsewhere/keep"
    printf 'UseGuiDialogs=True\nExeToSourceFolderFirstTimeMsg=False\nWhiteListQB64FirstTimeMsg=False\n' >"$T/qb/settings/config.ini"
    touch "$W/build/web-clang/clang.mjs" "$T/qb/source/qb64pe.bas" "$W/tools/web-ide/shell.mjs" "$W/tools/web-ide/panel.mjs"
    cp "$ROOT/scripts/web-ide.sh" "$W/scripts/" || exit 2
    stub "$T/bin/emcc" ':'
    stub "$T/bin/node" 'mkdir -p "${@: -1}"'
    stub "$W/scripts/web-run.sh" 'mkdir -p build/web-run-pages/web-ide && echo run >build/web-run-pages/web-ide/index.html'
    stub "$W/scripts/web-build.sh" 'out=${@: -1}; [ ! -e build/broken ] || exit 1; mkdir "$out" && echo "$RANDOM" >"$out/index.html"; echo used >>"$QBOOSTER_CC_CACHE/.used"; touch "$QBOOSTER_CC_CACHE/used.o"'
}
ide() { PATH=$T/bin:$PATH QBOOSTER_QB64PE_DIR=$T/qb timeout 60 "$W/scripts/web-ide.sh" --build-only "$@" </dev/null >"$T/log" 2>&1; }
refuses() { # NAME TEXT
    ide
    [ $? -eq 2 ] && grep -qF -- "$2" "$T/log" && [ "$(cat "$T/elsewhere/keep")" = keep ]
    local s=$?
    [ $s -eq 0 ] || head -n 5 "$T/log"
    ok "script: $1" $s
}

fresh_checkout
ide && [ -s "$W/build/web-ide/page/index.html" ] && [ -f "$W/build/web-ide/page/run/index.html" ] && [ -f "$W/build/web-ide/page/web-ide/shell.mjs" ] &&
    grep -q '^UseGuiDialogs=False' "$W/build/web-ide/stage/settings/config.ini"
ok "script: a build" $?
echo mine >"$W/build/web-ide/note.txt"
touch "$W/build/web-ide/objects/old.o" "$W/build/web-ide/objects/mine.txt" "$W/build/other"
ide && [ ! -e "$W/build/web-ide/objects/old.o" ] && [ -e "$W/build/web-ide/objects/used.o" ] && [ -e "$W/build/web-ide/objects/mine.txt" ] &&
    [ "$(cat "$W/build/web-ide/note.txt")" = mine ] && [ -e "$W/build/other" ]
ok "script: a second build removes its own old files only" $?
was=$(cat "$W/build/web-ide/page/index.html")
touch "$W/build/broken"
ide
[ $? -eq 2 ] && [ "$(cat "$W/build/web-ide/page/index.html")" = "$was" ]
ok "script: a build that fails leaves the last page" $?
fresh_checkout
mkdir "$W/build/web-ide" && echo mine >"$W/build/web-ide/page"
refuses "a directory it did not make" "nothing was changed"
[ "$(cat "$W/build/web-ide/page")" = mine ] && [ "$(ls -A "$W/build/web-ide")" = page ]
ok "script: and that directory is as it was" $?
fresh_checkout
touch "$T/elsewhere/.made-by-web-ide" && mkdir "$T/elsewhere/page" && ln -s "$T/elsewhere" "$W/build/web-ide"
refuses "a symbolic link to a marked directory" "is a symbolic link"
[ -d "$T/elsewhere/page" ]
ok "script: and its target is as it was" $?
fresh_checkout
mv "$W/build" "$T/elsewhere/build" && ln -s "$T/elsewhere/build" "$W/build"
refuses "a build/ that is a symbolic link" "is a symbolic link"
fresh_checkout
sed -i 's/UseGuiDialogs/Other/' "$T/qb/settings/config.ini"
refuses "an install without the setting" "has no UseGuiDialogs"
for args in "--port" "--port x" "--other"; do
    # shellcheck disable=SC2086
    ide $args
    ok "script: $args is refused" "$(($? != 2))"
done

[ "$fail" -eq 0 ] || { echo "web-ide-script-test: $fail failed" >&2; exit 1; }
echo "web-ide-script-test: ok"
