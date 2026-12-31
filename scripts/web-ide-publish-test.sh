#!/usr/bin/env bash
# Tests of what is published of the browser IDE (docs/adr/1767-*.md): scripts/web-ide-stage.sh, web-ide.sh's
# notices, web-ide-publish.sh, web-site.sh and the guard web-ide-check.sh, which must refuse every file that is not
# an approved one. In a copy of the scripts, with QB64-PE's own files and with stand-ins for the compilers. No
# network; needs node, emcc's file_packager.py and QB64-PE. Part of scripts/web-ide-test.sh.
#
# usage: scripts/web-ide-publish-test.sh
set -uo pipefail
export LC_ALL=C

ROOT=$(cd "$(dirname "$0")/.." && pwd -P)
QB=${QBOOSTER_QB64PE_DIR:-/opt/qb64pe}
for c in node emcc python3 jq; do command -v "$c" >/dev/null 2>&1 || { echo "web-ide-publish-test: no $c here" >&2; exit 2; }; done
PACKAGER=$(dirname "$(command -v emcc)")/tools/file_packager.py
mkdir -p "$ROOT/build" || exit 2
T=$(mktemp -d "$ROOT/build/web-ide-publish-test.XXXXXX") || exit 2
trap 'rm -rf "$T"' EXIT
fail=0
ok() { # NAME STATUS
    if [ "$2" -eq 0 ]; then echo "ok   $1"; else echo "FAIL $1"; head -n 5 "$T/log"; fail=$((fail + 1)); fi
}
: >"$T/log"

# --- the page, by scripts/web-ide.sh
W=$T/checkout
mkdir -p "$W/build/web-llvm/licenses" "$W/runtime" "$T/bin" && cp -r "$ROOT"/{scripts,tools,apps,LICENSE,THIRD_PARTY_NOTICES.md} "$W/" &&
    cp -r "$ROOT"/runtime/{backends,core,gfx,lib} "$W/runtime/" && ln -s "$ROOT/compiler" "$W/compiler" || exit 2
