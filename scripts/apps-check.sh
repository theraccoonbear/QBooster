#!/usr/bin/env bash
# Checks for the apps manifest, apps/apps.json, and the site built from it
# (docs/adr/1550-*.md).
#
# usage: scripts/apps-check.sh [--manifest FILE]            the manifest
#        scripts/apps-check.sh [--manifest FILE] --site DIR the assembled site
#
# The manifest: every app has a unique name of lower-case letters, digits and
# hyphens, a title, a description, a boolean publishable, a size_budget_mb and
# a source of kind pin (ref_file holding a 40-digit commit SHA, or, with source.name, a
# "NAME SHA URL" line of that name, as oracle-programs.ref has; and a fetch script), reusable
# (a workflow of .github/workflows, a ref_file with a 40-digit SHA and a repo, https), in-repo (an
# existing path) or ide (the browser IDE, by the name ide; docs/adr/1767-*.md). An entry with
# publishable true carries the
# licence line quoted from the program's licence (licence.text) and its https
# address (licence.url): nothing is published without one. A pinned program also names its
# credit: author, repo (https) and licence_file, the file of its repository that holds the
# licence text, which is published with it; an in-repo program by somebody else may have one too, its
# licence_file beside its source, and changes, what was changed in it since. An app may have a picture for its card: file, a .png of this
# repository, and alt, what it shows. An app may name what a touch
# screen gives it (touch: "pad", or dpad and buttons of a label and a key code; docs/adr/1668-*.md);
# one that does not gets the device's own keyboard (docs/adr/1779-*.md). qbasic_sound true builds its page
# with qbooster --qbasic-sound (docs/adr/1914-*.md).
#
# The site (scripts/web-site.sh's output): index.html, gallery.js, gallery.css,
# apps.json and runtime/page.js are present; every publishable app has
# apps/NAME/index.html, config.js and sizes.txt, no page.js of its own, and is
# within its size budget, and, when it has a credit, credits.html and LICENSE.txt, with a picture picture.png; for an app of kind
# reusable apps.json and credits.html name the same commit (docs/adr/1773-*.md); no other directory is under apps/, so a
# non-publishable app is absent, and so is it from the site's apps.json; the
# whole site is below SITE_MAX_MB (default 400) megabytes. It holds only the kinds of file such pages
# have, a .wasm only as the one of an app's jspi/ or asyncify/, and neither the kit's glue nor a build of
# Clang and LLD, whatever their names: so none of the page that compiles BASIC, its compiler and its kit
# (docs/adr/1731-*.md). Nor does it hold the QB64-PE IDE built for a page (docs/adr/1711-*.md) under any
# name: that build and its data have a sentence that says so, its config.js has shell, and its scripts list the IDE's folders. All of these may be
# in one place only, the site's ide/, when the manifest has the IDE as a publishable app; what is there is
# checked file by file by scripts/web-ide-check.sh (docs/adr/1767-*.md).
#
# Nothing is written. The first problem found is printed on standard error and
# the exit status is 1 (2 for a usage error).
set -uo pipefail

ROOT=$(cd "$(dirname "$0")/.." && pwd -P)
MANIFEST=$ROOT/apps/apps.json
SITE=
die() { echo "apps-check: $*" >&2; exit 1; }

while [ $# -gt 0 ]; do
    case "$1" in
    --manifest) [ $# -ge 2 ] || { echo "usage: $0 [--manifest FILE] [--site DIR]" >&2; exit 2; }; MANIFEST=$2; shift 2 ;;
    --site) [ $# -ge 2 ] || { echo "usage: $0 [--manifest FILE] [--site DIR]" >&2; exit 2; }; SITE=$2; shift 2 ;;
    *) echo "usage: $0 [--manifest FILE] [--site DIR]" >&2; exit 2 ;;
    esac
done
command -v jq >/dev/null 2>&1 || die "jq is needed"
[ -f "$MANIFEST" ] || die "no manifest $MANIFEST"
jq -e '.apps | type == "array" and length > 0' "$MANIFEST" >/dev/null 2>&1 || die "$MANIFEST: not JSON, or no non-empty apps array"

names=$(jq -r '.apps[].name // ""' "$MANIFEST")
dups=$(echo "$names" | sort | uniq -d)
[ -z "$dups" ] || die "$MANIFEST: name used twice: $dups"

