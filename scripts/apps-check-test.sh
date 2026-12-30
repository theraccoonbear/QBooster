#!/usr/bin/env bash
# Tests of the apps manifest and the site assembly: scripts/apps-check.sh,
# scripts/web-site.sh and scripts/web-runtime-link.sh, on fixtures, plus the
# repository's own manifest (docs/adr/1550-*.md). No network, no build.
set -uo pipefail

ROOT=$(cd "$(dirname "$0")/.." && pwd -P)
if ! command -v jq >/dev/null; then
    echo "skip apps-check tests: jq is not installed"
    exit 0
fi
mkdir -p "$ROOT/build" || exit 2
T=$(mktemp -d "$ROOT/build/apps-check-test.XXXXXX") || exit 2
trap 'rm -rf "$T"' EXIT
fail=0
check() { # NAME WANTED-STATUS COMMAND ARGS...
    local name=$1 want=$2 got=0
    shift 2
    "$@" </dev/null >"$T/out" 2>&1 || got=$?
    if [ "$got" -eq "$want" ]; then echo "ok   $name"; else echo "FAIL $name (status $got, wanted $want)"; head -n 5 "$T/out"; fail=$((fail + 1)); fi
}
CHK=$ROOT/scripts/apps-check.sh
SITE=$ROOT/scripts/web-site.sh

check "the repository's manifest" 0 "$CHK"

