#!/usr/bin/env bash
# Whether ci.yml's ios job runs (docs/adr/1307-*.md, addendum): always, except
# on a pull request from a branch other than train/* whose changes touch none
# of the paths below, which are what the ios job builds or runs on iOS alone
# (the rest of the runtime and the compiler are built with Apple's clang by
# sdl2-macos on every pull request).
#
# usage: scripts/ci-ios-paths.sh EVENT HEAD-REF [BASE HEAD]
#        scripts/ci-ios-paths.sh --match <FILE-LIST
#
#   EVENT     github.event_name; HEAD-REF github.head_ref (empty off pull requests)
#   BASE HEAD the pull request's change is "git diff BASE HEAD"; default HEAD^1
#             and HEAD, the two sides of the merge commit actions/checkout
#             checks out for a pull_request event
#   --match   print the paths of FILE-LIST (one per line) that affect iOS;
#             exit 0 if any does, 1 if none does
#
# Prints "ios=true" or "ios=false", and the reason, and appends the first to
# $GITHUB_OUTPUT when it is set. Anything it cannot decide (no merge commit, a
# failed diff) gives ios=true: the filter only ever skips on a clean "no".
set -uo pipefail

IOS_PATHS='^(runtime/backends/(sdl2|thread|headless)/|runtime/backends/http/qbrt_http_(mbedtls|trust_apple|strerror)\.c$|third_party/mbedtls/|tools/sss-http/|runtime/core/qbrt_(host|entry)\.c$|runtime/platform\.h$|runtime/tests/ios/|scripts/ios-[^/]*$|scripts/macos-ios-deps\.sh$|scripts/(sss-playthrough|sss-game|fetch-sss)\.sh$|conformance/sss-game/|sss\.ref$|tools/ios/|\.github/actions/sss/|\.github/workflows/ci\.yml$|Makefile$)'

match() { grep -E "$IOS_PATHS"; }

decide() { # VALUE REASON
    echo "ios=$1"
    echo "reason: $2"
    [ -z "${GITHUB_OUTPUT:-}" ] || echo "ios=$1" >>"$GITHUB_OUTPUT"
    exit 0
}

if [ "${1:-}" = --match ]; then
    [ $# -eq 1 ] || { echo "usage: $0 --match <FILE-LIST" >&2; exit 2; }
    match
    exit
fi
[ $# -eq 2 ] || [ $# -eq 4 ] || { echo "usage: $0 EVENT HEAD-REF [BASE HEAD]" >&2; exit 2; }
event=$1 ref=$2
[ "$event" = pull_request ] || decide true "event $event, not pull_request"
case $ref in train/*) decide true "train branch $ref" ;; esac
if [ $# -eq 4 ]; then
    base=$3 head=$4
else
    git rev-parse -q --verify HEAD^2 >/dev/null || decide true "HEAD is not a merge commit; cannot tell what the pull request changes"
    base=HEAD^1 head=HEAD
fi
# without renames, whose old path would not be listed
files=$(git diff --no-renames --name-only "$base" "$head") || decide true "git diff $base $head failed"
hits=$(printf '%s\n' "$files" | match)
if [ -n "$hits" ]; then
    decide true "iOS paths changed: $(printf '%s\n' "$hits" | head -n 5 | tr '\n' ' ')"
fi
decide false "no iOS path among the $(printf '%s\n' "$files" | grep -c .) changed files"