# a stand-in for our own compiler, which is the pinned one in this copy
C=$W/build/web-llvm
echo compiler >"$C/clang.mjs" && printf '\0asm compiler' >"$C/clang.wasm" && echo 'licence of LLVM' >"$C/licenses/LLVM.txt" && echo 'licence of Unicode' >"$C/licenses/LLVM-Unicode.txt" || exit 2
(cd "$C" && find . -type f | sed 's|^\./||' | sort | while read -r f; do printf '%s\t%s\t%s\n' "$f" "$(stat -c %s "$f")" "$(sha256sum <"$f" | cut -c 1-64)"; done) >"$T/files.tsv"
ID=$(sha256sum <"$T/files.tsv" | cut -c 1-64)
echo "$ID" >"$W/tools/web-llvm/manifest.id"
"$ROOT/scripts/web-llvm.sh" manifest <"$T/files.tsv" >"$C/manifest.json" || exit 2
stub() { printf '#!/usr/bin/env bash\n%s\n' "$2" >"$1" && chmod +x "$1" || exit 2; }
stub "$T/bin/emcc" ':'
# the run page: its own files, and a file of each kind that the Builder downloads
cat >"$W/scripts/web-run.sh" <<'EOF'
#!/usr/bin/env bash
p=build/web-run-pages/web-ide
rm -rf "$p" && mkdir -p "$p"/{program,qbooster} "$p"/kit/{glue,lib,licenses,runtime/core,sys/include/bits} || exit 2
cp tools/web-run/{build,frame,worker,page}.mjs tools/web-run/index.html "$p/" && cp tools/web-run/program.js runtime/backends/browser/page.js "$p/program/" || exit 2
echo '<script src="program.js"></script>' >"$p/program/index.html"
cp -r build/web-llvm "$p/clang" && mv "$p/clang/manifest.json" "$p/clang/licenses/" && echo 'what the compiler is' >"$p/clang/licenses/SOURCE.txt" || exit 2
echo '{}' >"$p/kit/manifest.json"; echo glue >"$p/kit/glue/program.js"; echo lib >"$p/kit/lib/libqbrt.a"; echo types >"$p/kit/sys/include/bits/alltypes.h"
cp runtime/core/qbrt.h "$p/kit/runtime/core/"; echo loader >"$p/qbooster/qbooster.mjs"; printf '\0asm qbooster' >"$p/qbooster/qbooster.wasm"
cp LICENSE "$p/kit/licenses/QBooster.txt"; cp THIRD_PARTY_NOTICES.md "$p/kit/licenses/QBooster-third-party.md"
for n in Emscripten LLVM musl; do echo "licence of $n" >"$p/kit/licenses/$n.txt"; done
cd "$p" && node -e 'const fs = require("fs"), { createHash } = require("crypto"), files = {};
for (const path of process.argv.slice(1)) { const b = fs.readFileSync(path); files[path] = { size: b.length, sha256: createHash("sha256").update(b).digest("hex") }; }
fs.writeFileSync("files.json", JSON.stringify({ id: "1", files }))' $(find clang kit qbooster -type f ! -path '*/licenses/*' | sort)
EOF
# the IDE itself: what the options ask for, and a module with the text that marks it
cat >"$W/scripts/web-build.sh" <<EOF
#!/usr/bin/env bash
out=\${@: -1} config=
mkdir -p "\$out/jspi" && cp runtime/backends/browser/{index.html,page.js} "\$out/" || exit 2
while [ \$# -gt 2 ]; do
    case "\$1" in
    --data) (cd "\$out" && python3 "$PACKAGER" qb64pe.data --js-output=qb64pe.data.js --preload "\$2") >/dev/null 2>&1 || exit 2 ;;
    --fixed-args) config+='  "fixedArgs": true,'\$'\\n' ;;
    --credits) config+='  "credits": true,'\$'\\n' ;;
    --touch) config+="  \\"touch\\": \$(tr -d '\\n' <<<"\$2"),"\$'\\n' ;;
    --shell) config+="  \\"shell\\": \\"\$2\\","\$'\\n' ;;
    esac
    shift
done
printf 'var qbrtConfig = {\\n%s  "name": "qb64pe"\\n};\\n' "\$config" >"\$out/config.js"
echo loader >"\$out/jspi/qb64pe.js"
printf '\\0asm..web-ide: this is the QB64-PE IDE' >"\$out/jspi/qb64pe.wasm"
echo '1 page.js' >"\$out/sizes.txt"
: >>"\$QBOOSTER_CC_CACHE/.used"
EOF
chmod +x "$W"/scripts/*.sh
build() { PATH=$T/bin:$PATH QBOOSTER_QB64PE_DIR=$QB timeout 300 "$W/scripts/web-ide.sh" --build-only </dev/null >"$T/log" 2>&1; }
publish() { timeout 60 "$W/scripts/web-ide-publish.sh" "$@" </dev/null >"$T/log" 2>&1; }
build
ok "the page is built" $?
P=$W/build/web-ide/page
[ ! -e "$W/build/web-ide/stage/internal/help" ] && [ ! -e "$W/build/web-ide/stage/internal/support/converter" ] && [ -f "$W/build/web-ide/stage/internal/support/color/color32.bi" ]
ok "the IDE's files are there, without help files and converters" $?
cmp -s "$QB/licenses/license_qb64.txt" "$P/licenses/QB64-PE.txt" && [ "$(cd "$P/licenses" && find . -type f | wc -l)" = "$(grep -o 'href="licenses/' "$P/credits.html" | wc -l)" ] &&
    ! grep -q '^@' "$P/credits.html" && grep -qx 'what the compiler is' "$P/credits.html"
ok "the credits link to every notice and say what the compiler is" $?

# --- what is published
OUT=$W/build/web-apps/web-app-ide
publish "$OUT"
ok "publish" $?
V=$(ls "$OUT/ide/v")
(cd "$OUT" && find . -type f | sed 's|^\./||' | grep -v '^ide/files/' | sed "s|$V|V|" | sort) >"$T/got"
{
    echo page/index.html
    grep -v -e '^#' -e '\*' "$ROOT/tools/web-ide/published.txt" | sed 's|^|ide/v/V/|'
    printf 'ide/v/V/licenses/compiler/%s\n' LLVM.txt LLVM-Unicode.txt SOURCE.txt
} | sort >"$T/want"
diff "$T/want" "$T/got" >"$T/log"
ok "exactly the files of published.txt" $?
[ "$(ls "$OUT/ide/files" | wc -l)" = "$(jq '.files | length' "$OUT/ide/v/$V/run/files.json")" ] && grep -q "content=\"$V\"" "$OUT/page/index.html" && ! grep -qE '@[A-Z_]+@' "$OUT/page/index.html"
ok "the Builder's files, and a page that names the version" $?
cp -r "$OUT" "$T/first" && sleep 1.1 && publish "$OUT" && diff -r "$T/first" "$OUT" >"$T/log"
ok "the same again gives the same names and bytes" $?
echo '// more' >>"$P/web-ide/panel.mjs"
publish "$OUT" && [ "$(ls "$OUT/ide/v")" != "$V" ] && diff -r "$T/first/ide/files" "$OUT/ide/files" >"$T/log"
ok "a changed script gives another version of the same files" $?
cp "$ROOT/tools/web-ide/panel.mjs" "$P/web-ide/"
rm "$P/licenses/kit/musl.txt"
publish "$OUT"
[ $? -eq 2 ] && grep -q 'has no licenses/kit/musl.txt' "$T/log"
ok "a page without one of the files is refused" $?
echo 'licence of musl' >"$P/licenses/kit/musl.txt"
mkdir "$T/mine" && echo mine >"$T/mine/note"
publish "$T/mine"
[ $? -eq 2 ] && [ "$(cat "$T/mine/note")" = mine ]
ok "a directory that is not its own is left alone" $?
publish "$OUT"
ok "after a refusal it publishes again" $?

# --- in the site: the manifest with the IDE alone
jq '{ apps: [.apps[] | select(.name == "ide")] }' "$ROOT/apps/apps.json" >"$T/m.json"
SITE=$T/site
"$W/scripts/web-site.sh" --out "$SITE" --manifest "$T/m.json" --pages "$W/build/web-apps" </dev/null >"$T/log" 2>&1
ok "the site takes it, and its check passes" $?
[ "$(ls "$SITE/apps/ide")" = index.html ] && [ -d "$SITE/ide/v/$V" ] && [ "$(jq -r '.apps[0].action' "$SITE/apps.json")" = "Go to the" ]
ok "the page at apps/ide/, the version at ide/v/" $?

check() { "$W/scripts/apps-check.sh" --manifest "$T/m.json" --site "$T/bad" </dev/null >"$T/log" 2>&1; }
refuses() { # NAME TEXT COMMAND...: the site is refused with TEXT after COMMAND in it, where $v is the version
    local name=$1 text=$2
    shift 2
    rm -rf "$T/bad" && cp -r "$SITE" "$T/bad" || exit 2
    (cd "$T/bad" && v=ide/v/$V && eval "$*") >"$T/log" 2>&1 || { ok "guard: $name (cannot make it)" 1; return; }
    check
    [ $? -ne 0 ] && grep -qF -- "$text" "$T/log"
    ok "guard: $name" $?
}
rm -rf "$T/bad" && cp -r "$SITE" "$T/bad" && check
ok "guard: a copy of the site as it is" $?
NOT="not one of the files that may be published"
refuses "a help file" "$NOT" 'mkdir -p $v/internal/help && echo x >$v/internal/help/PRINT.txt'
refuses "the IDE's source" "$NOT" 'echo x >$v/qb64pe.bas'
refuses "a file of the IDE's source by another name" "a file of the QB64-PE IDE's source" 'cp "$QB/source/ide/ide_global.bas" $v/licenses/compiler/x.txt'
refuses "a file of it beside the gallery" "is a file of the QB64-PE IDE's source" 'mkdir -p copy && cp "$QB/source/qb64pe.bas" copy/about.txt'
refuses "the folder that a visitor's browser has for it" "only in a visitor's browser" 'mkdir -p files/qb64pe-4.5.0/source && echo x >files/qb64pe-4.5.0/source/x.txt'
refuses "translated C" "$NOT" 'echo x >$v/run/qb64pe.c'
refuses "a build log" "$NOT" 'echo x >$v/build.log'
refuses "a screenshot" "$NOT" 'echo x >$v/shot.png'
refuses "a file among the compiler's notices that is no text" "$NOT" 'echo x >$v/licenses/compiler/x.wasm'
refuses "a directory among the compiler's notices" "$NOT" 'mkdir $v/licenses/compiler/x && echo x >$v/licenses/compiler/x/x.txt'
refuses "the run page" "$NOT" 'echo x >$v/run/index.html'
refuses "a symbolic link" "no plain file" 'rm $v/page.js && ln -s ../../../runtime/page.js $v/page.js'
refuses "an empty file" "no plain file" ': >$v/licenses/QB64-PE.txt'
refuses "no credits" "has no credits.html" 'rm $v/credits.html'
refuses "no notices of the compiler" "has no licenses/compiler/*.txt" 'rm -r $v/licenses/compiler'
refuses "a notice without a link" "does not link to licenses/QB64-PE.txt" 'sed -i "/licenses.QB64-PE/d" $v/credits.html'
refuses "a second version" "not exactly the version" 'cp -r $v ide/v/other'
refuses "a page that names another version" "not exactly the version" 'sed -i "s/content=\"[0-9a-f]\{8\}/content=\"00000000/" apps/ide/index.html'
refuses "a page that names none" "does not name one version" 'sed -i /ide-version/d apps/ide/index.html'
refuses "a place that was not filled in" "was not filled in" 'echo @RUN_MB@ >>apps/ide/index.html'
refuses "more in apps/ide" "other files than index.html" 'cp $v/config.js apps/ide/'
refuses "more in ide" "not exactly files/ and v/" 'mkdir ide/shots'
refuses "a script that is not this checkout's" "is not this checkout's tools/web-ide/shell.mjs" 'echo >>$v/web-ide/shell.mjs'
refuses "a page.js that is not this checkout's" "is not this checkout's runtime/backends/browser/page.js" 'echo >>$v/run/program/page.js'
refuses "a page that takes arguments from its address" "no fixedArgs" 'sed -i /fixedArgs/d $v/config.js'
refuses "a page without a link to the credits" "does not link to the credits" 'sed -i /credits/d $v/config.js'
refuses "a page without the IDE's keys for a phone" "no keys for the IDE's actions" 'sed -i /actions/d $v/config.js'
refuses "another module" "is not the IDE's module" 'printf "\0asm" >$v/jspi/qb64pe.wasm'
refuses "a data package with more bytes" "has bytes of no file" 'echo x >>$v/qb64pe.data'
refuses "a data package with another file's content" "has other files than" 'printf X | dd of=$v/qb64pe.data bs=1 seek=100 conv=notrunc'
pack='rm -rf "$T/data" && cp -r "$W/build/web-ide/stage" "$T/data" && mkdir -p "$T/data/$(dirname "$add")" && echo x >"$T/data/$add" && (cd $v && python3 "$PACKAGER" qb64pe.data --js-output=qb64pe.data.js --preload "$T/data@/app")'
add=internal/temp/none
refuses "a data package with another file" "has other files than" "$pack"
add=internal/help/PRINT.txt
refuses "a data package with a help file" "internal/help/PRINT.txt" "$pack"
add=internal/support/converter/QB45BIN.bas
refuses "a data package with a converter" "internal/support/converter/QB45BIN.bas" "$pack"
add=source/qb64pe.bas
refuses "a data package with the source" "source/qb64pe.bas" "$pack"
lists() { jq "$1" "ide/v/$V/run/files.json" >"$T/files.json" && cp "$T/files.json" "ide/v/$V/run/files.json"; }
refuses "a Builder's file of another kind" "is not of the compiler, the kit or qbooster" 'lists ".files[\"kit/qb64pe.c\"] = .files[\"kit/manifest.json\"]"'
refuses "a Builder's file from another place" "has not the address of its content" 'lists ".files[\"kit/manifest.json\"].url = \"https://example.org/x.gz\""'
refuses "a file that files.json does not list" "has other files than files.json lists" 'echo x | gzip >ide/files/x.gz'
refuses "a Builder's file that is missing" "is not there or damaged" 'rm "ide/files/$(jq -r ".files[\"kit/lib/libqbrt.a\"].sha256" $v/run/files.json).gz"'
refuses "a Builder's file with another content" "is not the file its name says" 'echo x | gzip >"ide/files/$(jq -r ".files[\"kit/lib/libqbrt.a\"].sha256" $v/run/files.json).gz"'
swap() { # PATH TEXT: a file of the Builder with TEXT under its right name
    local h
    h=$(printf '%s' "$2" | sha256sum | cut -c 1-64)
    rm "ide/files/$(jq -r ".files[\"$1\"].sha256" "ide/v/$V/run/files.json").gz" && printf '%s' "$2" | gzip >"ide/files/$h.gz" &&
        lists ".files[\"$1\"] |= (.sha256 = \"$h\" | .url = \"../../../files/$h.gz\")"
}
refuses "another compiler" "not $ID of tools/web-llvm/manifest.id" 'swap clang/clang.wasm "another compiler"'
refuses "another notice of the compiler" "not $ID of tools/web-llvm/manifest.id" 'echo x >>$v/licenses/compiler/LLVM-Unicode.txt'
refuses "one notice less of the compiler" "not $ID of tools/web-llvm/manifest.id" 'rm $v/licenses/compiler/LLVM-Unicode.txt'
refuses "a manifest of another compiler" "is not that of the compiler" 'echo "{\"id\": \"1\"}" >$v/licenses/compiler/manifest.json'
m='$v/licenses/compiler/manifest.json'
for change in '.llvm.commit = "1"' '.emscripten = "7.0.4 (1)"' '.options = ""' '.files = {}' 'del(.files["clang.wasm"])'; do
    refuses "the compiler's manifest with $change" "is not that of the compiler" "jq '$change' $m >\$T/m && cp \$T/m $m"
done
refuses "no manifest of the compiler" "has no licenses/compiler/manifest.json" 'rm $v/licenses/compiler/manifest.json'
refuses "the files of the interim compiler" "clang/llvm.core.wasm is not of the compiler, the kit or qbooster" 'lists ".files[\"clang/llvm.core.wasm\"] = .files[\"clang/clang.wasm\"]"'
refuses "headers with the compiler" "clang/include/limits.h is not of the compiler, the kit or qbooster" 'lists ".files[\"clang/include/limits.h\"] = .files[\"kit/manifest.json\"]"'
refuses "the IDE itself as a Builder's file" "is of the IDE itself" 'swap kit/lib/libqbrt.a "web-ide: this is the QB64-PE IDE"'
refuses "the IDE's source as a Builder's file" ".gz is a file of the QB64-PE IDE's source" 'h=$(sha256sum <"$QB/source/ide/ide_global.bas" | cut -c 1-64) && gzip -c "$QB/source/ide/ide_global.bas" >ide/files/$h.gz && lists ".files[\"kit/lib/libqbrt.a\"] |= (.sha256 = \"$h\" | .url = \"../../../files/$h.gz\")"'
refuses "a header of another runtime" "is not this checkout's runtime/core/qbrt.h" 'swap kit/runtime/core/qbrt.h other'
refuses "a second copy beside the gallery" "whose place is ide/ only" 'mkdir -p copy && cp $v/jspi/qb64pe.wasm copy/x.txt'
refuses "the IDE's config elsewhere" "whose place is ide/ only" 'mkdir -p copy && cp $v/config.js copy/'
refuses "the IDE's glue elsewhere" "whose place is ide/ only" 'mkdir -p copy && cp $v/jspi/qb64pe.js copy/game.js'
refuses "the IDE's credits elsewhere" "whose place is ide/ only" 'mkdir -p copy && cp $v/credits.html copy/about.html'
refuses "the compiler elsewhere, unpacked under another name" "whose place is ide/ only" 'mkdir -p copy && gzip -dc "ide/files/$(jq -r ".files[\"clang/clang.mjs\"].sha256" $v/run/files.json).gz" >copy/x.txt'
refuses "the compiler elsewhere, as it is stored" "whose place is ide/ only" 'mkdir -p copy && cp "ide/files/$(jq -r ".files[\"clang/clang.wasm\"].sha256" $v/run/files.json).gz" copy/x.txt'
refuses "a card without a link to the credits" "does not link to the credits" 'sed -i s,credits.html,other.html, apps.json'
refuses "the compiler elsewhere" "not a file of the gallery" 'mkdir -p clang && printf "\0asm" >clang/clang.wasm'
refuses "more than the budget" "over its budget" 'jq ".apps[0].size_budget_mb = 0.01" "$T/m.json" >"$T/m2.json" && cp "$T/m.json" "$T/m1.json" && cp "$T/m2.json" "$T/m.json"'
cp "$T/m1.json" "$T/m.json"
jq '.apps[0].publishable = false' "$T/m.json" >"$T/m2.json" && cp "$T/m2.json" "$T/m.json"
refuses "a manifest in which it is not publishable" "the publishable apps are []" ':'

[ "$fail" -eq 0 ] || { echo "web-ide-publish-test: $fail failed" >&2; exit 1; }
echo "web-ide-publish-test: ok"
