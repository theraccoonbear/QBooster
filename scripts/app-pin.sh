#!/usr/bin/env bash
# Print the pinned commit of an app of the apps manifest whose source is a pin
# (docs/adr/1550-*.md, docs/adr/1654-*.md).
#
# usage: scripts/app-pin.sh [--manifest FILE] NAME
#
# The source's ref_file is either a file holding one 40-digit commit SHA (after
# its comment lines), or, with source.name, a list of "NAME SHA URL" lines
# (oracle-programs.ref): the line of that name. Exit status 1 and a message on
# standard error when there is none or it is not a 40-digit SHA.
set -uo pipefail

ROOT=$(cd "$(dirname "$0")/.." && pwd -P)
MANIFEST=$ROOT/apps/apps.json
die() { echo "app-pin: $*" >&2; exit 1; }

if [ "${1:-}" = --manifest ]; then
    [ $# -ge 2 ] || die "--manifest needs a file"
    MANIFEST=$2
    shift 2
fi
[ $# -eq 1 ] || { echo "usage: $0 [--manifest FILE] NAME" >&2; exit 2; }
command -v jq >/dev/null 2>&1 || die "jq is needed"
field() { jq -r --arg n "$1" ".apps[] | select(.name == \$n) | $2 // empty" "$MANIFEST"; }
rf=$(field "$1" .source.ref_file)
[ -n "$rf" ] && [ -f "$ROOT/$rf" ] || die "$1: source.ref_file '$rf' is not a file of this repository"
listed=$(field "$1" .source.name)
if [ -n "$listed" ]; then
    sha=$(grep -v '^#' "$ROOT/$rf" | awk -v n="$listed" '$1 == n { print $2 }')
else
    sha=$(grep -v '^#' "$ROOT/$rf" | tr -d '[:space:]')
fi
[[ $sha =~ ^[0-9a-f]{40}$ ]] || die "$1: $rf does not give a 40-digit commit SHA${listed:+ for $listed}"
echo "$sha"
