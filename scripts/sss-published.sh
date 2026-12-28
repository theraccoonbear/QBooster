#!/usr/bin/env bash
# The SSS commit that a ci run publishes at apps/sss/ of the site (docs/adr/1773-*.md). Run once, by the
# job sss-web-ref of .github/workflows/ci.yml; every later step uses what it printed.
#
# usage: scripts/sss-published.sh EVENT
#   EVENT   github.event_name
#
# Prints lines for $GITHUB_OUTPUT:
#   sha=SHA        the commit of sss.ref: the page that the tests gate on
#   published=SHA  the commit to publish. On a pull request that of sss.ref; else the newest commit of SSS's
#                  master whose own Build run on that push is green, and that of sss.ref when there is no
#                  answer to that question
# and, off pull requests, writes a line on it to $GITHUB_STEP_SUMMARY. What SSS's repository or the API
# answers never makes it fail; only an sss.ref without a commit does.
#
# Environment: GH (the gh command; the test's stub), SSS_REPO.
set -uo pipefail

ROOT=$(cd "$(dirname "$0")/.." && pwd -P)
GH=${GH:-gh}
SSS_REPO=${SSS_REPO:-theraccoonbear/Super-Spaceguy-Shooter}
[ $# -eq 1 ] || { echo "usage: $0 EVENT" >&2; exit 2; }

pin=$(grep -v '^#' "$ROOT/sss.ref" | tr -d '[:space:]')
[[ $pin =~ ^[0-9a-f]{40}$ ]] || { echo "sss-published: sss.ref does not hold a 40-digit commit SHA" >&2; exit 1; }
echo "sha=$pin"
if [ "$1" = pull_request ]; then
    echo "published=$pin"
    exit 0
fi

ask() { # API-PATH JQ: retried after 5 and 15 s
    local delay out
    for delay in 5 15 none; do
        out=$(timeout 60 "$GH" api "repos/$SSS_REPO/$1" --jq "$2" </dev/null) && { printf '%s\n' "$out"; return 0; }
        [ "$delay" = none ] || sleep "$delay"
    done
    return 1
}
link() { echo "[\`${1:0:12}\`](https://github.com/$SSS_REPO/commit/$1)"; }

green=$(ask "actions/workflows/build.yml/runs?branch=master&event=push&status=success&per_page=1" '.workflow_runs[0].head_sha // empty')
if [[ $green =~ ^[0-9a-f]{40}$ ]]; then
    published=$green
    said="SSS to publish: $(link "$green"), the newest commit of \`master\` with a green Build run."
    head=$(ask commits/master .sha)
    if [[ $head =~ ^[0-9a-f]{40}$ ]] && [ "$head" != "$green" ]; then
        said+=" The head of \`master\`, $(link "$head"), has none (yet)."
    fi
else
    published=$pin
    said="SSS to publish: $(link "$pin"), the commit of \`sss.ref\`: no commit of \`master\` with a green Build run could be found."
    echo "::warning title=SSS published from sss.ref::no green commit of SSS's master could be found" >&2
fi
echo "published=$published"
[ -z "${GITHUB_STEP_SUMMARY:-}" ] || printf '%s The tests use the commit of `sss.ref`, %s.\n' "$said" "$(link "$pin")" >>"$GITHUB_STEP_SUMMARY"
