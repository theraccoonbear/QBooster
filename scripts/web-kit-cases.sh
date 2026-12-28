#!/usr/bin/env bash
# Which conformance cases the workflow web-llvm compares between our own compiler and the native one with
# scripts/web-kit-test.sh --compiler own (docs/adr/1728-*.md): all of them when the change can make a
# difference to the comparison, else the sample in scripts/web-kit-sample.txt.
#
# usage: scripts/web-kit-cases.sh EVENT
#        scripts/web-kit-cases.sh --match <FILE-LIST
#
#   EVENT    github.event_name. A run started by hand (workflow_dispatch) takes all cases. For the others the
#            change is "git diff HEAD^1 HEAD", the two sides of a merge: on a pull request actions/checkout
#            checks out its merge into the base branch, and main gets nothing but merges. The checkout needs
#            fetch-depth 2
#   --match  print the paths of FILE-LIST (one per line) for which all cases are taken; exit 0 if there is one
#
# Those paths are the inputs of the compiler's build (INPUTS in scripts/web-llvm.sh), its pin, the kit and its
# checks, what runs the compiler under node, and the page's Builder, which has the second compile.
#
# Prints "option=--cases all" or "option=--cases sample", and the reason; the first goes to $GITHUB_OUTPUT and
# both to $GITHUB_STEP_SUMMARY when they are set. What it cannot decide gives all.
set -uo pipefail

SCRIPTS=$(cd "$(dirname "$0")" && pwd -P)
PATHS='^(tools/web-llvm/manifest\.id|scripts/web-kit[^/]*|scripts/web-llvm-node\.mjs|tools/web-run/build\.mjs)$'

inputs() { sed -n '/^INPUTS=(/,/)$/p' "$SCRIPTS/web-llvm.sh" | sed 's/^INPUTS=//' | tr -d '()' | tr -s ' ' '\n' | grep .; }
match() { # stdin: paths
    local inputs
    inputs=$(inputs) || { echo "web-kit-cases: no INPUTS in scripts/web-llvm.sh" >&2; return 2; }
    inputs=${inputs//./\\.}
    grep -E -e "$PATHS" -e "^(${inputs//$'\n'/|})$"
}
decide() { # all|sample REASON
    echo "option=--cases $1"
    echo "reason: $2"
    [ -z "${GITHUB_OUTPUT:-}" ] || echo "option=--cases $1" >>"$GITHUB_OUTPUT"
    [ -z "${GITHUB_STEP_SUMMARY:-}" ] || echo "Our own compiler against the native one: conformance cases compared: **$1** ($2)." >>"$GITHUB_STEP_SUMMARY"
    exit 0
}

[ $# -eq 1 ] || { echo "usage: $0 EVENT | --match <FILE-LIST" >&2; exit 2; }
if [ "$1" = --match ]; then
    match
    exit
fi
[ "$1" != workflow_dispatch ] || decide all "started by hand"
git rev-parse -q --verify HEAD^2 >/dev/null || decide all "HEAD is not a merge, so what changed is not known"
files=$(git diff --name-only HEAD^1 HEAD) || decide all "git diff failed"
hits=$(match <<<"$files")
case $? in
0) decide all "changed: $(head -n 5 <<<"$hits" | paste -sd ' ')" ;;
1) decide sample "none of the $(grep -c . <<<"$files") changed files can make a difference to the comparison" ;;
*) decide all "the inputs of the compiler are not known" ;;
esac
