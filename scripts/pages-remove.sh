#!/usr/bin/env bash
# Remove a closed pull request's browser preview, pr-N/, from the gh-pages
# branch (docs/adr/1066-*.md). Run by .github/workflows/pages-cleanup.yml in a
# checkout whose origin can be pushed to (contents: write).
#
# usage: scripts/pages-remove.sh PR_NUMBER
# Does nothing when there is no gh-pages branch or no pr-N/ on it.
set -euo pipefail

[ $# -eq 1 ] && [[ $1 =~ ^[0-9]+$ ]] || { echo "usage: scripts/pages-remove.sh PR_NUMBER" >&2; exit 2; }
dir="pr-$1"

if ! git ls-remote --exit-code --heads origin gh-pages >/dev/null; then
    echo "no gh-pages branch: nothing to remove"
    exit 0
fi
git fetch --depth=1 origin gh-pages
git checkout -q -B gh-pages FETCH_HEAD
if [ ! -e "$dir" ]; then
    echo "no $dir on gh-pages: nothing to remove"
    exit 0
fi
git rm -r -q -- "$dir"
git -c user.name='github-actions[bot]' -c user.email='41898282+github-actions[bot]@users.noreply.github.com' \
    commit -q -m "Remove the preview of pull request #$1"
git push origin gh-pages
echo "removed $dir"
