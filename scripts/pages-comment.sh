#!/usr/bin/env bash
# Post, or update, the pull request's comment that links its browser preview
# on GitHub Pages (docs/adr/1066-*.md, docs/adr/1550-*.md): the gallery and each
# publishable app of apps/apps.json. Run by the pages-comment job of
# .github/workflows/ci.yml after the preview is pushed to gh-pages/pr-N/.
#
# usage: scripts/pages-comment.sh PR_NUMBER
#   GH_TOKEN           a token with pull-requests: write
#   GITHUB_REPOSITORY  owner/name (set by Actions)
#   PR_HEAD_SHA        the commit the preview was built from
# One comment per pull request, found by its first line, is edited on each push.
set -euo pipefail

[ $# -eq 1 ] && [[ $1 =~ ^[0-9]+$ ]] || { echo "usage: scripts/pages-comment.sh PR_NUMBER" >&2; exit 2; }
n=$1
repo=${GITHUB_REPOSITORY:?}
owner=${repo%%/*}
name=${repo#*/}
url="https://${owner,,}.github.io/$name/pr-$n/"
marker='<!-- qbooster-pages-preview -->'
apps=$(jq -r --arg u "$url" '.apps[] | select(.publishable == true) | "- [\(.title)](\($u)apps/\(.name)/)"' "$(dirname "$0")/../apps/apps.json")
body="$marker
Browser preview of this pull request (the gallery and its programs, built from ${PR_HEAD_SHA:0:12}): $url

$apps

The page loads the JSPI build where the browser has it and the Asyncify build elsewhere; \`?wasm=asyncify\` forces the second. Click or press a key to start. The preview is removed when the pull request closes."

id=$(gh api --paginate "repos/$repo/issues/$n/comments" \
    --jq ".[] | select(.body | startswith(\"$marker\")) | .id" | head -n 1)
if [ -n "$id" ]; then
    gh api -X PATCH "repos/$repo/issues/comments/$id" -f body="$body" >/dev/null
else
    gh api -X POST "repos/$repo/issues/$n/comments" -f body="$body" >/dev/null
fi
echo "$url"
