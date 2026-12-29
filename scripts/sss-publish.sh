#!/usr/bin/env bash
# Put SSS at the commit to publish in the site that is already assembled and tested with the commit of
# sss.ref (docs/adr/1773-*.md). Run by the job site of .github/workflows/ci.yml, off pull requests.
#
# usage: scripts/sss-publish.sh "SHA..." [WEB-SITE-ARGS...]
#        scripts/sss-publish.sh --test [WEB-SITE-ARGS...]
#   SHA...          the commits of SSS to try, in this order, in one argument (scripts/sss-published.sh)
#   WEB-SITE-ARGS   what scripts/web-site.sh got for the other apps, such as --pages DIR
#
# Builds SSS's page at SHA as .github/workflows/sss-web.yml does, assembles a second site with it
# (build/site-published) and runs scripts/web-site-test.sh --sss on that. When all of it passes, the second
# site takes the place of build/site. When anything fails, the next commit is tried. After the last one, and at
# the commit of sss.ref, build/site stays as it is. A warning and a line in $GITHUB_STEP_SUMMARY say which
# commit is published when it is not the first, and why. Whether it is older than the one that the site has
# now is said where the site is deployed (scripts/pages-order.sh).
#
# --test, on a pull request that changes the publishing (scripts/site-run.sh), does all of this with the commit
# of sss.ref, which is known to build and start, as build/site has it. So a failure is one of these scripts, and
# the exit status is 1. build/site stays as it is in every case.
#
# A failure of SSS or of its build is therefore exit status 0, but for --test. It is 2 for a wrong call or without
# build/site, and 1 when the new site cannot take the place of the old one.
#
# Environment: SSS_DB_URL, SSS_DB_KEY (docs/adr/1486-*.md), SSS_TOKEN (scripts/fetch-sss.sh).
set -uo pipefail

ROOT=$(cd "$(dirname "$0")/.." && pwd -P)
TEST=
if [ "${1:-}" = --test ]; then
    TEST=1
else
    [ $# -ge 1 ] && [[ $1 =~ ^[0-9a-f]{40}(\ [0-9a-f]{40})*$ ]] || { echo "usage: $0 \"SHA...\"|--test [WEB-SITE-ARGS...]" >&2; exit 2; }
fi
read -r -a TRY <<<"$1"
shift
cd "$ROOT" || exit 2
[ -f build/site/index.html ] || { echo "sss-publish: no build/site: run scripts/web-site.sh first" >&2; exit 2; }
PIN=$(grep -v '^#' sss.ref | tr -d '[:space:]')
NEW=$ROOT/build/site-published

say() {
    echo "sss-publish: $1"
    [ -z "${GITHUB_STEP_SUMMARY:-}" ] || printf '%s\n' "$1" >>"$GITHUB_STEP_SUMMARY"
}
failed=
published() { # WHAT NOTE
    if [ -z "$failed" ]; then
        say "SSS published: $1.$2"
    else
        say "**SSS published: $1**, not $failed.$2"
        echo "::warning title=SSS published at another commit::$1, not $failed"
    fi
}

step() { # SECONDS WHAT COMMAND...: the first that fails ends the attempt
    local limit=$1 what=$2
    shift 2
    echo "sss-publish: $SHA: $what"
    timeout "$limit" "$@" </dev/null && return 0
    failed+="${failed:+, nor }$SHA: $what failed"
    return 1
}
attempt() { # WEB-SITE-ARGS...: $NEW with SSS at $SHA
    step 300 "clearing the attempt before" rm -rf build/sss "$NEW" &&
        step 900 "fetching it" env SSS_COMMIT="$SHA" scripts/fetch-sss.sh &&
        step 60 "the check of its files" scripts/sss-web-check.sh --source build/sss &&
        step 1800 "building its page" env SSS_DIR="$ROOT/build/sss" QBOOSTER_DEV_TARGET=emscripten scripts/dev.sh make TARGET=wasm web &&
        step 60 "the check of the page's files" scripts/sss-web-check.sh --site build/web &&
        step 300 "assembling the site" scripts/web-site.sh --out "$NEW" --commit "sss=$SHA" "$@" sss=build/web &&
        step 1800 "starting it in the page" env QBOOSTER_DEV_TARGET=emscripten scripts/dev.sh scripts/web-site-test.sh --sss site-published
}

export SSS_DIR=
if [ -n "$TEST" ]; then
    SHA=$PIN
    if attempt "$@"; then
        rm -rf "$NEW"
        say "The publishing of SSS works with $PIN, the commit of sss.ref. Nothing of it is published."
        exit 0
    fi
    say "**The publishing of SSS does not work**, with the commit of sss.ref: $failed."
    echo "::error title=The publishing of SSS does not work::$failed"
    exit 1
fi
for SHA in "${TRY[@]}"; do
    [ "$SHA" != "$PIN" ] || break
    if attempt "$@"; then
        rm -rf build/site && mv "$NEW" build/site || exit 1
        published "$SHA of master" " The tests ran with $PIN, the commit of sss.ref."
        exit 0
    fi
done
published "$PIN, the commit of sss.ref" ""
