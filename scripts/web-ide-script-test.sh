#!/usr/bin/env bash
# Tests of scripts/web-ide-source.mjs, on a made-up source, and of what scripts/web-ide.sh replaces and
# removes, in a made-up checkout with stand-ins for the builds; and, with the real compilers, that a failed
# build shows nothing of the source (scripts/web-ide-log.mjs). No QB64-PE, no network; needs node and emcc.
# Everything is in a directory that this test makes under build/. Part of scripts/web-ide-test.sh.
#
# usage: scripts/web-ide-script-test.sh
set -uo pipefail

ROOT=$(cd "$(dirname "$0")/.." && pwd -P)
for c in node emcc python3; do command -v "$c" >/dev/null 2>&1 || { echo "web-ide-script-test: no $c here" >&2; exit 2; }; done
NODE=$(command -v node) EMCC=$(command -v emcc)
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
  "insertions": [{ "file": "sub/two.bas", "line": 1, "text": "added" }] }
EOF
    cat >"$T/data/standins.mjs" <<'EOF'
export const STANDINS = [{ "word": "_WORD$", "value": "\"\"", "call": true, "issue": 1, "uses": { "main.bas": 1 } },
  { "word": "_KEYWORD", "value": "0", "issue": 2, "uses": { "main.bas": 1 } }];
