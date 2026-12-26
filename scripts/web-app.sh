#!/usr/bin/env bash
# Build an in-repo app of the apps manifest (apps/apps.json) for the browser
# (docs/adr/1550-*.md, docs/adr/1639-*.md).
#
# usage: scripts/web-app.sh --list          the in-repo apps' names, as a JSON array on a line
#                                           "matrix=[...]" (a GitHub Actions job output)
#        scripts/web-app.sh [--out DIR] NAME   build NAME into DIR (default build/web-apps/NAME)
#
# The build is scripts/web-build.sh on the manifest entry's source.path/entry, with its
# data, program, persist and args fields and its title. It runs where emcc is: here when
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
    echo "matrix=$(jq -c '[.apps[] | select(.source.kind == "in-repo") | .name]' "$MANIFEST")"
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
[ "$(app .source.kind)" = in-repo ] || die "$NAME is not an in-repo app of $MANIFEST"
path=$(app .source.path)
entry=$(app .entry)
[ -f "$ROOT/$path/$entry" ] || die "no $path/$entry"

cd "$ROOT" || exit 2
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
scripts/web-build.sh "${args[@]}" "$ROOT/$path/$entry" "$OUT" || die "the build failed (see above)"
[ -f "$OUT/index.html" ] || die "no $OUT/index.html"
echo "web-app: $NAME built in $OUT"
