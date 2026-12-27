#!/usr/bin/env bash
# Checks for the reusable workflow .github/workflows/sss-web.yml (docs/adr/1518-*.md).
#
# usage: scripts/sss-web-check.sh --source DIR   an SSS checkout that can be built for the browser
#        scripts/sss-web-check.sh --site DIR     a built page (the contents of build/web)
#
# --source needs DIR/sss.bas and the directories DIR/src and DIR/assets. --site needs index.html,
# page.js, config.js, jspi/sss.wasm, asyncify/sss.wasm, sss.data and sizes.txt directly under DIR,
# and a config.js naming the program `sss`. Nothing is written; the first problem found is
# printed on standard error and the exit status is 1 (2 for a usage error).
set -uo pipefail

die() { echo "sss-web-check: $*" >&2; exit 1; }

[ $# -eq 2 ] || { echo "usage: $0 --source DIR | --site DIR" >&2; exit 2; }
DIR=$2
[ -d "$DIR" ] || die "no directory $DIR"

case "$1" in
--source)
    [ -f "$DIR/sss.bas" ] || die "no sss.bas in $DIR: not a Super-Spaceguy-Shooter checkout, or the wrong commit"
    [ -d "$DIR/src" ] || die "no src/ in $DIR"
    [ -d "$DIR/assets" ] || die "no assets/ in $DIR"
    ;;
--site)
    for f in index.html page.js config.js jspi/sss.wasm asyncify/sss.wasm sss.data sizes.txt; do
        [ -s "$DIR/$f" ] || die "$DIR/$f is missing or empty"
    done
    grep -q '"name": "sss"' "$DIR/config.js" || die "$DIR/config.js does not name the program sss"
    ;;
*)
    echo "usage: $0 --source DIR | --site DIR" >&2
    exit 2
    ;;
esac
echo "sss-web-check: $1 $DIR ok"
