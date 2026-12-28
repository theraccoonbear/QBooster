#!/usr/bin/env bash
# Put SSS at the commit to publish in the site that is already assembled and tested with the commit of
# sss.ref (docs/adr/1773-*.md). Run by the job site of .github/workflows/ci.yml, off pull requests.
#
# usage: scripts/sss-publish.sh SHA [WEB-SITE-ARGS...]
#   SHA             the commit of SSS (scripts/sss-published.sh)
#   WEB-SITE-ARGS   what scripts/web-site.sh got for the other apps, such as --pages DIR
#
# Builds SSS's page at SHA as .github/workflows/sss-web.yml does, assembles a second site with it
# (build/site-published) and runs scripts/web-site-test.sh --sss on that. When all of it passes, the second
# site takes the place of build/site. When anything fails, build/site stays as it is, and a warning and a
# line in $GITHUB_STEP_SUMMARY say which commit is published and why.
#
# A failure of SSS or of its build is therefore exit status 0. It is 2 for a wrong call or without
# build/site, and 1 when the new site cannot take the place of the old one.
#
# Environment: SSS_DB_URL, SSS_DB_KEY (docs/adr/1486-*.md), SSS_TOKEN (scripts/fetch-sss.sh).
set -uo pipefail

ROOT=$(cd "$(dirname "$0")/.." && pwd -P)
[ $# -ge 1 ] && [[ $1 =~ ^[0-9a-f]{40}$ ]] || { echo "usage: $0 SHA [WEB-SITE-ARGS...]" >&2; exit 2; }
SHA=$1
shift
cd "$ROOT" || exit 2
[ -f build/site/index.html ] || { echo "sss-publish: no build/site: run scripts/web-site.sh first" >&2; exit 2; }
PIN=$(grep -v '^#' sss.ref | tr -d '[:space:]')
NEW=$ROOT/build/site-published

say() {
    echo "sss-publish: $1"
    [ -z "${GITHUB_STEP_SUMMARY:-}" ] || printf '%s\n' "$1" >>"$GITHUB_STEP_SUMMARY"
}
if [ "$SHA" = "$PIN" ]; then
    say "SSS published: $PIN, the commit of sss.ref."
    exit 0
fi

step() { # SECONDS WHAT COMMAND...: the first that fails ends the attempt
    local limit=$1 what=$2
    shift 2
    echo "sss-publish: $what"
    timeout "$limit" "$@" </dev/null && return 0
    say "**SSS published: $PIN, the commit of sss.ref**, not $SHA of master: $what failed."
    echo "::warning title=SSS published from sss.ref::$SHA of SSS's master is not published: $what failed"
    exit 0
}
export SSS_DIR=
step 900 "fetching it" env SSS_COMMIT="$SHA" scripts/fetch-sss.sh
step 60 "the check of its files" scripts/sss-web-check.sh --source build/sss
step 1800 "building its page" env SSS_DIR="$ROOT/build/sss" QBOOSTER_DEV_TARGET=emscripten scripts/dev.sh make TARGET=wasm web
step 60 "the check of the page's files" scripts/sss-web-check.sh --site build/web
step 300 "assembling the site" scripts/web-site.sh --out "$NEW" --commit "sss=$SHA" "$@" sss=build/web
step 1800 "starting it in the page" env QBOOSTER_DEV_TARGET=emscripten scripts/dev.sh scripts/web-site-test.sh --sss site-published

rm -rf build/site && mv "$NEW" build/site || exit 1
say "SSS published: $SHA of master. The tests ran with $PIN, the commit of sss.ref."
