#!/usr/bin/env bash
# Checks the browser IDE in the assembled site: exactly the approved files, in exactly their place
# (docs/adr/1767-*.md). Called by scripts/apps-check.sh --site when the manifest has the IDE as a publishable
# app; that script checks that nothing of it is anywhere else in the site.
#
# usage: scripts/web-ide-check.sh SITE
#
#   apps/ide/     index.html alone, which names the one version there is
#   ide/v/        that version and no other: the files of tools/web-ide/published.txt, each of them. What is a
#                 file of this repository is the same here. The data package has exactly the files of
#                 tools/web-ide/stage.sha256, by path and content: so no help file, converter or source.
#                 Every notice is linked from credits.html
#   ide/files/    exactly what the version's files.json lists, which are only the compiler, the kit and
#                 qbooster, each under the SHA-256 of its content. Headers of the runtime are this checkout's
#   the compiler  the one build whose id is in tools/web-llvm/manifest.id (docs/adr/1728-*.md): the id is made
#                 here from the files that the site serves, its notices among them. Its manifest is the one that
#                 scripts/web-llvm.sh writes for these files: the list, the commit, the versions and the options
#
# The first problem found is printed on standard error, and the exit status is 1. Needs jq and gzip.
set -uo pipefail
export LC_ALL=C

