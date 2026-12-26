#!/usr/bin/env bash
# Build an in-repo app of the gallery for the browser (docs/adr/1550-*.md,
# docs/adr/1638-*.md): the page directory scripts/web-site.sh assembles.
#
# usage: scripts/web-app.sh NAME OUT
#
# NAME is an app of apps/apps.json whose source.kind is in-repo. Its title,
# entry (a .bas file in source.path), data mappings (DIR@PATH, DIR relative to
# source.path), program path and default arguments come from the manifest and
# go to scripts/web-build.sh. Runs where emcc is: here when it is on PATH,
# else in the dev image's emscripten stage (QBOOSTER_DEV_TARGET=emscripten,
# OUT inside this checkout).
set -uo pipefail

ROOT=$(cd "$(dirname "$0")/.." && pwd -P)
MANIFEST=$ROOT/apps/apps.json
die() { echo "web-app: $*" >&2; exit 2; }

[ $# -eq 2 ] || die "usage: $0 NAME OUT"
NAME=$1 OUT=$2
command -v jq >/dev/null 2>&1 || die "jq is needed"
app() { jq -r --arg n "$NAME" ".apps[] | select(.name == \$n and .source.kind == \"in-repo\") | $1 // empty" "$MANIFEST"; }
dir=$(app .source.path)
[ -n "$dir" ] || die "$NAME is not an in-repo app of $MANIFEST"
entry=$(app .entry)
[ -f "$ROOT/$dir/$entry" ] || die "no $dir/$entry"

if ! command -v emcc >/dev/null 2>&1; then
    case "$(cd "$(dirname "$OUT")" 2>/dev/null && pwd -P)" in "$ROOT"/*) ;; *) die "OUT must be inside $ROOT for the container to see it" ;; esac
    echo "web-app: building $NAME in the dev container (emscripten stage)" >&2
    QBOOSTER_DEV_TARGET=emscripten exec "$ROOT/scripts/dev.sh" scripts/web-app.sh "$NAME" "$OUT"
fi

opts=(--title "$(app .title)")
program=$(app .program)
[ -z "$program" ] || opts+=(--program "$program")
args=$(app '.args | join(" ")')
[ -z "$args" ] || opts+=(--args "$args")
while IFS= read -r d; do
    [ -z "$d" ] || opts+=(--data "$ROOT/$dir/${d%%@*}@${d#*@}")
done < <(app '.data[]?')
while IFS= read -r p; do
    [ -z "$p" ] || opts+=(--persist "$p")
done < <(app '.persist[]?')
exec "$ROOT/scripts/web-build.sh" "${opts[@]}" "$ROOT/$dir/$entry" "$OUT"
