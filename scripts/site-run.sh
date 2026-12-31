#!/usr/bin/env bash
# What a ci run does for the site (docs/adr/1773-*.md): whether its jobs build one, and whether the job site
# also publishes the newest SSS or tests how that is done. Run by the job sss-web-ref of
# .github/workflows/ci.yml, after scripts/sss-published.sh.
#
# usage: scripts/site-run.sh EVENT "SHA..."
#        scripts/site-run.sh --match <FILE-LIST
#   EVENT    refresh for a daily run that has the site's jobs only, left-out for a short run without them
#            (scripts/ci-short.sh), else github.event_name
#   SHA...   the commits of SSS to try (scripts/sss-published.sh)
#   --match  print the paths of FILE-LIST (one per line) that are part of the publishing; exit 0 if there is
#            one, 1 if not
#
# Prints lines for $GITHUB_OUTPUT:
#   build=true|false          whether the site's jobs run
#   publish=true|false|test   what the job site does with scripts/sss-publish.sh: use it, nothing, or --test
#
# - A pull request builds the site. It tests the publishing when it changes one of the paths below; when that
#   cannot be told, too.
# - The daily run for the site alone (refresh; scripts/ci-reuse.sh gives it only when a complete run has tested
#   this commit) builds nothing when the published site is from this commit and has the first of the SHAs.
#   When the published record cannot be read, it builds.
# - Every other run builds and publishes.
#
# Environment: GH (the gh command; the test's stub), GITHUB_REPOSITORY, GITHUB_SHA.
set -uo pipefail

# what sss-publish.sh runs, and what decides on it
PUBLISH_PATHS='^(scripts/(sss-publish(ed)?|site-run|fetch-sss|sss-web(-check)?|sss-game|web-(site(-test)?|build|runtime-link|serve|app)|apps-check|app-pin|dev)\.(sh|py)$|scripts/web-test(-saves)?\.mjs$|runtime/tests/browser/sss-saves/|apps/|runtime/backends/browser/|\.github/workflows/(ci|sss-web)\.yml$|sss\.ref$|Makefile$)'
match() { grep -E "$PUBLISH_PATHS"; }
if [ "${1:-}" = --match ]; then
    [ $# -eq 1 ] || { echo "usage: $0 --match <FILE-LIST" >&2; exit 2; }
    match
    exit
fi
[ $# -eq 2 ] || { echo "usage: $0 EVENT \"SHA...\"" >&2; exit 2; }
GH=${GH:-gh}

decide() { # BUILD PUBLISH REASON
    echo "build=$1"
    echo "publish=$2"
    echo "site-run: $3" >&2
    [ "$1" = true ] || [ -z "${GITHUB_STEP_SUMMARY:-}" ] || echo "The site is not built: $3." >>"$GITHUB_STEP_SUMMARY"
    exit 0
}

case $1 in
pull_request)
    git rev-parse -q --verify HEAD^2 >/dev/null || decide true test "HEAD is no merge commit: nobody can tell what the pull request changes"
    # without renames, whose old path would not be listed
    files=$(git diff --no-renames --name-only HEAD^1 HEAD) || decide true test "git diff failed"
    hits=$(match <<<"$files")
    [ -z "$hits" ] || decide true test "the publishing is changed: $(head -n 5 <<<"$hits" | tr '\n' ' ')"
    decide true false "nothing of the publishing is changed" ;;
left-out) decide false false "the short run leaves it out" ;;
refresh) ;;
*) decide true true "event $1" ;;
esac

ask() { # API-PATH JQ [HEADER]: retried after 5 and 15 s
    local delay
    for delay in 5 15 none; do
        timeout 60 "$GH" api "repos/$GITHUB_REPOSITORY/$1" --jq "$2" ${3:+-H "$3"} </dev/null && return 0
        [ "$delay" = none ] || sleep "$delay"
    done
    return 1
}
there=$(ask "contents/apps.json?ref=gh-pages" '"\(.commit // "") \(.apps[] | select(.name == "sss") | .built.commit // "")"' 'Accept: application/vnd.github.raw')
[ "$there" != "$GITHUB_SHA ${2%% *}" ] || decide false false "the published site is from $GITHUB_SHA and has SSS at ${2%% *}"
decide true true "the published site is from ${there:-an unknown commit}, not from $GITHUB_SHA with SSS at ${2%% *}"