# a manifest of two apps, one publishable; sources that exist in this repository
manifest() { # PUBLISHABLE-OF-APP-B LICENCE-TEXT LICENCE-URL
    cat <<EOF
{ "apps": [
  { "name": "a", "title": "A", "description": "first", "featured": true, "issue": "https://example.org/1",
    "publishable": true, "licence": { "text": "MIT License", "url": "https://example.org/LICENSE" },
    "source": { "kind": "in-repo", "path": "README.md" }, "size_budget_mb": 1, "storage_key_up": 2 },
  { "name": "b", "title": "B", "description": "second", "issue": "https://example.org/2",
    "publishable": $1, "licence": { "text": "$2", "url": "$3" },
    "source": { "kind": "in-repo", "path": "README.md" }, "size_budget_mb": 1 }
] }
EOF
}
manifest false "" "" >"$T/m.json"
check "manifest: one publishable, one not" 0 "$CHK" --manifest "$T/m.json"
manifest true "" "" >"$T/m-nolicence.json"
check "manifest: publishable without a licence quote" 1 "$CHK" --manifest "$T/m-nolicence.json"
manifest true "GPL" "http://example.org" >"$T/m-http.json"
check "manifest: licence address not https" 1 "$CHK" --manifest "$T/m-http.json"
manifest true "GPL" "https://example.org/L" >"$T/m-two.json"
check "manifest: both publishable with licences" 0 "$CHK" --manifest "$T/m-two.json"
sed 's/"name": "b"/"name": "a"/' "$T/m.json" >"$T/m-dup.json"
check "manifest: duplicate name" 1 "$CHK" --manifest "$T/m-dup.json"
sed 's/"name": "b"/"name": "Bad Name"/' "$T/m.json" >"$T/m-name.json"
check "manifest: bad name" 1 "$CHK" --manifest "$T/m-name.json"
sed 's/"path": "README.md"/"path": "no-such-file"/' "$T/m.json" >"$T/m-path.json"
check "manifest: in-repo path missing" 1 "$CHK" --manifest "$T/m-path.json"
sed 's/"kind": "in-repo", "path": "README.md"/"kind": "reusable", "workflow": "sss-web.yml", "ref_file": "README.md", "repo": "https:\/\/example.org\/r"/' "$T/m.json" >"$T/m-ref.json"
check "manifest: ref file without a SHA" 1 "$CHK" --manifest "$T/m-ref.json"
# an app from a repository of its own (kind reusable, docs/adr/1773-*.md)
RB='"kind": "reusable", "workflow": "sss-web.yml", "ref_file": "sss.ref", "repo": "https:\/\/example.org\/r"'
sed "/\"name\": \"a\"/,/size_budget/ { s/\"kind\": \"in-repo\", \"path\": \"README.md\"/$RB/; s/org\/LICENSE/org\/r\/blob\/@COMMIT@\/LICENSE/; }" "$T/m.json" >"$T/m-reuse.json"
check "manifest: a reusable source" 0 "$CHK" --manifest "$T/m-reuse.json"
sed 's/, "repo": "https:[^"]*"//' "$T/m-reuse.json" >"$T/m-reuse-repo.json"
check "manifest: a reusable source without its repository" 1 "$CHK" --manifest "$T/m-reuse-repo.json"
# a pinned source: a line of oracle-programs.ref, its fetch script and the credit that is published with it
PIN='"kind": "pin", "ref_file": "oracle-programs.ref", "name": "qtrek", "fetch": "scripts\/fetch-oracle.sh"'
CREDIT='"credit": { "author": "An Author", "repo": "https:\/\/example.org\/repo", "licence_file": "LICENSE" },'
sed "/\"name\": \"b\"/,\$ s/\"kind\": \"in-repo\", \"path\": \"README.md\"/$PIN/; s/\"publishable\": false,/$CREDIT \"publishable\": false,/" "$T/m.json" >"$T/m-pin.json"
check "manifest: pinned source with a SHA and a credit" 0 "$CHK" --manifest "$T/m-pin.json"
sed 's/"name": "qtrek"/"name": "no-such-line"/' "$T/m-pin.json" >"$T/m-pin-name.json"
check "manifest: pinned source whose name is not in the ref file" 1 "$CHK" --manifest "$T/m-pin-name.json"
sed 's/"licence_file": "LICENSE"/"licence_file": ""/' "$T/m-pin.json" >"$T/m-pin-lic.json"
check "manifest: pinned source without a licence file" 1 "$CHK" --manifest "$T/m-pin-lic.json"
sed 's/"repo": "https:\/\/example.org\/repo"/"repo": "http:\/\/example.org\/repo"/' "$T/m-pin.json" >"$T/m-pin-repo.json"
check "manifest: pinned source with a credit repo that is not https" 1 "$CHK" --manifest "$T/m-pin-repo.json"
sed 's/"fetch": "scripts\/fetch-oracle.sh"/"fetch": "scripts\/no-such.sh"/' "$T/m-pin.json" >"$T/m-pin-fetch.json"
check "manifest: pinned source with no fetch script" 1 "$CHK" --manifest "$T/m-pin-fetch.json"
check "app-pin: the commit of a listed program" 0 test "$("$ROOT/scripts/app-pin.sh" --manifest "$T/m-pin.json" b)" = "$(awk '$1 == "qtrek" { print $2 }' "$ROOT/oracle-programs.ref")"
check "app-pin: an app that is not pinned" 1 "$ROOT/scripts/app-pin.sh" --manifest "$T/m-pin.json" a
check "app-pin: a name that is not in the ref file" 1 "$ROOT/scripts/app-pin.sh" --manifest "$T/m-pin-name.json" b
sed 's/"size_budget_mb": 1 }/"size_budget_mb": 0 }/' "$T/m.json" >"$T/m-budget.json"
check "manifest: zero size budget" 1 "$CHK" --manifest "$T/m-budget.json"
echo '{ "apps": [] }' >"$T/m-empty.json"
# a touch layout (docs/adr/1668-*.md), put in the first app with jq (the same on every platform's sed)
touch() { jq --argjson t "$1" '.apps[0].touch = $t' "$T/m-two.json"; }
touch '{ "dpad": true, "buttons": [ { "label": "Fire", "code": "Space" } ] }' >"$T/m-touch.json"
check "manifest: a touch layout" 0 "$CHK" --manifest "$T/m-touch.json"
touch '{ "dpad": true, "buttons": [ { "label": "", "code": "Space" } ] }' >"$T/m-touch-label.json"
check "manifest: a touch button with no label" 1 "$CHK" --manifest "$T/m-touch-label.json"
touch '{ "dpad": false, "buttons": [ { "label": "Fire", "code": "Space" } ] }' >"$T/m-touch-dpad.json"
check "manifest: a touch d-pad of false" 1 "$CHK" --manifest "$T/m-touch-dpad.json"
touch '{ "extra": 1 }' >"$T/m-touch-empty.json"
check "manifest: a touch layout with an unknown field and no controls" 1 "$CHK" --manifest "$T/m-touch-empty.json"
for t in '"pad"' '"keyboard"' '{ "pad": true, "keyboard": true }' '{ "dpad": true, "keyboard": true }' \
    '{ "keyboard": { "actions": [ { "label": "Run", "keys": ["F5"] } ] } }' '{ "keyboard": { "capitals": true } }' \
    '{ "keyboard": { "actions": [ { "label": "Run", "keys": ["F5"] } ], "capitals": true } }'; do
    touch "$t" >"$T/m-touch-way.json"
    check "manifest: touch $t" 0 "$CHK" --manifest "$T/m-touch-way.json"