ROOT=$(cd "$(dirname "$0")/.." && pwd -P)
die() { echo "web-ide-check: $*" >&2; exit 1; }
[ $# -eq 1 ] && [ -d "$1" ] || { echo "usage: $0 SITE" >&2; exit 2; }
SITE=$1
T=$(mktemp -d) || exit 2
trap 'rm -rf "$T"' EXIT
sums() { if command -v sha256sum >/dev/null 2>&1; then sha256sum; else shasum -a 256; fi | cut -c 1-64; }
under() { (cd "$1" && find . ! -type d | sed 's|^\./||' | sort); }

[ "$(under "$SITE/apps/ide")" = index.html ] || die "$SITE/apps/ide has other files than index.html"
page=$SITE/apps/ide/index.html
V=$(sed -n 's/.*<meta name="ide-version" content="\([0-9a-f]\{64\}\)">.*/\1/p' "$page")
[ ${#V} = 64 ] || die "$page does not name one version"
! grep -qE '@[A-Z_]+@' "$page" || die "$page has a place that was not filled in"
[ -d "$SITE/ide" ] && [ "$(ls -A "$SITE/ide" | tr '\n' ' ')" = 'files v ' ] || die "$SITE/ide has not exactly files/ and v/"
[ "$(ls -A "$SITE/ide/v")" = "$V" ] || die "$SITE/ide/v has not exactly the version that $page names"
v=$SITE/ide/v/$V
[ "$(jq -r '.apps[] | select(.name == "ide") | .licence.url' "$SITE/apps.json")" = "ide/v/$V/credits.html" ] || die "$SITE/apps.json does not link to the credits of the version"

under "$v" >"$T/there"
grep -v '^#' "$ROOT/tools/web-ide/published.txt" >"$T/list"
while IFS= read -r f; do
    [[ $f =~ ^[A-Za-z0-9./_-]+$ ]] || die "$v/$f: not a name of a published file"
    known=
    while IFS= read -r p; do
        # shellcheck disable=SC2053
        [[ $f == $p && ${f%/*} == "${p%/*}" || $f == "$p" ]] && known=1
    done <"$T/list"
    [ -n "$known" ] || die "$v/$f: not one of the files that may be published"
    [ -f "$v/$f" ] && [ ! -L "$v/$f" ] && [ -s "$v/$f" ] || die "$v/$f: empty, or no plain file"
done <"$T/there"
while IFS= read -r p; do
    found=
    while IFS= read -r f; do
        # shellcheck disable=SC2053
        [[ $f == $p ]] && found=1
    done <"$T/there"
    [ -n "$found" ] || die "$v has no $p"
done <"$T/list"

same() { cmp -s "$ROOT/$1" "$v/$2" || die "$v/$2 is not this checkout's $1"; }
same runtime/backends/browser/index.html index.html
same runtime/backends/browser/page.js page.js
same runtime/backends/browser/page.js run/program/page.js
same LICENSE licenses/kit/QBooster.txt
same THIRD_PARTY_NOTICES.md licenses/kit/QBooster-third-party.md
for f in build.mjs frame.mjs worker.mjs; do same "tools/web-run/$f" "run/$f"; done
same tools/web-run/program.js run/program/program.js
for f in files.mjs own-files.mjs own.mjs panel.mjs shell.mjs standins.mjs unsaved.mjs; do same "tools/web-ide/$f" "web-ide/$f"; done
grep -q '"fixedArgs": true' "$v/config.js" || die "$v/config.js: a link could give the IDE arguments (no fixedArgs)"
grep -q '"credits": true' "$v/config.js" || die "$v/config.js: the page does not link to the credits"
# with keys for Run, Save and Undo, which only a page built with scripts/web-ide.sh's --touch has
grep -q '"actions"' "$v/config.js" || die "$v/config.js: the phone's keyboard has no keys for the IDE's actions (docs/adr/1779-*.md)"
while IFS= read -r f; do
    case "$f" in licenses/*) grep -qF "href=\"$f\"" "$v/credits.html" || die "$v/credits.html does not link to $f" ;; esac
done <"$T/there"

MARK='web-ide: this is the QB64-PE IDE'
grep -qaF "$MARK" "$v/jspi/qb64pe.wasm" && [ "$(head -c 4 "$v/jspi/qb64pe.wasm" | od -An -tx1 | tr -d ' ')" = 0061736d ] || die "$v/jspi/qb64pe.wasm is not the IDE's module"

# the data package: every byte belongs to a file, and each file is one of the list
sed -n 's/.*loadPackage(\({.*}\));*.*/\1/p' "$v/qb64pe.data.js" | jq -r '.files[] | "\(.start) \(.end) \(.filename)"' >"$T/files" 2>/dev/null && [ -s "$T/files" ] ||
    die "$v/qb64pe.data.js: cannot read the list of its files"
at=0
while read -r start end path; do
    [ "$start" = "$at" ] || die "$v/qb64pe.data has bytes of no file at $at"
    printf '%s  %s\n' "$(tail -c +$((start + 1)) "$v/qb64pe.data" | head -c $((end - start)) | sums)" "${path#/app/}"
    at=$end
done < <(sort -n "$T/files") >"$T/data"
[ "$at" = "$(wc -c <"$v/qb64pe.data" | tr -d ' ')" ] || die "$v/qb64pe.data has bytes of no file at $at"
grep -v '^#' "$ROOT/tools/web-ide/stage.sha256" | sort -k 2 >"$T/stage"
sort -k 2 "$T/data" | diff - "$T/stage" >"$T/diff" || die "$v/qb64pe.data has other files than tools/web-ide/stage.sha256: $(grep '^[<>]' "$T/diff" | head -n 3 | tr '\n' ' ')"

: >"$T/compiler"
jq -r '.files | to_entries[] | "\(.value.sha256) \(.value.url) \(.key)"' "$v/run/files.json" >"$T/run" 2>/dev/null && [ -s "$T/run" ] || die "$v/run/files.json: cannot read it"
while read -r sha url path; do
    [[ $path =~ ^(clang/clang\.(mjs|wasm)|kit/manifest\.json|kit/glue/program\.js|kit/lib/[a-zA-Z0-9_.-]+\.(a|stub)|kit/(sys|clang)/include/[a-z_0-9/]+\.h|kit/runtime/[a-z_/]+\.h|qbooster/qbooster\.(mjs|wasm))$ ]] ||
        die "$v/run/files.json: $path is not of the compiler, the kit or qbooster"
    [[ $sha =~ ^[0-9a-f]{64}$ ]] && [ "$url" = "../../../files/$sha.gz" ] || die "$v/run/files.json: $path has not the address of its content"
    f=$SITE/ide/files/$sha.gz
    [ -f "$f" ] && [ ! -L "$f" ] && gzip -t "$f" 2>/dev/null && gzip -dc "$f" >"$T/file" || die "$f, for $path, is not there or damaged"
    [ "$(sums <"$T/file")" = "$sha" ] || die "$f is not the file its name says"
    ! grep -qaF "$MARK" "$T/file" || die "$f, for $path, is of the IDE itself"
    ! grep -qF "'$sha'" "$ROOT/tools/web-ide/own-files.mjs" || die "$f, for $path, is a file of the IDE's source"
    case "$path" in
    kit/runtime/*) cmp -s "$ROOT/${path#kit/}" "$T/file" || die "$f is not this checkout's ${path#kit/}" ;;
    clang/*) printf '%s\t%s\t%s\n' "${path#clang/}" "$(wc -c <"$T/file" | tr -d ' ')" "$sha" >>"$T/compiler" ;;
    esac
    echo "$sha.gz"
done <"$T/run" | sort -u >"$T/needs"
[ "${PIPESTATUS[0]}" -eq 0 ] || exit 1
[ "$(under "$SITE/ide/files")" = "$(cat "$T/needs")" ] || die "$SITE/ide/files has other files than files.json lists: $(under "$SITE/ide/files" | comm -13 "$T/needs" - | head -n 3 | tr '\n' ' ')"

# as scripts/web-llvm.sh makes the id; SOURCE.txt is not of the build
for f in "$v"/licenses/compiler/*.txt; do
    [ "${f##*/}" = SOURCE.txt ] || printf 'licenses/%s\t%s\t%s\n' "${f##*/}" "$(wc -c <"$f" | tr -d ' ')" "$(sums <"$f")"
done >>"$T/compiler"
sort -o "$T/compiler" "$T/compiler"
id=$(sums <"$T/compiler") pin=$(grep -v '^#' "$ROOT/tools/web-llvm/manifest.id")
[ "$id" = "$pin" ] || die "$SITE: the compiler with its notices has the id $id, not $pin of tools/web-llvm/manifest.id"
"$ROOT/scripts/web-llvm.sh" manifest <"$T/compiler" | jq -S . >"$T/manifest" && jq -S . "$v/licenses/compiler/manifest.json" 2>/dev/null | cmp -s - "$T/manifest" ||
    die "$v/licenses/compiler/manifest.json is not that of the compiler"
echo "web-ide-check: version $V ok ($(wc -l <"$T/there" | tr -d ' ') files, $(wc -l <"$T/needs" | tr -d ' ') for the Builder)"
