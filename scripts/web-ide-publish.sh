#!/usr/bin/env bash
# From the page of the QB64-PE IDE (scripts/web-ide.sh), what is published of it on the Pages site
# (docs/adr/1767-*.md). It is published there and nowhere else: no release, package or download of its own.
#
# usage: scripts/web-ide-publish.sh [--page PAGE] [OUT]
#   PAGE   default build/web-ide/page
#   OUT    default build/web-apps/ide; it is replaced. For scripts/web-site.sh, ide=OUT
#
# OUT gets:
#   page/index.html      the site's apps/ide/index.html: apps/ide/index.html with the version and the sizes
#   ide/v/VERSION/       the files of tools/web-ide/published.txt and no others. VERSION is the SHA-256 of the
#                        lines "SHA256  PATH", sorted by path
#   ide/files/SHA256.gz  what the Builder downloads (scripts/web-pack.mjs)
# Needs node.
set -uo pipefail
export LC_ALL=C

ROOT=$(cd "$(dirname "$0")/.." && pwd -P)
die() { echo "web-ide-publish: $*" >&2; exit 2; }
PAGE=$ROOT/build/web-ide/page
if [ "${1:-}" = --page ]; then
    [ $# -ge 2 ] || die "--page needs a directory"
    PAGE=$2
    shift 2
fi
[ $# -le 1 ] || die "usage: $0 [--page PAGE] [OUT]"
OUT=${1:-$ROOT/build/web-apps/ide}
[ -f "$PAGE/run/files.json" ] || die "$PAGE is not the IDE's page: run scripts/web-ide.sh --build-only first"
[ ! -e "$OUT" ] || [ -f "$OUT/page/index.html" ] || die "$OUT is not of this script; nothing was changed"

# half of it is of no use, and would not be known as this script's
trap 'rm -rf -- "$OUT"' EXIT
rm -rf -- "$OUT" && mkdir -p "$OUT/page" "$OUT/ide/v" || exit 2
new=$OUT/ide/new
# the Builder's files go to ide/files, and files.json gets their addresses there
cp -r "$PAGE" "$new" && node "$ROOT/scripts/web-pack.mjs" "$new/run" "$OUT/ide/files" ../../../files/ </dev/null || die "cannot pack the Builder's files"
grep -v '^#' "$ROOT/tools/web-ide/published.txt" >"$OUT/list" || exit 2
while IFS= read -r p; do
    # shellcheck disable=SC2086
    (cd "$new" && ls $p 2>/dev/null) || die "$PAGE has no $p"
done <"$OUT/list" >"$OUT/wanted"
(cd "$new" && find . ! -type d) | sed 's|^\./||' | sort >"$OUT/there"
sort "$OUT/wanted" | comm -13 - "$OUT/there" | while IFS= read -r p; do rm -- "$new/$p" || exit 1; done || exit 2
find "$new" -type d -empty -delete
rm "$OUT/list" "$OUT/wanted" "$OUT/there"

V=$(cd "$new" && find . -type f | sed 's|^\./||' | sort | xargs sha256sum | sha256sum | cut -d ' ' -f 1) && [ ${#V} = 64 ] || die "cannot name the version"
mb() { awk '{ s += $1 } END { print int(s / 1e6 + 0.999) }'; }
open=$(cd "$new" && stat -c %s index.html config.js page.js qb64pe.data qb64pe.data.js jspi/* web-ide/* run/*.mjs | mb)
run=$(stat -c %s "$OUT"/ide/files/* | mb)
mv "$new" "$OUT/ide/v/$V" || exit 2
sed -e "s/@VERSION@/$V/" -e "s/@OPEN_MB@/$open/" -e "s/@RUN_MB@/$run/" "$ROOT/apps/ide/index.html" >"$OUT/page/index.html" || exit 2
trap - EXIT
echo "web-ide-publish: $OUT: version $V, $(find "$OUT/ide/v" -type f | wc -l) files, $open MB to open and $run MB for the first build"