done
for t in '"stick"' true '{}' '{ "pad": true }' '{ "pad": true, "dpad": true, "keyboard": true }' '{ "dpad": true, "keyboard": false }' \
    '{ "keyboard": { "actions": [ { "label": "Run" } ] } }' '{ "keyboard": { "actions": [ { "label": "Run", "keys": [] } ] } }' \
    '{ "keyboard": {} }' '{ "keyboard": { "capitals": false } }' '{ "keyboard": { "capitals": true, "small": true } }'; do
    touch "$t" >"$T/m-touch-way.json"
    check "manifest: touch $t is refused" 1 "$CHK" --manifest "$T/m-touch-way.json"
done
# a picture for the card
picture() { jq --argjson p "$1" '.apps[0].picture = $p' "$T/m-two.json"; }
picture '{ "file": "apps/gallery/pictures/revolution.png", "alt": "a city" }' >"$T/m-picture.json"
check "manifest: a picture" 0 "$CHK" --manifest "$T/m-picture.json"
for p in '{ "file": "apps/gallery/pictures/revolution.png" }' '{ "file": "apps/gallery/pictures/none.png", "alt": "a city" }' '{ "file": "README.md", "alt": "a city" }'; do
    picture "$p" >"$T/m-picture-bad.json"
    check "manifest: picture $p is refused" 1 "$CHK" --manifest "$T/m-picture-bad.json"
done
jq '.apps[0].qbasic_sound = true' "$T/m-touch.json" >"$T/m-sound.json"
check "manifest: qbasic_sound" 0 "$CHK" --manifest "$T/m-sound.json"
jq '.apps[0].qbasic_sound = "yes"' "$T/m-touch.json" >"$T/m-sound-text.json"
check "manifest: qbasic_sound as text" 1 "$CHK" --manifest "$T/m-sound-text.json"
check "manifest: no apps" 1 "$CHK" --manifest "$T/m-empty.json"
echo 'not json' >"$T/m-bad.json"
check "manifest: not JSON" 1 "$CHK" --manifest "$T/m-bad.json"
check "usage" 2 "$CHK" --bogus
sed 's/"kind": "in-repo", "path": "README.md"/"kind": "ide"/' "$T/m.json" >"$T/m-ide.json"
check "manifest: the kind ide for another name" 1 "$CHK" --manifest "$T/m-ide.json"

# a page directory as scripts/web-build.sh makes it
page() { # DIR
    mkdir -p "$1/jspi" "$1/asyncify" || exit 2
    cp "$ROOT/runtime/backends/browser/index.html" "$ROOT/runtime/backends/browser/page.js" "$1/" || exit 2
    printf '// written by scripts/web-build.sh\nvar qbrtConfig = {\n  "name": "a"\n};\n' >"$1/config.js"
    echo x >"$1/jspi/a.wasm"
    printf '1 asyncify\n1 config.js\n1 index.html\n1 jspi/a.wasm\n1 page.js\n' >"$1/sizes.txt"
}
page "$T/page-a"
page "$T/page-b"

# the link alone
cp -r "$T/page-a" "$T/linked" || exit 2
check "link: ok" 0 "$ROOT/scripts/web-runtime-link.sh" --storage-up 2 "$T/linked" ../../runtime
grep -q '<script src="../../runtime/page.js"></script>' "$T/linked/index.html" && [ ! -e "$T/linked/page.js" ] &&
    ! grep -q ' page.js$' "$T/linked/sizes.txt" && tail -n 1 "$T/linked/config.js" | grep -qx 'qbrtConfig.storageUp = 2;'
