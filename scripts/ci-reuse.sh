#!/usr/bin/env bash
# Which jobs of ci.yml need not run, because a finished run has tested the same files
# (docs/adr/1802-*.md). Run by the job changes of .github/workflows/ci.yml, in its checkout.
#
# usage: scripts/ci-reuse.sh EVENT >>"$GITHUB_OUTPUT"
#        scripts/ci-reuse.sh --match <FILE-LIST
#   EVENT    github.event_name
#   --match  print the paths of FILE-LIST (one per line) that the Actions caches are made from; exit 0 if
#            there is one, 1 if not
#
# Prints:
#   mode=full|reuse|site
#   reuse=["JOB",...]   the jobs that need not run, each with its earlier success confirmed
#
# full, with an empty list: a pull request, a manual run, and everything below that is in doubt.
#
# reuse: a push to main, a merge commit whose files are those that the last ci run of the merged pull request
#   has tested. What counts is the git tree: that of HEAD against that of the commit the run had checked out,
#   GitHub's merge of the pull request into main, which the run names in referenced_workflows. The run must be
#   a finished and successful one of this repository, its gate must have passed, and every job must be there
#   and have succeeded or have been skipped. A skipped one (ios, by scripts/ci-ios-paths.sh) is left out of
#   the list, and so is sss-http then, whose artifact it needs. A push that changes what the Actions caches
#   are made from is a full run: pull requests can only use the caches that a run on main has written.
#
#   And the net under all this must hold: the last run on main with every job, mostly the daily one, must be
#   green and at most two days old. Else a push is a full run too, so a red one is only followed by full
#   runs until one of them is green, and a daily run that does not come is replaced by the next push.
#
#   In this mode the jobs web-ide and site build everything and leave out the checks that the run has passed;
#   they had to succeed there, or its gate would not have passed.
#
# site: the daily run, when a run on main has tested this commit with every job. Else it is a full run.
#
# Any answer of GitHub that is missing or cannot be read gives a full run, never an error. The reason goes to
# stderr and, off pull requests, to $GITHUB_STEP_SUMMARY.
#
# Environment: GITHUB_REPOSITORY, GITHUB_REF, GH_TOKEN (actions: read), GH (the gh command; the test's stub).
set -uo pipefail

CACHED='^tools/container/|\.ref$|^\.github/actions/|^scripts/(install-qb64pe|qb64pe-tests-(oracle|lib)|ios-sdl2|macos-sss|windows-sss)\.sh$'
# pins of what a job fetches anew each time (scripts/fetch-firefox.sh, scripts/fetch-qemu.sh). By name, so that a
# new pin counts as one that a cache is made from until it is listed here
UNCACHED='tools/firefox/firefox.ref
tools/vita/qemu.ref
tools/wiiu/qemu-ppc.ref'
cached() { grep -vxF "$UNCACHED" | grep -E "$CACHED"; }
if [ "${1:-}" = --match ]; then
    [ $# -eq 1 ] || { echo "usage: $0 --match <FILE-LIST" >&2; exit 2; }
    cached
    exit
fi
[ $# -eq 1 ] || { echo "usage: $0 EVENT" >&2; exit 2; }
GH=${GH:-gh}
WORKFLOW=.github/workflows/ci.yml
GATE='All checks pass'

decide() { # MODE REUSE REASON
    echo "mode=$1"
    echo "reuse=$2"
    echo "ci-reuse: $1: $3" >&2
    [ "$EVENT" = pull_request ] || [ -z "${GITHUB_STEP_SUMMARY:-}" ] || printf '%s\n' "$3" >>"$GITHUB_STEP_SUMMARY"
    exit 0
}
full() { decide full '[]' "Every job runs: $1."; }
ask() { # API-PATH: retried after 5 and 15 s
    local delay out
    for delay in 5 15 none; do
        out=$(timeout 60 "$GH" api "repos/$GITHUB_REPOSITORY/$1" </dev/null) && { printf '%s\n' "$out"; return 0; }
        [ "$delay" = none ] || sleep "$delay"
    done
    return 1
}

jobs_of() { # RUN-ID: [{job, result}, ...] of the last attempt; a job of a matrix is "JOB (...)", one of a called workflow "JOB / ..."
    ask "actions/runs/$1/jobs?filter=latest&per_page=100" |
        jq -ec 'select(.total_count == (.jobs | length)) | [.jobs[] | {job: (.name | sub(" [(/].*"; "")), result: .conclusion}]'
}

# Succeeds when the last run on main with every job is green and at most two days old, or says why not. A run
# that left out the tests has build-test skipped after a decision in changes, and says nothing. As in
# scripts/merge-pr.sh, a run that ended after the green one began counts too.
net() {
    local rows id began ended result old jobs link green=
    why="the runs of main cannot be read"
    rows=$(ask "actions/workflows/ci.yml/runs?branch=main&status=completed&per_page=100" | jq -r '[.workflow_runs[]
        | select(.event == "push" or .event == "schedule" or .event == "workflow_dispatch")] | sort_by(.created_at) | reverse[]
        | (.created_at | fromdate) as $began | [.id, $began, (.updated_at | fromdate), .conclusion, now - $began > 2 * 24 * 3600] | @tsv') || return 1
    while IFS=$'\t' read -r id began ended result old; do
        [ -n "$id" ] || continue
        if [ -n "$green" ]; then [ "$ended" -gt "$green" ] || continue
        elif [ "$old" != false ]; then break; fi
        link="[$id](https://github.com/$GITHUB_REPOSITORY/actions/runs/$id)"
        why="the jobs of run $link cannot be read"
        jobs=$(jobs_of "$id") || return 1
        case $(jq -r --arg gate "$GATE" --arg run "$result" '
            def every($names): map(select(.job as $job | $names | index($job)) | .result) | length > 0 and all(. == "success");
            if every(["changes"]) and any(.job == "build-test" and .result == "skipped") then "part"
            elif $run == "success" and every([$gate]) and every(["build-test"]) and every($ARGS.positional) then "green"
            else "red" end' --args "${tests[@]}" <<<"$jobs") in
        part) ;;
        green) green=$began ;;
        *) why="the last complete run of main, $link, is not green"; return 1 ;;
        esac
    done <<<"$rows"
    why="main has had no complete run for two days"
    [ -n "$green" ]
}

