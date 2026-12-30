#!/usr/bin/env bash
# Build an in-repo or pinned app of the apps manifest (apps/apps.json) for the browser
# (docs/adr/1550-*.md, docs/adr/1639-*.md, docs/adr/1654-*.md).
#
# usage: scripts/web-app.sh --list          the in-repo and pinned apps' names, as a JSON array on a line
#                                           "matrix=[...]" (a GitHub Actions job output)
#        scripts/web-app.sh [--out DIR] NAME   build NAME into DIR (default build/web-apps/NAME)
#
# The build is scripts/web-build.sh on the manifest entry's source.path/entry (a pinned app's: the
# entry in its checkout build/oracle/NAME, which scripts/fetch-oracle.sh puts at the commit of
# oracle-programs.ref and which stays unmodified), with its data, program, persist and args fields
# and its title. A pinned app also gets credits.html and its licence file, LICENSE.txt, in the page
# directory (the credit of the manifest entry, the pinned commit, and the line that qbooster compiled
# it) and a link to the credits on its page; so does an in-repo app with a credit, without a commit. It runs where emcc is: here when
# it is on PATH, else in the dev image's emscripten stage through
# QBOOSTER_DEV_TARGET=emscripten scripts/dev.sh. The result is a page directory that
# scripts/web-site.sh puts under apps/NAME/ of the site; CI uploads it as the artifact
# web-app-NAME (--pages of web-site.sh reads the artifacts' directories).
set -uo pipefail

ROOT=$(cd "$(dirname "$0")/.." && pwd -P)
MANIFEST=$ROOT/apps/apps.json
die() { echo "web-app: $*" >&2; exit 2; }
command -v jq >/dev/null 2>&1 || die "jq is needed"

if [ "${1:-}" = --list ]; then
    echo "matrix=$(jq -c '[.apps[] | select(.source.kind == "in-repo" or .source.kind == "pin") | .name]' "$MANIFEST")"
    exit 0
fi
OUT=
if [ "${1:-}" = --out ]; then
    [ $# -ge 2 ] || die "--out needs a directory"
    OUT=$2
    shift 2
fi
[ $# -eq 1 ] || die "usage: $0 --list | [--out DIR] NAME"
NAME=$1
[[ $NAME =~ ^[a-z0-9][a-z0-9-]*$ ]] || die "bad app name '$NAME'"
[ -n "$OUT" ] || OUT=$ROOT/build/web-apps/$NAME

app() { jq -r --arg n "$NAME" ".apps[] | select(.name == \$n) | $1 // empty" "$MANIFEST"; }
kind=$(app .source.kind)
case "$kind" in in-repo | pin) ;; *) die "$NAME is neither an in-repo nor a pinned app of $MANIFEST" ;; esac
entry=$(app .entry)

cd "$ROOT" || exit 2
if [ "$kind" = pin ]; then
    # the checkout at the pinned commit: fetched here (it needs the network, which the container has
    # not), checked again in the container; a checkout that is not at the commit is an error
    pin=$("$ROOT/scripts/app-pin.sh" --manifest "$MANIFEST" "$NAME") || exit 2
    "$ROOT/$(app .source.fetch)" "$(app .source.name)" >/dev/null || die "cannot get the pinned source of $NAME"
    path=build/oracle/$(app .source.name)
else
    path=$(app .source.path)
