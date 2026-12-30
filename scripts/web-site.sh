#!/usr/bin/env bash
# Assemble the Pages site from built apps (docs/adr/1550-*.md).
#
# usage: scripts/web-site.sh [--out DIR] [--manifest FILE] [--pages DIR] [--commit NAME=SHA] NAME=PAGE_DIR...
#   --out DIR      the site (default build/site); it is emptied first
#   --pages DIR    every DIR/web-app-NAME/ is the page directory of the app NAME (the artifacts
#                  of the CI jobs that run scripts/web-app.sh)
#   --commit NAME=SHA  the commit that the page of NAME, an app of source kind reusable, was built
#                  from, when it is not that of its ref_file (docs/adr/1773-*.md)
#   NAME=PAGE_DIR  the page directory built for the manifest's app NAME: a
#                  scripts/web-build.sh output, or the sss-web artifact
#                  (docs/adr/1518-*.md)
#
# The site:
#   index.html, gallery.js, gallery.css   the gallery (apps/gallery/)
#   apps.json                             the publishable entries of the manifest, and as .run the
#                                         number of the CI run (GITHUB_RUN_NUMBER; scripts/pages-order.sh) and
#                                         as .commit this repository's (GITHUB_SHA; scripts/site-run.sh)
#   runtime/page.js                       the one copy of the page code
#   apps/NAME/                            each publishable app's page, loading
#                                         ../../runtime/page.js, and picture.png, the picture of its
#                                         card, when it has one
#   apps/ide/index.html, ide/             the browser IDE (scripts/web-ide-publish.sh's page/ and
#                                         ide/; docs/adr/1767-*.md)
# The page of an app of kind reusable also gets credits.html, which names the commit it was built from,
# and a link to it; apps.json has the commit too, and @COMMIT@ in a licence address is replaced by it.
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
declare -A COMMIT
die() { echo "web-site: $*" >&2; exit 2; }

while [ $# -gt 0 ]; do
    case "$1" in
    --out) [ $# -ge 2 ] || die "--out needs a directory"; OUT=$2; shift 2 ;;
    --manifest) [ $# -ge 2 ] || die "--manifest needs a file"; MANIFEST=$2; shift 2 ;;
    --pages) [ $# -ge 2 ] || die "--pages needs a directory"; PAGES=$2; shift 2 ;;
    --commit)
        [ $# -ge 2 ] && [[ $2 =~ ^([a-z0-9][a-z0-9-]*)=([0-9a-f]{40})$ ]] || die "--commit needs NAME=SHA"
        COMMIT[${BASH_REMATCH[1]}]=${BASH_REMATCH[2]}
        shift 2 ;;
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
for name in "${!COMMIT[@]}"; do
    [ "$(jq -r --arg n "$name" '.apps[] | select(.name == $n) | .source.kind' "$MANIFEST")" = reusable ] || die "--commit: $name is not an app of kind reusable"
done
# a pinned or reusable app's entry in the gallery's list carries the commit it was built from
pins='{}'
for name in $(jq -r '.apps[] | select(.source.kind == "pin" or .source.kind == "reusable") | .name' "$MANIFEST"); do
    sha=${COMMIT[$name]:-$("$ROOT/scripts/app-pin.sh" --manifest "$MANIFEST" "$name")} && [ -n "$sha" ] || die "$name: no pinned commit"
    pins=$(jq -c --arg n "$name" --arg s "$sha" '. + {($n): $s}' <<<"$pins")
done
# the IDE's notices are in its version (docs/adr/1767-*.md)
ide=$(sed -n 's/.*<meta name="ide-version" content="\([0-9a-f]*\)">.*/\1/p' "${PAGE[ide]:-none}/page/index.html" 2>/dev/null)
jq --argjson pins "$pins" --arg ide "$ide" --argjson run "${GITHUB_RUN_NUMBER:-null}" --arg sha "${GITHUB_SHA:-}" '(if $run then {run: $run, commit: $sha} else {} end) + {apps: [.apps[] | select(.publishable == true) | {name, title, description, featured: (.featured // false), issue,
        licence: (if .source.kind == "ide" then .licence + {url: "ide/v/\($ide)/credits.html"} else .licence end)}
    + (if .action then {action} else {} end)
    + (if .credit then {credit: (.credit + if $pins[.name] then {commit: $pins[.name]} else {} end)} else {} end)
    + (if .picture then {picture: {alt: .picture.alt}} else {} end)
    + (if .source.kind == "reusable" then {built: {repo: .source.repo, commit: $pins[.name]}} else {} end)
    | .built.commit as $commit | if $commit then .licence.url |= gsub("@COMMIT@"; $commit) else . end]}' \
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
    picture=$(jq -r --arg n "$name" '.apps[] | select(.name == $n) | .picture.file // empty' "$MANIFEST")
    [ -z "$picture" ] || cp "$ROOT/$picture" "$OUT/apps/$name/picture.png" || exit 2
    up=$(jq -r --arg n "$name" '.apps[] | select(.name == $n) | .storage_key_up // 0' "$MANIFEST")
    args=()
    [ "$up" = 0 ] || args=(--storage-up "$up")
    "$ROOT/scripts/web-runtime-link.sh" ${args[@]+"${args[@]}"} "$OUT/apps/$name" ../../runtime || exit 2
    if jq -e --arg n "$name" '.apps[] | select(.name == $n) | .built' "$OUT/apps.json" >/dev/null; then
        # the link is the page's own (runtime/backends/browser/page.js), as for a pinned app (scripts/web-app.sh)
        echo "qbrtConfig.credits = true;" >>"$OUT/apps/$name/config.js" || exit 2
        jq -r --arg n "$name" '.apps[] | select(.name == $n) | @html "<!DOCTYPE html>
<html lang=\"en\"><head><meta charset=\"utf-8\"><meta name=\"viewport\" content=\"width=device-width, initial-scale=1\">
<title>Credits: \(.title)</title>
<style>body { font: 16px/1.5 sans-serif; max-width: 40em; margin: 2em auto; padding: 0 1em; background: #111; color: #ddd; } a { color: #8cf; }</style>
</head><body>
<h1>\(.title)</h1>
<p>Source: <a href=\"\(.built.repo)\">\(.built.repo)</a>, at commit <a href=\"\(.built.repo)/tree/\(.built.commit)\"><code>\(.built.commit)</code></a>.</p>
<p>Licence: <a href=\"\(.licence.url)\">\(.licence.text)</a>.</p>
<p>This page runs the game compiled by <a href=\"https://github.com/theraccoonbear/QBooster\">QBooster</a> from that commit.</p>
</body></html>"' "$OUT/apps.json" >"$OUT/apps/$name/credits.html" || exit 2
    fi
    echo "web-site: apps/$name"
done

"$ROOT/scripts/apps-check.sh" --manifest "$MANIFEST" --site "$OUT" || exit 1
