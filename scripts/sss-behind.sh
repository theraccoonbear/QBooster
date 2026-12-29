#!/usr/bin/env bash
# Fail when the published SSS has not followed SSS's master for longer than a passing error lasts
# (docs/adr/1773-*.md). The last job of the daily run of .github/workflows/ci.yml, after the deploy.
#
# usage: scripts/sss-behind.sh
#
# Exit status 1, with an error on the run and a line in $GITHUB_STEP_SUMMARY, when for more than two days
#   - the published site has not had the newest commit of master with a green Build run, or
#   - master has had pushes after that commit, none of them green;
# and when the runs or the published apps.json cannot be read. The time is that of SSS's runs, so nothing
# is stored: the end of the green run, and the start of the first one after it.
#
# Environment: GH (the gh command; the test's stub), GITHUB_REPOSITORY, SSS_REPO, NOW (seconds since 1970;
# the test's). Needs jq.
set -uo pipefail

GH=${GH:-gh}
SSS_REPO=${SSS_REPO:-theraccoonbear/Super-Spaceguy-Shooter}
NOW=${NOW:-$(date +%s)}
LIMIT=$((2 * 24 * 3600))

bad=0
report() { # TITLE TEXT
    echo "::error title=$1::$2"
    [ -z "${GITHUB_STEP_SUMMARY:-}" ] || echo "**$1:** $2" >>"$GITHUB_STEP_SUMMARY"
    bad=1
}
ask() { # API-PATH [HEADER]: retried after 5 and 15 s
    local delay
    for delay in 5 15 none; do
        timeout 60 "$GH" api "repos/$1" ${2:+-H "$2"} </dev/null && return 0
        [ "$delay" = none ] || sleep "$delay"
    done
    return 1
}
cannot() { report "SSS not checked" "$1 could not be read"; exit 1; }

runs=$(ask "$SSS_REPO/actions/workflows/build.yml/runs?branch=master&event=push&per_page=100") || cannot "the runs of SSS's master"
# newest first. GREEN: the newest green one; its end; the start of the first one after it, and how many there are
read -r green ended next after < <(jq -r '.workflow_runs as $r | ($r | map(.conclusion == "success") | index(true)) as $i
    | if $i == null then "none 0 0 0" else [$r[$i].head_sha, ($r[$i].updated_at | fromdate),
        (if $i > 0 then $r[$i - 1].created_at | fromdate else 0 end), $i] | map(tostring) | join(" ") end' <<<"$runs" 2>/dev/null)
[[ ${after:-} =~ ^[0-9]+$ ]] || cannot "the runs of SSS's master"
if [ "$green" = none ]; then
    report "SSS's master is red" "none of its last 100 pushes has a green Build run"
    exit 1
fi

published=$(ask "$GITHUB_REPOSITORY/contents/apps.json?ref=gh-pages" 'Accept: application/vnd.github.raw' |
    jq -r '.apps[] | select(.name == "sss") | .built.commit // empty' 2>/dev/null)
[[ $published =~ ^[0-9a-f]{40}$ ]] || cannot "the published apps.json"

# a published commit from after the green one, whose run turned red later, is not behind
newer=$(jq -r --arg p "$published" --argjson i "$after" '.workflow_runs[:$i] | map(.head_sha == $p) | any' <<<"$runs")
days() { echo "$(((NOW - $1) / 86400)) days"; }
if [ "$published" != "$green" ] && [ "$newer" != true ] && [ $((NOW - ended)) -gt $LIMIT ]; then
    report "SSS's master is not published" "the site has $published. $green, the newest commit of master with a green Build run, has been green for $(days "$ended"). Why it is not published is in the summary of the run that deployed last"
fi
if [ "$after" -gt 0 ] && [ $((NOW - next)) -gt $LIMIT ]; then
    report "SSS's master is red" "$after push(es) after $green have no green Build run, the first of them $(days "$next") old"
fi
[ "$bad" = 0 ] && echo "sss-behind: published $published, newest green commit $green, $after push(es) after it"
exit $bad