fi
[ -f "$ROOT/$path/$entry" ] || die "no $path/$entry"
if ! command -v emcc >/dev/null 2>&1; then
    case "$OUT" in "$ROOT"/*) ;; *) die "the output must be inside $ROOT for the container to see it, not $OUT" ;; esac
    echo "web-app: building $NAME in the dev container (emscripten stage)" >&2
    QBOOSTER_DEV_TARGET=emscripten scripts/dev.sh scripts/web-app.sh --out "$OUT" "$NAME" || die "the build failed (see above)"
    exit 0
fi

args=()
# a data entry is DIR@PATH, DIR relative to the repository
while IFS= read -r d; do [ -z "$d" ] || args+=(--data "$ROOT/${d%%@*}@${d#*@}"); done < <(app '.data[]?')
while IFS= read -r p; do [ -z "$p" ] || args+=(--persist "$p"); done < <(app '.persist[]?')
prog=$(app .program)
[ -z "$prog" ] || args+=(--program "$prog")
argv=$(app '.args | join(" ")')
[ -z "$argv" ] || args+=(--args "$argv")
args+=(--title "$(app .title)")
# the on-screen keys of a keyboard program (docs/adr/1668-*.md)
touch=$(jq -c --arg n "$NAME" '.apps[] | select(.name == $n) | .touch // empty' "$MANIFEST")
[ -z "$touch" ] || args+=(--touch "$touch")
credit=$(app .credit.author)
[ -z "$credit" ] || args+=(--credits)
[ "$(app .qbasic_sound)" != true ] || args+=(--qbasic-sound)
scripts/web-build.sh "${args[@]}" "$ROOT/$path/$entry" "$OUT" || die "the build failed (see above)"
[ -f "$OUT/index.html" ] || die "no $OUT/index.html"

if [ "$kind" = pin ]; then
    # the checkout is still at the commit and unmodified: what was built is the upstream program
    [ "$(git -C "$ROOT/$path" rev-parse HEAD)" = "$pin" ] && [ -z "$(git -C "$ROOT/$path" status --porcelain --untracked-files=all)" ] ||
        die "$path is not the unmodified commit $pin"
fi
if [ -n "$credit" ]; then
    lic=$(app .credit.licence_file)
    [ -f "$ROOT/$path/$lic" ] || die "no licence file $path/$lic"
    cp "$ROOT/$path/$lic" "$OUT/LICENSE.txt" || exit 2
    esc() { printf '%s' "$1" | sed -e 's/&/\&amp;/g' -e 's/</\&lt;/g' -e 's/>/\&gt;/g' -e 's/"/\&quot;/g'; }
    repo=$(app .credit.repo)
    {
        echo '<!DOCTYPE html>'
        echo '<html lang="en"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width, initial-scale=1">'
        echo "<title>Credits: $(esc "$(app .title)")</title>"
        echo '<style>body { font: 16px/1.5 sans-serif; max-width: 40em; margin: 2em auto; padding: 0 1em; background: #111; color: #ddd; } a { color: #8cf; }</style>'
        echo '</head><body>'
        echo "<h1>$(esc "$(app .title)")</h1>"
        echo "<p>By $(esc "$(app .credit.author)").</p>"
        if [ "$kind" = pin ]; then
            echo "<p>Source: <a href=\"$(esc "$repo")\">$(esc "$repo")</a>, at commit <a href=\"$(esc "$repo")/tree/$pin\"><code>$pin</code></a>.</p>"
            echo "<p>Licence: $(esc "$(app .licence.text)") (<a href=\"LICENSE.txt\">the licence text</a>, as it stands in the repository at that commit).</p>"
            echo '<p>This page runs the game compiled by <a href="https://github.com/theraccoonbear/QBooster">QBooster</a> from that commit, with no change to the source.</p>'
        else
            echo "<p>$(esc "$(app .description)")</p>"
            echo "<p>Source: <a href=\"$(esc "$repo")\">$(esc "$repo")</a>.</p>"
            echo "<p>Licence: $(esc "$(app .licence.text)") (<a href=\"LICENSE.txt\">the licence text</a>).</p>"
            changes=$(app .credit.changes)
            echo "<p>This page runs the program, $(esc "${changes:-unmodified}"), compiled by <a href=\"https://github.com/theraccoonbear/QBooster\">QBooster</a>.</p>"
        fi
        echo '</body></html>'
    } >"$OUT/credits.html" || exit 2
    (cd "$OUT" && find . -type f ! -name sizes.txt -printf '%s %P\n' | sort -k2 >sizes.txt) || exit 2
fi
echo "web-app: $NAME built in $OUT"
