#!/usr/bin/env bash
# The SSS commit that a ci run publishes at apps/sss/ of the site (docs/adr/1773-*.md). Run once, by the
# job sss-web-ref of .github/workflows/ci.yml; every later step uses what it printed.
#
# usage: scripts/sss-published.sh EVENT
#   EVENT   github.event_name
#
# Prints lines for $GITHUB_OUTPUT:
#   sha=SHA        the commit of sss.ref: the page that the tests gate on
#   published=SHA [SHA]
#                  the commits to publish, in the order in which scripts/sss-publish.sh tries them. On a pull
#                  request that of sss.ref alone. Else the newest commit of SSS's master whose own Build run
#                  on that push is green, then the one that the site has now, so that a failure does not put
#                  an older game back; the other way round when the green one is the older. When that of
#                  sss.ref is newer than the one that the site has now, the latter is left out, and so is a
#                  green one that is older than it. That of sss.ref is what sss-publish.sh ends with, and is
#                  named only when it is the green one, or when there is no other
# and, off pull requests, writes a line on it to $GITHUB_STEP_SUMMARY. The commit that the site has now is in
# its apps.json (.built.commit of sss); it is used only when it is 40 hex digits and on SSS's master. What
# SSS's repository, the site or the API answers never makes this fail; only an sss.ref without a commit does.
#
# Environment: GH (the gh command; the test's stub), SSS_REPO, GITHUB_REPOSITORY (whose gh-pages is read).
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

err=$(mktemp) || exit 1
trap 'rm -f "$err"' EXIT
ask() { # REPO API-PATH JQ [HEADER]: retried after 5 and 15 s; status 4 when there is no such thing
    local delay out
    for delay in 5 15 none; do
        out=$(timeout 60 "$GH" api "repos/$1/$2" --jq "$3" ${4:+-H "$4"} </dev/null 2>"$err") && { printf '%s\n' "$out"; return 0; }
        cat "$err" >&2
        ! grep -qF '(HTTP 404)' "$err" || return 4
        [ "$delay" = none ] || sleep "$delay"
    done
    return 1
}
link() { echo "[\`${1:0:12}\`](https://github.com/$SSS_REPO/commit/$1)"; }

warn() { echo "::warning title=$1::$2" >&2; }
is_sha() { [[ $1 =~ ^[0-9a-f]{40}$ ]]; }

# what the site has now
last=$(ask "${GITHUB_REPOSITORY:-theraccoonbear/QBooster}" "contents/apps.json?ref=gh-pages" \
    '.apps[] | select(.name == "sss") | .built.commit // empty' 'Accept: application/vnd.github.raw')
got=$?
not_used=
if [ $got -eq 4 ]; then
    last=
    # nothing is published yet, or the site has lost its list
    ask "${GITHUB_REPOSITORY:-theraccoonbear/QBooster}" "contents/apps/sss/index.html?ref=gh-pages" .path >/dev/null
    [ $? -eq 4 ] || not_used="the published site has no apps.json"
elif [ $got -ne 0 ]; then
    not_used="the published apps.json could not be read"
elif ! is_sha "$last"; then
    not_used="the published apps.json does not name a commit"
else
    where=$(ask "$SSS_REPO" "compare/$last...master?per_page=1" .status)
    got=$?
    case $where in
    ahead | identical) ;;
    *)
        if [ $got -eq 0 ] || [ $got -eq 4 ]; then not_used="$last is not on \`master\`"; else not_used="nobody could tell whether $last is on \`master\`"; fi ;;
    esac
fi
if [ -n "$not_used" ]; then
    last=
    warn "The published SSS is no fallback" "$not_used"
fi
fallback=$last
pin_newer=
if [ -n "$last" ] && [ "$last" != "$pin" ] && [ "$(ask "$SSS_REPO" "compare/$last...$pin?per_page=1" .status)" = ahead ]; then
    fallback=
    pin_newer=" The commit that the site has now, $(link "$last"), is older than that of \`sss.ref\` and is not tried."
fi

green=$(ask "$SSS_REPO" "actions/workflows/build.yml/runs?branch=master&event=push&status=success&per_page=1" '.workflow_runs[0].head_sha // empty')
pin_over_green=
if is_sha "$green" && [ "$green" != "$pin" ]; then
    if [ "$green" = "$last" ] && [ -n "$pin_newer" ]; then pin_over_green=1
    elif [ "$(ask "$SSS_REPO" "compare/$green...$pin?per_page=1" .status)" = ahead ]; then pin_over_green=1; fi
fi
if [ -n "$pin_over_green" ]; then
    if [ -n "$fallback" ]; then
        published=$last
        said="SSS to publish: $(link "$last"), as now."
    else
        published=$pin
        said="SSS to publish: $(link "$pin"), the commit of \`sss.ref\`."
    fi
    said+=" The newest commit of \`master\` with a green Build run, $(link "$green"), is older than that of \`sss.ref\`."
elif is_sha "$green"; then
    published=$green
    said="SSS to publish: $(link "$green"), the newest commit of \`master\` with a green Build run."
    head=$(ask "$SSS_REPO" commits/master .sha)
    if is_sha "$head" && [ "$head" != "$green" ]; then
        said+=" The head of \`master\`, $(link "$head"), has none (yet)."
    fi
    if [ -n "$last" ] && [ "$last" != "$green" ]; then
        if [ "$(ask "$SSS_REPO" "compare/$last...$green?per_page=1" .status)" = behind ]; then
            published="$last $green"
            said="SSS to publish: $(link "$last"), as now. The newest commit of \`master\` with a green Build run, $(link "$green"), is older."
            if [ -n "$pin_newer" ]; then
                published=$pin
                said="SSS to publish: $(link "$pin"), the commit of \`sss.ref\`. The newest commit of \`master\` with a green Build run, $(link "$green"), is older."
            fi
        elif [ -n "$fallback" ]; then
            published="$green $last"
            said+=" If that fails: $(link "$last"), as now."
        fi
    fi
elif [ -n "$fallback" ]; then
    published=$last
    said="SSS to publish: $(link "$last"), as now: no commit of \`master\` with a green Build run could be found."
    warn "SSS published as before" "no green commit of SSS's master could be found"
else
    published=$pin
    said="SSS to publish: $(link "$pin"), the commit of \`sss.ref\`: no commit of \`master\` with a green Build run could be found."
    warn "SSS published from sss.ref" "no green commit of SSS's master could be found"
fi
said+=$pin_newer
[ -z "$not_used" ] || said+=" The commit that the site has now is no fallback: $not_used."
echo "published=$published"
[ -z "${GITHUB_STEP_SUMMARY:-}" ] || printf '%s The tests use the commit of `sss.ref`, %s.\n' "$said" "$(link "$pin")" >>"$GITHUB_STEP_SUMMARY"