check "link: index, page.js, sizes and config changed" 0 test $? -eq 0
check "link: already linked" 2 "$ROOT/scripts/web-runtime-link.sh" "$T/linked" ../../runtime
check "link: absolute URL refused" 2 "$ROOT/scripts/web-runtime-link.sh" "$T/page-b" https://example.org/runtime

# the site
check "site: publishable app assembled, the other left out" 0 "$SITE" --out "$T/site" --manifest "$T/m.json" "a=$T/page-a" "b=$T/page-b"
check "site: check" 0 "$CHK" --manifest "$T/m.json" --site "$T/site"
[ -f "$T/site/apps/a/index.html" ] && [ ! -e "$T/site/apps/b" ] && [ ! -e "$T/site/apps/a/page.js" ] && [ -s "$T/site/runtime/page.js" ] &&
    [ "$(jq -r '[.apps[].name] | join(",")' "$T/site/apps.json")" = a ] && grep -q 'storageUp = 2' "$T/site/apps/a/config.js"
check "site: layout, apps.json lists only the publishable app, storage setting" 0 test $? -eq 0
check "site: the built page directory is untouched" 0 test -f "$T/page-a/page.js"
mkdir -p "$T/pages" && cp -r "$T/page-a" "$T/pages/web-app-a" || exit 2
check "site: --pages takes the artifacts' directories" 0 "$SITE" --out "$T/site3" --manifest "$T/m.json" --pages "$T/pages"
[ -f "$T/site3/apps/a/index.html" ] && [ ! -e "$T/site3/apps/b" ]
check "site: --pages layout" 0 test $? -eq 0
check "site: --pages directory missing" 2 "$SITE" --out "$T/site3" --manifest "$T/m.json" --pages "$T/no-pages"
check "web-app: the in-repo apps as a matrix" 0 test "$("$ROOT/scripts/web-app.sh" --list)" = 'matrix=["deepcable","artillery","qtrek","mars-rescue","revolution"]'
check "web-app: an app that is not in-repo" 2 "$ROOT/scripts/web-app.sh" sss
check "web-app: an unknown app" 2 "$ROOT/scripts/web-app.sh" no-such-app
check "site: no page for a publishable app" 2 "$SITE" --out "$T/site2" --manifest "$T/m.json"
check "site: unknown app" 2 "$SITE" --out "$T/site2" --manifest "$T/m.json" "a=$T/page-a" "zz=$T/page-b"
echo '// another page.js' >>"$T/page-b/page.js"
check "site: page.js not this checkout's" 2 "$SITE" --out "$T/site2" --manifest "$T/m.json" "a=$T/page-b"

# the commit that a reusable app's page was built from: by default that of its ref_file
SHA=0123456789abcdef0123456789abcdef01234567
PINNED=$(grep -v '^#' "$ROOT/sss.ref" | tr -d '[:space:]')
names() { # SITE SHA: apps.json, the credits page and its link
    [ "$(jq -r '.apps[0].built.commit + " " + .apps[0].licence.url' "$1/apps.json")" = "$2 https://example.org/r/blob/$2/LICENSE" ] &&
        grep -q "https://example.org/r/tree/$2\"" "$1/apps/a/credits.html" && grep -q "https://example.org/r/blob/$2/LICENSE\"" "$1/apps/a/credits.html" &&
        tail -n 1 "$1/apps/a/config.js" | grep -qx 'qbrtConfig.credits = true;'
}
check "site: a reusable app" 0 "$SITE" --out "$T/site-r" --manifest "$T/m-reuse.json" "a=$T/page-a"
check "site: it names the commit of the ref file" 0 names "$T/site-r" "$PINNED"
check "site: a reusable app at another commit" 0 "$SITE" --out "$T/site-r" --manifest "$T/m-reuse.json" --commit "a=$SHA" "a=$T/page-a"
check "site: it names that commit" 0 names "$T/site-r" "$SHA"
check "site: with the number of a CI run" 0 env GITHUB_RUN_NUMBER=90 GITHUB_SHA=abc "$SITE" --out "$T/site-n" --manifest "$T/m-reuse.json" "a=$T/page-a"
check "site: apps.json has that number, and the commit" 0 test "$(jq -c '[.run, .commit, (.apps | length)]' "$T/site-n/apps.json")" = '[90,"abc",1]'
check "site: --commit for an app that is not reusable" 2 "$SITE" --out "$T/site2" --manifest "$T/m-two.json" --commit "a=$SHA" "a=$T/page-a"
check "site: --commit without a full SHA" 2 "$SITE" --out "$T/site2" --manifest "$T/m-reuse.json" --commit a=0123456 "a=$T/page-a"
sed 's/01234567"/01234568"/' "$T/site-r/apps/a/credits.html" >"$T/credits.other"
mv "$T/credits.other" "$T/site-r/apps/a/credits.html"
check "site check: credits.html names another commit than apps.json" 1 "$CHK" --manifest "$T/m-reuse.json" --site "$T/site-r"
rm "$T/site-r/apps/a/credits.html"
check "site check: a reusable app without credits.html" 1 "$CHK" --manifest "$T/m-reuse.json" --site "$T/site-r"

