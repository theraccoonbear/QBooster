#!/usr/bin/env bash
# Make a page directory built by scripts/web-build.sh use a shared copy of the
# page code instead of its own (docs/adr/1550-*.md).
#
# usage: scripts/web-runtime-link.sh [--storage-up N] DIR RUNTIME_URL
#   DIR          a page directory: index.html, page.js, config.js, sizes.txt
#   RUNTIME_URL  the directory that holds page.js, as a URL relative to DIR's
#                index.html (../../runtime for a page at apps/NAME/)
#   --storage-up N  the page keeps its files in the databases of the directory N
#                levels above its own (docs/adr/1067-*.md), so that a page moved
#                down a level keeps the saves it had; config.js gets the setting
#
# index.html loads RUNTIME_URL/page.js, and DIR/page.js and its line in sizes.txt
# are removed. Nothing else changes.
set -uo pipefail

die() { echo "web-runtime-link: $*" >&2; exit 2; }

UP=
if [ "${1:-}" = --storage-up ]; then
    [ $# -ge 2 ] && [[ $2 =~ ^[0-9]+$ ]] || die "--storage-up needs a number"
    UP=$2
    shift 2
fi
[ $# -eq 2 ] || die "usage: $0 [--storage-up N] DIR RUNTIME_URL"
DIR=$1 URL=${2%/}
[ -d "$DIR" ] || die "no directory $DIR"
case "$URL" in
*[!A-Za-z0-9._/-]* | "" | /* | *://*) die "RUNTIME_URL must be a relative path of plain characters, not '$2'" ;;
esac
for f in index.html page.js config.js; do
    [ -f "$DIR/$f" ] || die "$DIR/$f is missing: not a page directory, or already linked"
done
grep -q '<script src="page.js"></script>' "$DIR/index.html" || die "$DIR/index.html does not load page.js itself"

# no sed -i: its argument differs between GNU and BSD
sed "s|<script src=\"page.js\"></script>|<script src=\"$URL/page.js\"></script>|" "$DIR/index.html" >"$DIR/index.html.new" &&
    mv "$DIR/index.html.new" "$DIR/index.html" || exit 2
rm "$DIR/page.js" || exit 2
if [ -f "$DIR/sizes.txt" ]; then
    sed '/ page\.js$/d' "$DIR/sizes.txt" >"$DIR/sizes.txt.new" && mv "$DIR/sizes.txt.new" "$DIR/sizes.txt" || exit 2
fi
if [ -n "$UP" ]; then
    echo "qbrtConfig.storageUp = $UP;" >>"$DIR/config.js" || exit 2
fi
