#!/usr/bin/env bash
# Say whether main's site may be deployed: not when the one that is published comes from a later run of ci
# (docs/adr/1773-*.md). Two runs of the same commit here can hold different commits of SSS, so the commits
# do not tell which site is the older one; the number of the run does. Run by the job pages of
# .github/workflows/ci.yml inside its concurrency group, so nothing is deployed between this and the deploy.
#
# usage: scripts/pages-order.sh SITE >>"$GITHUB_OUTPUT"
#   SITE   scripts/web-site.sh's output; its apps.json holds the number of its run (.run)
#
# Prints deploy=true or deploy=false. True as well when nothing is published yet, when the published site
# has no number, and for a run that is started again. When the published apps.json cannot be read, the exit
# status is 1 after three attempts, and nothing is deployed.
#
# When the site to deploy has an older commit of SSS than the published one, or nobody can tell (which includes a
# published site that has SSS and no apps.json), it is deployed with a warning and a line in the summary: an older
# SSS writes its settings without the keys it does not know, so a player can lose progress. That is seen here and
# not where the commit is chosen (scripts/sss-published.sh), since another run may have deployed in between.
#
# Environment: GITHUB_REPOSITORY, GH_TOKEN (contents: read), GH (the gh command), SSS_REPO.
set -uo pipefail

[ $# -eq 1 ] && [ -f "$1/apps.json" ] || { echo "usage: $0 SITE" >&2; exit 2; }
GH=${GH:-gh}
SSS_REPO=${SSS_REPO:-theraccoonbear/Super-Spaceguy-Shooter}
number() { jq -er '.run // 0 | numbers'; }
run=$(number <"$1/apps.json") && [ "$run" -gt 0 ] || { echo "pages-order: $1/apps.json has no number of a run" >&2; exit 2; }

err=$(mktemp) || exit 1
trap 'rm -f "$err"' EXIT
there= answer=
for try in 1 2 3; do
    if answer=$(timeout 60 "$GH" api -H 'Accept: application/vnd.github.raw' "repos/$GITHUB_REPOSITORY/contents/apps.json?ref=gh-pages" 2>"$err" </dev/null); then
        there=$(number <<<"$answer") && break
    elif grep -qF '(HTTP 404)' "$err"; then
        there=0 answer=
        break
    fi
    there=
    [ "$try" = 3 ] || sleep 5
done
[ -n "$there" ] || { echo "pages-order: cannot read the published apps.json: $(head -c 300 "$err")${answer:0:300}" >&2; exit 1; }

if [ "$there" -gt "$run" ]; then
    echo "::notice title=Site not deployed::The published site is from run $there of ci, later than this one ($run)" >&2
    [ -z "${GITHUB_STEP_SUMMARY:-}" ] || echo "Site not deployed: the published one is from run $there of ci, later than this one ($run)." >>"$GITHUB_STEP_SUMMARY"
    echo deploy=false
    exit 0
fi
echo deploy=true
if [ -z "$answer" ]; then
    # nothing is published yet, or a site with SSS has lost its list
    for try in 1 2 3; do
        timeout 60 "$GH" api "repos/$GITHUB_REPOSITORY/contents/apps/sss/index.html?ref=gh-pages" --jq .path >/dev/null 2>"$err" </dev/null && break
        ! grep -qF '(HTTP 404)' "$err" || exit 0
        [ "$try" = 3 ] || sleep 5
    done
fi

built() { jq -r '.apps[]? | select(.name == "sss") | .built.commit // empty' 2>/dev/null; }
new=$(built <"$1/apps.json") old=$(built <<<"$answer")
[ "$new" != "$old" ] || exit 0
says=
if [[ $old =~ ^[0-9a-f]{40}$ ]] && [[ $new =~ ^[0-9a-f]{40}$ ]]; then
    for try in 1 2 3; do
        says=$(timeout 60 "$GH" api "repos/$SSS_REPO/compare/$old...$new?per_page=1" --jq .status 2>"$err" </dev/null) && break
        says=
        ! grep -qF '(HTTP 404)' "$err" || break
        [ "$try" = 3 ] || sleep 5
    done
else
    old="no valid commit"
fi
case $says in
ahead | identical) exit 0 ;;
behind) what="SSS goes back: $new is older than the published $old" ;;
*) what="SSS may go back: whether $new is older than what is published ($old) is not known" ;;
esac
echo "::warning title=An older SSS may lose saves::$what. Settings that a newer game wrote can lose keys, such as a story save" >&2
[ -z "${GITHUB_STEP_SUMMARY:-}" ] || echo "**$what.** Settings that a newer game wrote can lose keys, such as a story save." >>"$GITHUB_STEP_SUMMARY"