EOF
    echo 'export const PLACES = [];' >"$T/data/own-places.mjs"
    node "$SRC" --sites "$T/src" >"$T/data/shell-sites.txt" </dev/null || exit 2
}
copy() { timeout 60 node "$SRC" --data "$T/data" "$T/src" "$T/out" </dev/null >"$T/log" 2>&1; }
refused() { # NAME TEXT: the copy is refused with one line that has TEXT, and nothing is written
    copy
    [ $? -eq 1 ] && grep -qF -- "$2" "$T/log" && [ ! -e "$T/out" ] && ! grep -qF 'rm x' "$T/log"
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
fresh; sed -i 's/"text": "added" }\]/"text": "first" }, { "file": "sub\/two.bas", "line": 0, "text": "top" }, { "file": "sub\/two.bas", "line": 1, "text": "second" }]/' "$T/data/source.json"
copy
printf 'top\na = 1\nfirst\nsecond\n_SHELLHIDE "b"\ncaf\xe9$ = ""\n' | cmp -s - "$T/out/sub/two.bas"
ok "source: insertions at one line stay in the order of source.json" $?
fresh; sed -i 's/"line": 1,/"line": 1, "inside": true, "optional": true,/' "$T/data/source.json"
refused "a place that own-places.mjs does not have" "own-places.mjs: not the places of the insertions"
{ echo 'export const PLACES = ['; node "$SRC" --data "$T/data" --places "$T/src" </dev/null; echo '];'; } >"$T/data/own-places.mjs"
copy && printf 'a = 1\nadded\n_SHELLHIDE "b"\ncaf\xe9$ = ""\n' | cmp -s - "$T/out/sub/two.bas"
ok "source: the places that --places prints" $?
grep -q '"text":"added","optional":true}' "$T/data/own-places.mjs"
ok "source: and which of them is optional" $?
fresh; copy || exit 2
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
fresh; sed -i 's/"issue": 2, "uses": { "main.bas": 1 }/"issue": 2, "uses": { "main.bas": 2 }/' "$T/data/standins.mjs"
refused "another number of uses" "main.bas: 1 uses of _KEYWORD, not 2 as in standins.mjs (#2)"
fresh; sed -i 's/, "sub\/two.bas": "[0-9a-f]*"//' "$T/data/source.json"
refused "a changed file without a SHA-256" "sub/two.bas: changed, but source.json has no SHA-256 for it"

# --- scripts/web-ide.sh in a made-up checkout
W=$T/checkout
stub() { mkdir -p "$(dirname "$1")" && printf '#!/usr/bin/env bash\n%s\n' "$2" >"$1" && chmod +x "$1" || exit 2; }
fresh_checkout() {
    rm -rf "$W" "$T/bin" "$T/qb" "$T/elsewhere"
    mkdir -p "$W/scripts" "$W/tools/web-ide" "$W/build/web-llvm" "$T/elsewhere" "$T/qb/source" "$T/qb/settings" "$T/qb/internal/help" \
        "$T/qb/internal/support/converter" "$T/qb/internal/c/parts/core/gl_header_for_parsing" "$T/qb/licenses" || exit 2
    touch "$T/qb/internal/help/x.txt" "$T/qb/internal/support/converter/x.bas" "$T/qb/internal/support/x.bi" && echo licence >"$T/qb/licenses/license_qb64.txt"
    echo keep >"$T/elsewhere/keep"
    printf 'UseGuiDialogs=True\nExeToSourceFolderFirstTimeMsg=False\nWhiteListQB64FirstTimeMsg=False\n' >"$T/qb/settings/config.ini"
    touch "$W/build/web-llvm/clang.wasm" "$T/qb/source/qb64pe.bas" "$W/tools/web-ide/shell.mjs" "$W/tools/web-ide/panel.mjs" "$W"/tools/web-ide/{commands,files,help,inside,own,own-files,own-places,standins,unsaved}.mjs "$W/tools/web-ide/insert.bas"
    cp "$ROOT/tools/web-ide/credits.html" "$W/tools/web-ide/" && cp "$ROOT"/scripts/web-ide{.sh,-log.mjs,-stage.sh} "$W/scripts/" && ln -s "$ROOT/compiler" "$W/compiler" || exit 2
    stub "$T/bin/emcc" ':'
    stub "$T/bin/node" "case \$1 in *-source.mjs) mkdir -p \"\$(dirname \"\$3\")\" && cp -r \"\$2\" \"\$3\" ;; *) exec '$NODE' \"\$@\" ;; esac"
    stub "$W/scripts/web-run.sh" '[ "$*" = "--build-only --name web-ide --compiler own" ] || exit 1; p=build/web-run-pages/web-ide; mkdir -p $p/{kit,clang}/licenses && echo run >$p/index.html && echo m >$p/kit/licenses/musl.txt && echo "Compiler <1> & more" >$p/clang/licenses/SOURCE.txt'
    stub "$W/scripts/web-build.sh" 'out=${@: -1}; [ ! -e build/broken ] || exit 1; mkdir "$out" && echo "$RANDOM" >"$out/index.html"; echo used >>"$QBOOSTER_CC_CACHE/.used"; touch "$QBOOSTER_CC_CACHE/used.o"'
}
TRACE=
ide() { env PATH="$T/bin:$PATH" QBOOSTER_QB64PE_DIR="$T/qb" ${TRACE:+SHELLOPTS=xtrace} timeout 300 "$W/scripts/web-ide.sh" --build-only "$@" </dev/null >"$T/log" 2>&1; }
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
[ -f "$W/build/web-ide/stage/internal/support/x.bi" ] && [ ! -e "$W/build/web-ide/stage/internal/help" ] && [ ! -e "$W/build/web-ide/stage/internal/support/converter" ]
ok "script: neither help files nor converters" $?
c=$W/build/web-ide/page/credits.html
grep -q '^Compiler &lt;1&gt; &amp; more$' "$c" && grep -q 'href="licenses/kit/musl.txt">musl<' "$c" && grep -q 'href="licenses/compiler/SOURCE.txt"' "$c" &&
    [ "$(cat "$W/build/web-ide/page/licenses/QB64-PE.txt")" = licence ] && ! grep -q '^@' "$c"
ok "script: the credits name the compiler in use and link to its notices" $?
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
for part in tree stage new new.obj page objects build.log objects/.used objects/.stored; do
    fresh_checkout
    ide || ok "script: a build before a link" 1
    rm -rf "$W/build/web-ide/$part"
    mkdir "$T/elsewhere/dir" && touch "$T/elsewhere/dir/old.o" || exit 2
    case $part in build.log | objects/*) to=keep ;; *) to=dir ;; esac
    ln -s "$T/elsewhere/$to" "$W/build/web-ide/$part"
    refuses "a symbolic link at $part" "$W/build/web-ide/$part is a symbolic link"
    [ "$(ls -A "$T/elsewhere/dir")" = old.o ] && [ -L "$W/build/web-ide/$part" ]
    ok "script: and its target is as it was" $?
done
fresh_checkout
sed -i 's/UseGuiDialogs/Other/' "$T/qb/settings/config.ini"
refuses "an install without the setting" "has no UseGuiDialogs"
for args in "--port" "--port x" "--other"; do
    # shellcheck disable=SC2086
    ide $args
    ok "script: $args is refused" "$(($? != 2))"
done

# --- what a failed build shows: the real compilers, on a made-up program with a marked line
MARKED=markerzqx
fresh_checkout
# not by the emcc below, which adds to what it compiles
timeout 900 make --no-print-directory -s -C "$ROOT" TARGET=wasm BACKEND=browser WASM=jspi all </dev/null >"$T/log" 2>&1 || { head -n 20 "$T/log"; exit 2; }
stub "$W/scripts/web-build.sh" "exec '$ROOT/scripts/web-build.sh' \"\$@\""
ln -s "$(dirname "$EMCC")/tools" "$T/bin/tools"
printf 'static int %s(void) { int %s_too = 1; return 2; }\n' $MARKED $MARKED >"$T/warning.h"
printf 'int %s = %s_gone; // %s\n' $MARKED $MARKED $MARKED >"$T/error.h"
printf '#pragma message "%s"\n#error %s\n' $MARKED $MARKED >"$T/message.h"
printf 'int %s_gone(void);\nint %s(void) { return %s_gone(); }\n' $MARKED $MARKED $MARKED >"$T/link.c"
hides() { # NAME PROGRAM ADDED LINE: emcc with ADDED fails for PROGRAM; LINE is shown and the mark is not
    local s
    printf '%b' "$2" >"$T/qb/source/qb64pe.bas"
    # shellcheck disable=SC2016
    stub "$T/bin/emcc" "case \" \$* \" in *' -c '*) kind=c ;; *' -o '*) kind=link ;; *) kind= ;; esac
        added='$3'
        [ \"\${added%%:*}\" = \"\$kind\" ] || added=
        exec '$EMCC' \"\$@\" \${added#*:}"
    for TRACE in '' 1; do
        rm -rf "$W/build/web-ide"
        ide
        s=$?
        if [ -z "$TRACE" ]; then
            [ $s -eq 2 ] && grep -qi $MARKED "$W/build/web-ide/build.log" && grep -qE -- "$4" "$T/log" && ! grep -qi $MARKED "$T/log"
        else
            # its own lines may end the build before the stage in question
            [ $s -eq 2 ] && grep -q '^+' "$W/build/web-ide/build.log" && ! grep -qi $MARKED "$T/log"
        fi
        s=$?
        [ $s -eq 0 ] || head -n 20 "$T/log"
        ok "log: $1${TRACE:+, with a trace of the shell}" $s
    done
    TRACE=
}
hides "a type that qbooster refuses" "PRINT 1\nDIM x AS $MARKED\n" '' '^qb64pe\.bas:2: error: TYPE \.\.\. is not defined$'
hides "a SUB that qbooster refuses" "PRINT 1\n$MARKED 1, 2\n" '' '^qb64pe\.bas:2: error: SUB \.\.\. is not defined$'
hides "a file that qbooster misses" "'\$INCLUDE:'$MARKED.bi'\n" '' '^qb64pe\.bas:1: error: cannot open include file \.\.\.$'
hides "a warning of clang" 'PRINT 1\n' "c:-include $T/warning.h" "^$T/warning\.h:1:[0-9]+: warning: unused (variable|function) \.\.\."
hides "an error of clang" 'PRINT 1\n' "c:-include $T/error.h" "^$T/error\.h:1:[0-9]+: error: use of undeclared identifier \.\.\.$"
hides "messages of the source" 'PRINT 1\n' "c:-include $T/message.h" "^$T/message\.h:2:[0-9]+: error: \.\.\.$"
hides "an error of the linker" 'PRINT 1\n' "link:$T/link.c -Wl,--export=$MARKED" '^(wasm-ld: )?error: undefined symbol$'
cat >"$T/lines.log" <<'EOF'
/a/b.c:3:5: error: passing 'int *' to 'mark_t' (aka 'mark'), did you mean 'mark_u'? [-Werror,-Wincompatible-pointer-types]
/a/b.c:3:5: warning: missing terminating ' character in mark [-Winvalid-pp-token]
/a/b.c:3:5: error: requirement 'x == 'mark'' failed
emcc: error: '/x/clang mark: a' failed (returned 1)
EOF
"$NODE" "$ROOT/scripts/web-ide-log.mjs" "$T/lines.log" >"$T/log" </dev/null
diff "$T/log" - <<EOF
/a/b.c:3:5: error: passing ... to ... (aka ...), did you mean ...? [-Werror,-Wincompatible-pointer-types]
/a/b.c:3:5: warning: missing terminating ...
/a/b.c:3:5: error: requirement ...
emcc: error: ... failed (returned 1)
0 more lines are only in $T/lines.log
EOF
ok "log: what stands between and after quotations" $?
rm "$T/bin/tools" && mkdir "$T/bin/tools" && printf 'raise Exception("%s")\n' $MARKED >"$T/bin/tools/file_packager.py"
hides "an exception of the packager" 'PRINT 1\n' '' 'more lines are only in'

[ "$fail" -eq 0 ] || { echo "web-ide-script-test: $fail failed" >&2; exit 1; }
echo "web-ide-script-test: ok"
