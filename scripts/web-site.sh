#!/usr/bin/env bash
# Assemble the Pages site from built apps (docs/adr/1550-*.md).
#
# usage: scripts/web-site.sh [--out DIR] [--manifest FILE] [--pages DIR] NAME=PAGE_DIR...
#   --out DIR      the site (default build/site); it is emptied first
#   --pages DIR    every DIR/web-app-NAME/ is the page directory of the app NAME (the artifacts
#                  of the CI jobs that run scripts/web-app.sh)
#   NAME=PAGE_DIR  the page directory built for the manifest's app NAME: a
#                  scripts/web-build.sh output, or the sss-web artifact
#                  (docs/adr/1518-*.md)
#
# The site:
#   index.html, gallery.js, gallery.css   the gallery (apps/gallery/)
#   apps.json                             the publishable entries of the manifest
#   runtime/page.js                       the one copy of the page code
#   apps/NAME/                            each publishable app's page, loading
#                                         ../../runtime/page.js
#   apps/ide/index.html, ide/             the browser IDE (scripts/web-ide-publish.sh's page/ and
#                                         ide/; docs/adr/1767-*.md)
# Every publishable app of the manifest needs a PAGE_DIR; a PAGE_DIR for an
# app that is not publishable is left out of the site, and one for an unknown
# name is an error. A page's own page.js must equal runtime/backends/browser/
# page.js, so that the shared copy is what the app was built with. Ends with
# scripts/apps-check.sh --site.
set -uo pipefail

ROOT=$(cd "$(dirname "$0")/.." && pwd -P)
OUT=$ROOT/build/site
MANIFEST=$ROOT/apps/apps.json
PAGES=
die() { echo "web-site: $*" >&2; exit 2; }

while [ $# -gt 0 ]; do
    case "$1" in
    --out) [ $# -ge 2 ] || die "--out needs a directory"; OUT=$2; shift 2 ;;
    --manifest) [ $# -ge 2 ] || die "--manifest needs a file"; MANIFEST=$2; shift 2 ;;
    --pages) [ $# -ge 2 ] || die "--pages needs a directory"; PAGES=$2; shift 2 ;;
    -*) die "unknown option $1" ;;
    *) break ;;
    esac
done
command -v jq >/dev/null 2>&1 || die "jq is needed"
"$ROOT/scripts/apps-check.sh" --manifest "$MANIFEST" >/dev/null || die "the manifest is not valid (scripts/apps-check.sh)"

declare -A PAGE
# --pages DIR: DIR/web-app-NAME is the page directory of the app NAME (the artifacts of the CI
# jobs that run scripts/web-app.sh), for every such directory
if [ -n "$PAGES" ]; then
    [ -d "$PAGES" ] || die "no directory $PAGES"
    for d in "$PAGES"/web-app-*/; do
        [ -d "$d" ] || continue
        n=$(basename "$d")
        set -- "$@" "${n#web-app-}=${d%/}"
    done
fi
for a in "$@"; do
    [[ $a =~ ^([a-z0-9][a-z0-9-]*)=(.+)$ ]] || die "expected NAME=PAGE_DIR, not '$a'"
    jq -e --arg n "${BASH_REMATCH[1]}" '.apps | map(.name) | index($n)' "$MANIFEST" >/dev/null || die "${BASH_REMATCH[1]} is not in the manifest"
    [ -d "${BASH_REMATCH[2]}" ] || die "no directory ${BASH_REMATCH[2]}"
    PAGE[${BASH_REMATCH[1]}]=${BASH_REMATCH[2]}
done

rm -rf "$OUT" || exit 2
mkdir -p "$OUT/runtime" "$OUT/apps" || exit 2
cp "$ROOT/apps/gallery/index.html" "$ROOT/apps/gallery/gallery.js" "$ROOT/apps/gallery/gallery.css" "$OUT/" || exit 2
cp "$ROOT/runtime/backends/browser/page.js" "$OUT/runtime/" || exit 2
# a pinned app's credit in the gallery's list carries the commit it was built from
pins='{}'
for name in $(jq -r '.apps[] | select(.source.kind == "pin") | .name' "$MANIFEST"); do
    sha=$("$ROOT/scripts/app-pin.sh" --manifest "$MANIFEST" "$name") || die "$name: no pinned commit"
    pins=$(jq -c --arg n "$name" --arg s "$sha" '. + {($n): $s}' <<<"$pins")
done
jq --argjson pins "$pins" '{apps: [.apps[] | select(.publishable == true) | {name, title, description, featured: (.featured // false), issue, licence}
    + (if .action then {action} else {} end)
    + (if .credit then {credit: (.credit + {commit: $pins[.name]})} else {} end)]}' \
    "$MANIFEST" >"$OUT/apps.json" || exit 2

for name in $(jq -r '.apps[].name' "$MANIFEST"); do
    publishable=$(jq -r --arg n "$name" '.apps[] | select(.name == $n) | .publishable' "$MANIFEST")
    if [ "$publishable" != true ]; then
        echo "web-site: $name is not publishable: left out"
        continue
    fi
    src=${PAGE[$name]:-}
    [ -n "$src" ] || die "no page directory for the publishable app $name"
    if [ "$(jq -r --arg n "$name" '.apps[] | select(.name == $n) | .source.kind' "$MANIFEST")" = ide ]; then
        cp -r "$src/page" "$OUT/apps/$name" && cp -r "$src/ide" "$OUT/ide" || exit 2
        echo "web-site: apps/$name and ide/"
        continue
    fi
    cmp -s "$src/page.js" "$ROOT/runtime/backends/browser/page.js" || die "$src/page.js is not this checkout's runtime/backends/browser/page.js"
    cp -r "$src" "$OUT/apps/$name" || exit 2
    up=$(jq -r --arg n "$name" '.apps[] | select(.name == $n) | .storage_key_up // 0' "$MANIFEST")
    args=()
    [ "$up" = 0 ] || args=(--storage-up "$up")
    "$ROOT/scripts/web-runtime-link.sh" ${args[@]+"${args[@]}"} "$OUT/apps/$name" ../../runtime || exit 2
    echo "web-site: apps/$name"
done

"$ROOT/scripts/apps-check.sh" --manifest "$MANIFEST" --site "$OUT" || exit 1