n=$(jq '.apps | length' "$MANIFEST")
for ((i = 0; i < n; i++)); do
    field() { jq -r ".apps[$i]$1 // empty" "$MANIFEST"; }
    name=$(field .name)
    [[ $name =~ ^[a-z0-9][a-z0-9-]*$ ]] || die "app $i: name '$name' is not lower-case letters, digits and hyphens"
    at="app $name"
    for k in title description; do
        [ -n "$(field ".$k")" ] || die "$at: no $k"
    done
    [ "$(jq -r ".apps[$i].publishable | type" "$MANIFEST")" = boolean ] || die "$at: publishable must be true or false"
    case "$(jq -r ".apps[$i].qbasic_sound | type" "$MANIFEST")" in
    boolean | null) ;;
    *) die "$at: qbasic_sound must be true or false" ;;
    esac
    jq -e ".apps[$i].size_budget_mb | type == \"number\" and . > 0" "$MANIFEST" >/dev/null || die "$at: size_budget_mb must be a positive number"
    # what a touch screen gives the program (docs/adr/1779-*.md): that every code is a key keys.js
    # knows is checked by scripts/browser-touch-keys-test.sh and scripts/browser-keyboard-test.sh
    if jq -e ".apps[$i] | has(\"touch\")" "$MANIFEST" >/dev/null; then
        jq -e ".apps[$i].touch | . == \"pad\" or . == \"keyboard\" or . == {pad: true, keyboard: true} or (type == \"object\"
            and keys == [\"keyboard\"] and (.keyboard | type == \"object\" and length > 0 and ((keys - [\"actions\", \"capitals\"]) | length == 0)
                and ((has(\"capitals\") | not) or .capitals == true) and ((.actions // []) | type == \"array\"
                and all(.[]; type == \"object\" and keys == [\"keys\", \"label\"] and (.label | type == \"string\" and length > 0)
                             and (.keys | type == \"array\" and length > 0 and all(.[]; type == \"string\"))))))
            or type == \"object\" and ((keys - [\"dpad\", \"buttons\", \"keyboard\"]) | length == 0)
            and ((has(\"keyboard\") | not) or .keyboard == true)
            and ((has(\"dpad\") | not) or .dpad == true or (.dpad | type == \"object\"))
            and ((.buttons // []) | type == \"array\" and length <= 8
                 and all(.[]; type == \"object\" and ((keys - [\"label\", \"code\"]) | length == 0)
                              and (.label | type == \"string\" and length > 0) and (.code | type == \"string\" and length > 0)))
            and (.dpad == true or (.dpad | type == \"object\") or ((.buttons // []) | length > 0))" "$MANIFEST" >/dev/null ||
            die "$at: touch must be \"pad\", \"keyboard\", or an object with a dpad (true or four codes) and/or at most 8 buttons of a label and a code, or with keyboard (runtime/backends/browser/keyboard.js, controls)"
    fi
    kind=$(field .source.kind)
    case "$kind" in
    pin | reusable)
        rf=$(field .source.ref_file)
        [ -n "$rf" ] && [ -f "$ROOT/$rf" ] || die "$at: source.ref_file '$rf' is not a file of this repository"
        listed=$(field .source.name)
        "$ROOT/scripts/app-pin.sh" --manifest "$MANIFEST" "$name" >/dev/null 2>&1 || die "$at: $rf does not hold a 40-digit commit SHA${listed:+ for $listed}"
        if [ "$kind" = reusable ]; then
            wf=$(field .source.workflow)
            [ -n "$wf" ] && [ -f "$ROOT/.github/workflows/$wf" ] || die "$at: source.workflow '$wf' is not in .github/workflows"
            case "$(field .source.repo)" in
            https://?*) ;;
            *) die "$at: source.repo is not an https address" ;;
            esac
        else
            [ -n "$(field .source.fetch)" ] && [ -f "$ROOT/$(field .source.fetch)" ] || die "$at: a pinned source needs source.fetch, a script of this repository"
            [ -n "$(field .source.name)" ] || die "$at: a pinned source needs source.name, its name in $rf"
            for k in author licence_file; do
                [ -n "$(field ".credit.$k")" ] || die "$at: a pinned source needs credit.$k"
            done
            case "$(field .credit.repo)" in
            https://?*) ;;
            *) die "$at: credit.repo is not an https address" ;;
            esac
        fi
        ;;
    in-repo)
        p=$(field .source.path)
        [ -n "$p" ] && [ -e "$ROOT/$p" ] || die "$at: source.path '$p' does not exist"
        if jq -e ".apps[$i] | has(\"credit\")" "$MANIFEST" >/dev/null; then
            [ -n "$(field .credit.author)" ] || die "$at: a credit needs an author"
            [ -n "$(field .credit.licence_file)" ] && [ -f "$ROOT/$p/$(field .credit.licence_file)" ] || die "$at: credit.licence_file is not a file of $p"
            case "$(field .credit.repo)" in
            https://?*) ;;
            *) die "$at: credit.repo is not an https address" ;;
            esac
        fi
        ;;
    ide) [ "$name" = ide ] || die "$at: source.kind ide is for the app ide only" ;;
    *) die "$at: source.kind must be pin, reusable, in-repo or ide, not '$kind'" ;;
    esac
    if jq -e ".apps[$i] | has(\"picture\")" "$MANIFEST" >/dev/null; then
        case "$(field .picture.file)" in
        *.png) [ -f "$ROOT/$(field .picture.file)" ] || die "$at: no picture $(field .picture.file)" ;;
        *) die "$at: picture.file must be a .png of this repository" ;;
        esac
        [ -n "$(field .picture.alt)" ] || die "$at: a picture needs picture.alt, what it shows"
    fi
    if [ "$(field .publishable)" = true ]; then
        [ -n "$(field .licence.text)" ] || die "$at: publishable but no licence.text (the quoted licence line)"
        case "$(field .licence.url)" in
        https://?*) ;;
        *) die "$at: publishable but licence.url is not an https address" ;;
        esac
    fi
done

if [ -z "$SITE" ]; then
    echo "apps-check: $MANIFEST ok ($n apps)"
    exit 0
fi

[ -d "$SITE" ] || die "no site directory $SITE"
for f in index.html gallery.js gallery.css apps.json runtime/page.js; do
    [ -s "$SITE/$f" ] || die "$SITE/$f is missing or empty"
done
pub=$(jq -r '.apps[] | select(.publishable == true) | .name' "$MANIFEST" | sort)
listed=$(jq -r '.apps[].name' "$SITE/apps.json" 2>/dev/null | sort) || die "$SITE/apps.json is not the gallery's list"
! grep -q '@COMMIT@' "$SITE/apps.json" || die "$SITE/apps.json has an address with no commit in it"
[ "$listed" = "$pub" ] || die "$SITE/apps.json lists [$(echo $listed)], the publishable apps are [$(echo $pub)]"
[ -d "$SITE/apps" ] || die "no $SITE/apps"
present=$(ls -A "$SITE/apps" | sort)
[ "$present" = "$pub" ] || die "$SITE/apps holds [$(echo $present)], the publishable apps are [$(echo $pub)]"
sums=(sha256sum)
command -v sha256sum >/dev/null 2>&1 || sums=(shasum -a 256)
# A visitor's browser gets the IDE's source from the project that has it: no file of it is here, by whatever name,
# nor packed in ide/files under its sum (docs/adr/1929-*.md)
source=$(find "$SITE" -type f -exec "${sums[@]}" {} + | grep -F "$(sed -n "s/.*, '\([0-9a-f]\{64\}\)'\].*/\1/p" "$ROOT/tools/web-ide/own-files.mjs")" | cut -c 67- | head -n 1)
[ -z "$source" ] || die "$source is a file of the QB64-PE IDE's source"
source=$(find "$SITE" -path '*qb64pe-4.5.0*' | head -n 1)
[ -z "$source" ] || die "$source: the folder of the QB64-PE IDE's source, which is only in a visitor's browser"
ide=$(jq -r '.apps[] | select(.publishable == true and .source.kind == "ide") | .name' "$MANIFEST")
[ -n "$ide" ] || [ ! -e "$SITE/ide" ] || die "$SITE/ide is there, and the manifest has no publishable app of the kind ide"
[ -z "$ide" ] || "$ROOT/scripts/web-ide-check.sh" "$SITE" || exit 1
if [ -n "$ide" ]; then
    # a copy of one of the IDE's files, under any name, those of ide/files unpacked too; page.js is every page's
    copy=$(awk '{ sum = substr($0, 1, 64) } NR == FNR { ide[sum] = $0; next } sum in ide { print substr($0, 67) " is " substr(ide[sum], 67); exit }' \
        <(find "$SITE/ide" -type f ! -name page.js -exec "${sums[@]}" {} +; ls "$SITE/ide/files" | sed -n 's|^\([0-9a-f]\{64\}\)\.gz$|\1  ide/files/\1.gz, unpacked|p') \
        <(find "$SITE" -path "$SITE/ide" -prune -o -type f -exec "${sums[@]}" {} +))
    [ -z "$copy" ] || die "$copy, whose place is ide/ only"
fi
for name in $pub; do
    d=$SITE/apps/$name dirs=("$SITE/apps/$name")
    if [ "$name" = "$ide" ]; then
        dirs+=("$SITE/ide")
    else
        for f in index.html config.js sizes.txt; do
            [ -s "$d/$f" ] || die "$d/$f is missing or empty"
        done
        if [ "$(jq -r ".apps[] | select(.name == \"$name\") | .credit | type" "$MANIFEST")" = object ]; then
            for f in credits.html LICENSE.txt; do
                [ -s "$d/$f" ] || die "$d/$f is missing or empty (the app has a credit)"
            done
        fi
        if [ "$(jq -r ".apps[] | select(.name == \"$name\") | .picture | type" "$MANIFEST")" = object ]; then
            [ -s "$d/picture.png" ] || die "$d/picture.png is missing or empty (the app has a picture)"
        fi
        [ ! -e "$d/page.js" ] || die "$d/page.js: an app of the site loads /runtime/page.js"
        grep -q '<script src="\.\./\.\./runtime/page\.js"></script>' "$d/index.html" || die "$d/index.html does not load ../../runtime/page.js"
    fi
    if [ "$(jq -r ".apps[] | select(.name == \"$name\") | .source.kind" "$MANIFEST")" = reusable ]; then
        built=$(jq -r ".apps[] | select(.name == \"$name\") | .built.commit // empty" "$SITE/apps.json")
        [[ $built =~ ^[0-9a-f]{40}$ ]] || die "$SITE/apps.json does not name the commit that $name was built from"
        grep -q "/tree/$built\"" "$d/credits.html" 2>/dev/null || die "$d/credits.html is missing or does not name the commit $built"
    fi
    bytes=$(find "${dirs[@]}" -type f -exec cat {} + | wc -c | tr -d ' ')
    budget=$(jq -r ".apps[] | select(.name == \"$name\") | .size_budget_mb" "$MANIFEST")
    awk -v b="$bytes" -v m="$budget" 'BEGIN { exit !(b <= m * 1048576) }' || die "${dirs[*]}: $bytes bytes, over its budget of $budget MB"
done
while IFS= read -r f; do
    p=${f#"$SITE"/}
    # tools/web-ide/insert.bas and scripts/web-ide-stage.sh put the sentence there
    ! LC_ALL=C grep -qaF 'web-ide: this is the QB64-PE IDE' "$f" || die "$f: of the build of the QB64-PE IDE, whose place is ide/ only"
    case "$p" in
    */config.js) ! grep -qE '^ *"?shell"? *:' "$f" || die "$f: has shell, as only the QB64-PE IDE's page does, whose place is ide/ only" ;;
    *.js) ! grep -qE 'internal/(help|temp|support)' "$f" || die "$f: names files of the QB64-PE IDE, whose place is ide/ only" ;;
    esac
    case "$p" in
    apps/*/jspi/*/* | apps/*/asyncify/*/*) die "$f: not a file of the gallery or of an app's page" ;;
    apps/*/jspi/*.wasm | apps/*/asyncify/*.wasm)
        [ "$(find "${f%/*}" -name '*.wasm' | wc -l | tr -d ' ')" = 1 ] || die "${f%/*} has more than one .wasm"
        # LLVM's own text for a fatal error, in every build of Clang and LLD
        ! LC_ALL=C grep -qaF 'LLVM ERROR: ' "$f" || die "$f: a compiler, not an app's program" ;;
    */program.js) die "$f: not a file of the gallery or of an app's page" ;;
    *.js)
        # the kit's glue reads this from the module it runs; emcc writes two numbers there (docs/adr/1728-*.md)
        ! grep -q '__rodata_start' "$f" || die "$f: the glue of the kit, not a file of the gallery or of an app's page" ;;
    apps.json | *.html | *.css | *.txt | *.data | *.png | *.svg | *.ico) ;;
    *) die "$f: not a file of the gallery or of an app's page" ;;
    esac
done < <(find "$SITE" -path "$SITE/ide" -prune -o ! -type d -print | sort)
total=$(find "$SITE" -type f -exec cat {} + | wc -c | tr -d ' ')
awk -v b="$total" -v m="${SITE_MAX_MB:-400}" 'BEGIN { exit !(b <= m * 1048576) }' || die "$SITE is $total bytes, over ${SITE_MAX_MB:-400} MB"
echo "apps-check: site $SITE ok ($(echo $pub | wc -w) apps, $total bytes)"