# Sets passed to the jobs that the run has passed, as a JSON list, or fails and says why not.
judge() { # RUN (JSON)
    local commit there jobs
    why="its last run cannot be read"
    id=$(jq -er '.id | numbers' <<<"$1") || return 1
    link="[$id](https://github.com/$GITHUB_REPOSITORY/actions/runs/$id)"
    why="run $link cannot be read"
    why=$(jq -er --arg repo "$GITHUB_REPOSITORY" --arg workflow "$WORKFLOW" --arg run "run $link" '
        if .status != "completed" then "\($run) is not finished"
        elif .conclusion != "success" then "\($run) ended with \(.conclusion)"
        elif .path != $workflow then "\($run) is one of \(.path)"
        elif .head_repository.full_name != $repo then "\($run) is from \(.head_repository.full_name)"
        else "" end' <<<"$1") || { why="run $link cannot be read"; return 1; }
    [ -z "$why" ] || return 1

    why="run $link does not say which commit it tested"
    commit=$(jq -er --arg called "$GITHUB_REPOSITORY/.github/workflows/sss-web.yml@" '
        if .event == "pull_request"
        then [.referenced_workflows[] | select((.path | startswith($called)) and (.ref | test("^refs/pull/[0-9]+/merge$"))) | .sha] | unique | select(length == 1)[0]
        else .head_sha end | select(test("^[0-9a-f]{40}$"))' <<<"$1") || return 1
    why="the commit $commit that run $link tested cannot be read"
    there=$(ask "git/commits/$commit" | jq -er .tree.sha) || return 1
    why="run $link tested other files (tree $there, not $tree)"
    [ "$there" = "$tree" ] || return 1

    why="the jobs of run $link cannot be read"
    jobs=$(jobs_of "$id") || return 1
    why=$(jq -r --arg gate "$GATE" '. as $jobs
        | (map(select(.result != "success" and .result != "skipped") | "\(.job) (\(.result))")
        + ($ARGS.positional | map(select(. as $job | $jobs | all(.job != $job)) | "\(.) (missing)"))
        + (if any(.job == $gate and .result == "success") then [] else ["no \($gate)"] end))
        | unique | join(", ")' --args "${tests[@]}" <<<"$jobs") || { why="the jobs of run $link cannot be read"; return 1; }
    [ -z "$why" ] || { why="run $link has not passed every job: $why"; return 1; }
    passed=$(jq -c '. as $jobs | $ARGS.positional
        | map(select(. as $job | $jobs | all(.job != $job or .result == "success")))
        | if any(. == "ios") and any(. == "http-macos") and any(. == "http-windows") then . else . - ["sss-http"] end' \
        --args "${tests[@]}" <<<"$jobs") || { why="the jobs of run $link cannot be read"; return 1; }
}

EVENT=$1
case $EVENT in push | schedule) ;; *) full "event $EVENT" ;; esac
[ "${GITHUB_REF:-}" = refs/heads/main ] || full "${GITHUB_REF:-no branch} is not main"
# the jobs that have the condition
mapfile -t tests < <(sed -n "s/^    if: .*!contains(fromJSON(needs\.changes\.outputs\.reuse), '\([a-z0-9-]*\)').*/\1/p" "$WORKFLOW")
[ ${#tests[@]} -gt 0 ] || full "$WORKFLOW names no job that could be left out"
tree=$(git rev-parse -q --verify 'HEAD^{tree}') && head=$(git rev-parse -q --verify HEAD) || full "HEAD cannot be read"

if [ "$EVENT" = schedule ]; then
    runs=$(ask "actions/workflows/ci.yml/runs?branch=main&head_sha=$head&status=success&per_page=20" |
        jq -c '.workflow_runs[] | select(.event == "push" or .event == "schedule" or .event == "workflow_dispatch")') || full "the runs of $head cannot be read"
    while IFS= read -r run; do
        [ -n "$run" ] && judge "$run" && [ "$(jq length <<<"$passed")" -eq ${#tests[@]} ] || continue
        decide site "$passed" "Only the site's jobs run: run $link has tested this commit with every job."
    done <<<"$runs"
    full "no run on main has tested $head with every job"
fi

merged=$(git rev-parse -q --verify 'HEAD^2') || full "HEAD is no merge commit"
# without renames, whose old path would not be listed
files=$(git diff --no-renames --name-only HEAD^1 HEAD) || full "git diff failed"
hits=$(cached <<<"$files" | head -n 5 | paste -s -d ' ' -)
[ -z "$hits" ] || full "the caches for pull requests have to be made again: $hits"
run=$(ask "actions/workflows/ci.yml/runs?event=pull_request&head_sha=$merged&per_page=1" | jq -ce '.workflow_runs[0] | objects') ||
    full "no ci run of a pull request with the head $merged could be read"
judge "$run" || full "$why"
net || full "$why"
again=$(jq -r '$ARGS.positional - . | join(", ")' --args "${tests[@]}" <<<"$passed")
decide reuse "$passed" "The tests are not repeated: run $link has passed them with the same files (tree $tree). Besides the site's jobs this run has: ${again:-no other}."