# the checks on a site
sed "s/\"licence\": { \"text\": \"MIT License\"/$CREDIT \"licence\": { \"text\": \"MIT License\"/" "$T/m.json" >"$T/m-credit-file.json"
check "manifest: an in-repo app with a credit and no licence file beside it" 1 "$CHK" --manifest "$T/m-credit-file.json"
sed 's/"path": "README.md"/"path": "."/' "$T/m-credit-file.json" >"$T/m-credit.json"
check "site: assembly stops on an app with a credit but no credit files" 1 "$SITE" --out "$T/site-c" --manifest "$T/m-credit.json" "a=$T/page-a"
check "site check: an app with a credit lacks credits.html and LICENSE.txt" 1 "$CHK" --manifest "$T/m-credit.json" --site "$T/site-c"
echo "<html></html>" >"$T/site-c/apps/a/credits.html"
check "site check: credits.html without LICENSE.txt" 1 "$CHK" --manifest "$T/m-credit.json" --site "$T/site-c"
echo "licence text" >"$T/site-c/apps/a/LICENSE.txt"
check "site check: credits.html and LICENSE.txt present" 0 "$CHK" --manifest "$T/m-credit.json" --site "$T/site-c"
check "site check: an in-repo app's credit names no commit" 0 test "$(jq -c '.apps[0].credit | [.author, has("commit")]' "$T/site-c/apps.json")" = '["An Author",false]'
check "site: an app with a picture" 0 "$SITE" --out "$T/site-p" --manifest "$T/m-picture.json" "a=$T/page-a" "b=$T/page-a"
check "site: the picture and what it shows" 0 test "$(cmp "$ROOT/apps/gallery/pictures/revolution.png" "$T/site-p/apps/a/picture.png" && jq -c '[.apps[].picture]' "$T/site-p/apps.json")" = '[{"alt":"a city"},null]'
rm "$T/site-p/apps/a/picture.png"
check "site check: the picture is missing" 1 "$CHK" --manifest "$T/m-picture.json" --site "$T/site-p"
cp -r "$T/site" "$T/bad" || exit 2
mkdir "$T/bad/apps/b" || exit 2
check "site check: a non-publishable app present" 1 "$CHK" --manifest "$T/m.json" --site "$T/bad"
rm -r "$T/bad/apps/b"
dd if=/dev/zero of="$T/bad/apps/a/big.bin" bs=1048576 count=2 2>/dev/null
check "site check: over the app's budget" 1 "$CHK" --manifest "$T/m.json" --site "$T/bad"
rm "$T/bad/apps/a/big.bin"
echo '{"apps":[{"name":"a"},{"name":"b"}]}' >"$T/bad/apps.json"
check "site check: apps.json lists a non-publishable app" 1 "$CHK" --manifest "$T/m.json" --site "$T/bad"
cp "$T/site/apps.json" "$T/bad/apps.json"
cp "$ROOT/runtime/backends/browser/page.js" "$T/bad/apps/a/page.js"
check "site check: an app with its own page.js" 1 "$CHK" --manifest "$T/m.json" --site "$T/bad"
rm "$T/bad/apps/a/page.js"
# files of the page that compiles BASIC, which is not published (docs/adr/1731-*.md)
for f in clang/llvm.core.wasm kit/lib/libqbrt.a kit/lib/glue-imports.stub kit/runtime/core/qbrt.h kit/manifest.json \
    files.json page.mjs clang/rodata.o package.tgz qbooster/qbooster.wasm jspi/clang.wasm jspi/clang/llvm.core.js \
    clang/clang.mjs clang/clang.wasm jspi/clang.mjs; do
    mkdir -p "$(dirname "$T/bad/apps/a/$f")" || exit 2
    echo x >"$T/bad/apps/a/$f"
    check "site check: $f present" 1 "$CHK" --manifest "$T/m.json" --site "$T/bad"
    grep -qE 'not a file of the gallery|more than one .wasm' "$T/out"
    check "site check: $f named" 0 test $? -eq 0
    rm "$T/bad/apps/a/$f"
