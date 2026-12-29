#!/bin/sh
# Print the ADR index: number, status and title of every ADR.
#
# Usage: scripts/adr-index.sh [--check]
#
# Each docs/adr/NNNN-*.md file contributes one row: its number (from the file
# name), its title (the first heading, without the "ADR-NNNN: " prefix) and its
# status (the "- **Status:** ..." line, if present). The index is not kept in
# the repository: every new ADR would add its row in the same place, so any two
# branches with an ADR would conflict (#804).
#
# Exits non-zero when two ADR files share a number or one has no heading;
# --check does only that and prints no index.

set -u

ROOT=$(cd "$(dirname "$0")/.." && pwd -P)
DIR=$ROOT/docs/adr

mode=print
case ${1:-} in
'') ;;
--check) mode=check ;;
*)
    echo "usage: scripts/adr-index.sh [--check]" >&2
    exit 2
    ;;
esac

T=$(mktemp -d) || exit 1
trap 'rm -rf "$T"' EXIT

# Duplicate numbers.
for f in "$DIR"/[0-9][0-9][0-9][0-9]-*.md; do
    [ -e "$f" ] || continue
    n=$(basename "$f")
    echo "${n%%-*}"
done | sort | uniq -d >"$T/dups"
if [ -s "$T/dups" ]; then
    while read -r n; do
        echo "adr-index: ADR number $n is used by more than one file:" >&2
        for f in "$DIR/$n"-*.md; do
            echo "  docs/adr/$(basename "$f")" >&2
        done
    done <"$T/dups"
    exit 1
fi

# The table.
{
    echo "| ADR | Status | Decision |"
    echo "|---|---|---|"
    for f in "$DIR"/[0-9][0-9][0-9][0-9]-*.md; do
        [ -e "$f" ] || continue
        base=$(basename "$f")
        num=${base%%-*}
        title=$(awk '/^# / { sub(/^# */, ""); sub(/^ADR-[0-9]+: */, ""); print; exit }' "$f")
        status=$(awk '/^- \*\*Status:\*\*/ { sub(/^- \*\*Status:\*\* */, ""); print; exit }' "$f")
        if [ -z "$title" ]; then
            echo "adr-index: docs/adr/$base has no first heading" >&2
            exit 1
        fi
        echo "| [$num]($base) | $status | $title |"
    done
} >"$T/table" || exit 1

[ "$mode" = check ] || cat "$T/table"