done
# the kit's glue under an ordinary name, and by its own name
printf 'var a=1;if(ptr>=wasmExports["__rodata_start"].value)a=2;\n' >"$T/bad/apps/a/jspi/a.js"
check "site check: the kit's glue as an app's script" 1 "$CHK" --manifest "$T/m.json" --site "$T/bad"
grep -q 'the glue of the kit' "$T/out"
check "site check: the glue named" 0 test $? -eq 0
echo 'var a=1;if(ptr>=1024&&ptr<65536)a=2;' >"$T/bad/apps/a/jspi/a.js"
check "site check: emcc's own glue" 0 "$CHK" --manifest "$T/m.json" --site "$T/bad"
# Clang and LLD in place of the app's own program
cp "$T/bad/apps/a/jspi/a.wasm" "$T/a.wasm" && printf 'x\0LLVM ERROR: \0' >"$T/bad/apps/a/jspi/a.wasm" || exit 2
check "site check: a compiler as an app's program" 1 "$CHK" --manifest "$T/m.json" --site "$T/bad"
grep -q 'a compiler, not an app' "$T/out"
check "site check: the compiler named" 0 test $? -eq 0
cp "$T/a.wasm" "$T/bad/apps/a/jspi/a.wasm" || exit 2
mv "$T/bad/apps/a/jspi/a.js" "$T/bad/apps/a/jspi/program.js"
check "site check: a script program.js" 1 "$CHK" --manifest "$T/m.json" --site "$T/bad"
rm "$T/bad/apps/a/jspi/program.js"
# the IDE's page, under an app's ordinary names (docs/adr/1711-*.md); in its own place it is checked by
# scripts/web-ide-publish-test.sh, which needs the IDE's files
ide() { # FILE TEXT: the site is refused with TEXT added to FILE, which then is as before
    cp "$T/bad/apps/a/$1" "$T/kept" 2>/dev/null || : >"$T/kept"
    printf '%b\n' "$2" >>"$T/bad/apps/a/$1"
    check "site check: the IDE's $1" 1 "$CHK" --manifest "$T/m.json" --site "$T/bad"
    grep -q 'whose place is ide/ only' "$T/out"
    check "site check: the IDE's $1 named" 0 test $? -eq 0
    if [ -s "$T/kept" ]; then cp "$T/kept" "$T/bad/apps/a/$1"; else rm "$T/bad/apps/a/$1"; fi
}
ide jspi/a.wasm '\0asm\0web-ide: this is the QB64-PE IDE\0'
ide jspi/a.data 'x\0web-ide: this is the QB64-PE IDE'
ide config.js '  shell: "x/shell.mjs",'
ide jspi/a.data.js '{"filename":"/app/internal/help/x.txt"}'
check "site check: without them" 0 "$CHK" --manifest "$T/m.json" --site "$T/bad"
mkdir -p "$T/bad/ide/v" && echo x >"$T/bad/ide/v/x.txt"
check "site check: ide/ without the IDE in the manifest" 1 "$CHK" --manifest "$T/m.json" --site "$T/bad"
grep -q 'no publishable app of the kind ide' "$T/out"
check "site check: ide/ named" 0 test $? -eq 0
rm -r "$T/bad/ide"
check "site check: total over the bound" 1 env SITE_MAX_MB=0 "$CHK" --manifest "$T/m.json" --site "$T/bad"

[ "$fail" -eq 0 ] || { echo "apps-check-test: $fail failed" >&2; exit 1; }
echo "apps-check-test: ok"
