#!/usr/bin/env bash
# Merge a pull request safely, and do nothing else.
#
# Usage: scripts/merge-pr.sh [--local] [--fixes-red RUN_ID] N
#   N            pull request number (positive integer)
#   --local      also verify the head on this machine (step 5); by default the
#                checks of the exact, up-to-date head decide (docs/adr/1802-*.md)
#   --fixes-red RUN_ID
#                the one way past the red-main stop (step 2b), for the PR that
#                fixes main: RUN_ID must be main's current red run and the PR
#                body must contain "Fixes main red run RUN_ID"
#
# Steps, stopping at the first failure with a non-zero exit:
#   1. one argument N, a positive integer
#   2. the PR is OPEN, not a draft, based on main, and not CONFLICTING
#   2b. main must be green (CLAUDE.md, CI triage): main's latest completed ci
#      run that was not cancelled or skipped (the newest 20 are walked; none
#      judgeable refuses) and any run in progress are read, and a job that concluded failure,
#      timed_out or startup_failure refuses the merge, printing the run URL
#      and the job names (cancelled and skipped jobs do not count). Push,
#      daily and manual runs count, but a daily run without the tests
#      (docs/adr/1802-*.md) says nothing. A red daily or manual run also counts
#      behind a green newer one that began before the red one ended. Checked
#      again right before step 6. Unreadable runs refuse too.
#   3. fetch origin main and refs/pull/N/head; the branch is behind main when
#      "git merge-base --is-ancestor origin/main HEAD" fails (git ancestry,
#      not mergeStateStatus, which reads UNSTABLE instead of BEHIND while any
#      check fails). If behind: gh pr update-branch (merge
#      commit), then wait for the new head and recompute
#   4. wait for the required checks to register on the head (every 15s, 20
#      tries, then fail; MERGE_PR_REGISTER_SECS/_TRIES override), then wait
#      for them to pass (timeout 1800); then wait for every check on the
#      head (gh pr checks --watch, timeout 1800, MERGE_PR_ALL_CHECKS_SECS
#      overrides): any check that failed, was cancelled or is still pending
#      blocks the merge, and its name is printed
#   4b. the head must have a complete ci run (docs/adr/1802-*.md, addendum for #868):
#      its newest ci run is finished and green, it tested the head against main and not against
#      an earlier base of the pull request, the gate "All checks pass" succeeded,
#      and every job of the head's ci.yml is there and succeeded. A skipped job counts
#      only when the run explains it: ios (the gate has checked its path filter),
#      pages-comment (no test), and first and second of web-llvm when its look and
#      check passed (the compiler was in the cache). Any other skipped, missing or
#      unknown job blocks the merge and is named. A run that leaves out tests names
#      its gate otherwise, so it never counts as complete. The checks of older ci runs of the
#      same head do not count, whatever their result: a pull request that is marked ready after
#      a short run has them (docs/adr/1870-*.md)
#   5. with --local: verify that exact head SHA in a throwaway worktree under build/merge-pr/N:
#      make (any "warning:" fails), make test, make rt-test, each under
#      timeout 900 with stdin from /dev/null; the worktree is always removed
#   5b. fetch again: if main moved meanwhile, go back to step 3 (at most 3
#      updates in all, then fail)
#   6. gh pr merge --merge --match-head-commit SHA: a push after verification
#      makes the merge fail instead of merging unverified code
#   7. confirm the PR state and print the merge commit
#   8. tidy locally: fast-forward a clean main checkout; remove a clean local
#      worktree holding the PR branch, then git branch -d (safe form) it
#
# Guarantees: never force-pushes, never pushes, never rewrites history, never
# changes repository settings; never passes --admin, --auto, --squash, --rebase
# or --delete-branch; never touches remote branches. Needs only git, gh and
# coreutils, and make with --local.
set -eu

usage() {
    echo "usage: scripts/merge-pr.sh [--local] [--fixes-red RUN_ID] N" >&2
    exit 2
}
die() {
    echo "merge-pr: $*" >&2
    exit 1
}

local_check=0
n=
fixes_red=
while [ $# -gt 0 ]; do
    case $1 in
        --local) local_check=1 ;;
        --fixes-red)
            [ $# -ge 2 ] || usage
            fixes_red=$2
            shift
            case $fixes_red in *[!0-9]* | 0* | "") usage ;; esac
            ;;
        -*) usage ;;
        *) [ -z "$n" ] || usage; n=$1 ;;
    esac
    shift
done
[ -n "$n" ] || usage
case $n in
    *[!0-9]* | 0*) usage ;;
esac

root=$(git rev-parse --show-toplevel)
git_() { git -C "$root" "$@"; }
field() { # JSON-FIELD: print a top-level string/bool field of $info
    printf '%s' "$info" | sed -n "s/.*\"$1\":\"\{0,1\}\([^\",}]*\)\"\{0,1\}.*/\1/p" | head -n 1
}
view() {
    timeout 60 gh pr view "$n" --json "$1" </dev/null
}
read_info() {
    info=$(view state,isDraft,baseRefName,headRefName,headRefOid,mergeable,mergeStateStatus) ||
        die "cannot read PR #$n"
}

read_info
[ "$(field state)" = OPEN ] || die "PR #$n is not open (state $(field state))"
[ "$(field isDraft)" = false ] || die "PR #$n is a draft"
[ "$(field baseRefName)" = main ] || die "PR #$n is based on $(field baseRefName), not main"
[ "$(field mergeable)" != CONFLICTING ] || die "PR #$n has merge conflicts"
branch=$(field headRefName)

# Main must be green (CLAUDE.md, CI triage). A job of main's latest judgeable
# completed ci run, or of one still running, that concluded failure, timed_out
# or startup_failure makes main red; cancelled and skipped jobs do not (the
# Pages job cancels itself, #407). A run with no jobs that itself failed is red
# too. A cancelled run says nothing about main, and neither does a daily run
# for the site alone, whose build-test is skipped; so the newest completed runs
# are walked (window of 20) past them to the first that can be judged; none in
# the window refuses. When that one is green, a daily or manual run behind it
# still counts if it ended after the green one began: nobody knew its result
# then, and it can have found what the green one did not run again
# (docs/adr/1802-*.md). Fails closed: if the runs cannot be read, the merge is
# refused.
red_id=
red_url=
red_jobs=
runs_window=20
runs_of() { # STATUS: tab-separated id, url, event, times of creation and last change, conclusion of main's newest runs
    # a pull request from a fork's branch main has that branch name too
    timeout 60 gh run list --branch main --workflow ci.yml --status "$1" --limit "$runs_window" \
        --json databaseId,url,event,createdAt,updatedAt,conclusion --jq '.[] | select(.event == "push" or .event == "schedule" or .event == "workflow_dispatch")
            | [.databaseId, .url, .event, .createdAt, .updatedAt, .conclusion] | @tsv' </dev/null
}
judge_run() { # ID CONCLUSION URL EVENT: sets red_* and returns 0 when the run is red, 2 when it says nothing about main
    jobs=$(timeout 60 gh run view "$1" --json jobs --jq '.jobs[] | [.name, .conclusion] | @tsv' </dev/null) ||
        die "cannot read the jobs of main's run $1; refusing to merge"
    # left out on purpose, not because the job that decides it failed
    if [ "$4" = schedule ] && grep -qx "changes$(printf '\t')success" <<<"$jobs" && grep -qx "build-test$(printf '\t')skipped" <<<"$jobs"; then return 2; fi
    jobs=$(awk -F '\t' '$2 == "failure" || $2 == "timed_out" || $2 == "startup_failure" { print $1 " (" $2 ")" }' <<<"$jobs")
    if [ -z "$jobs" ]; then
        case $2 in failure | timed_out | startup_failure) jobs="  (run $2)" ;; esac
    fi
    [ -n "$jobs" ] || return 1
    red_id=$1
    red_url=$3
    red_jobs=$jobs
}
find_red() { # sets red_id, red_url, red_jobs; returns 0 when main is red
    red_id=
    rows=$(runs_of completed) || die "cannot read main's completed ci runs; refusing to merge"
    green= # when the newest judgeable run began
    while IFS=$'\t' read -r id url event began ended concl; do
        [ -n "$id" ] || continue
        case $concl in cancelled | skipped) continue ;; esac
        if [ -n "$green" ]; then
            [ "$event" != push ] && [[ $ended > $green ]] || continue
        fi
        verdict=0
        judge_run "$id" "$concl" "$url" "$event" || verdict=$?
        [ "$verdict" -ne 0 ] || return 0
        [ "$verdict" -eq 2 ] || green=${green:-$began}
    done <<<"$rows"
    [ -n "$green" ] || die "main has no judgeable completed ci run in its newest $runs_window (all cancelled or none); refusing to merge"
    rows=$(runs_of in_progress) || die "cannot read main's in_progress ci runs; refusing to merge"
    while IFS=$'\t' read -r id url event began ended concl; do
        [ -n "$id" ] || continue
        if judge_run "$id" "$concl" "$url" "$event"; then return 0; fi
    done <<<"$rows"
    return 1
}
check_main_green() {
    find_red || return 0
    if [ -n "$fixes_red" ] && [ "$fixes_red" = "$red_id" ]; then
        body=$(timeout 60 gh pr view "$n" --json body --jq .body </dev/null) || die "cannot read the body of PR #$n"
        if printf '%s\n' "$body" | grep -qF "Fixes main red run $red_id"; then
            echo "merge-pr: *** RED-MAIN EXCEPTION: merging #$n because it declares 'Fixes main red run $red_id' and main's red run is $red_id ***"
            return 0
        fi
        echo "merge-pr: --fixes-red $fixes_red given, but PR #$n has no line containing 'Fixes main red run $red_id'" >&2
    elif [ -n "$fixes_red" ]; then
        echo "merge-pr: --fixes-red $fixes_red given, but main's current red run is $red_id" >&2
    fi
    {
        echo "merge-pr: main is red: merging stops until main is green; see CLAUDE.md CI triage"
        echo "merge-pr: run $red_url"
        echo "merge-pr: failed jobs:"
        printf '%s\n' "$red_jobs" | sed 's/^/  /'
    } >&2
    exit 1
}
check_main_green

max_updates=3
updates=0
sha=
fetch_head() { # fetch origin main and the PR head; set sha to the PR head
    git_ fetch origin main </dev/null >/dev/null 2>&1 || die "cannot fetch origin main"
    git_ fetch origin "refs/pull/$n/head" </dev/null >/dev/null 2>&1 || die "cannot fetch refs/pull/$n/head"
    sha=$(git_ rev-parse FETCH_HEAD)
}
is_behind() { ! git_ merge-base --is-ancestor origin/main "$sha"; }
update_branch() {
    [ "$updates" -lt "$max_updates" ] || die "branch still behind main after $max_updates updates"
    updates=$((updates + 1))
    echo "merge-pr: branch is behind main; updating with a merge commit (update $updates of $max_updates)"
    old=$sha
    timeout 120 gh pr update-branch "$n" </dev/null || die "update-branch failed"
    i=0
    while [ "$i" -lt 30 ]; do
        fetch_head
        [ "$sha" != "$old" ] && break
        i=$((i + 1))
        sleep 2
    done
    [ "$sha" != "$old" ] || die "head did not change after update-branch"
}

reg_tries=${MERGE_PR_REGISTER_TRIES:-20}
reg_secs=${MERGE_PR_REGISTER_SECS:-15}
wait_registered() { # a fresh head has no checks until GitHub registers them
    i=0
    while :; do
        out=$(timeout 60 gh pr checks "$n" --required </dev/null 2>&1 || true)
        case $out in *"checks reported"*) ;; *) return 0 ;; esac
        i=$((i + 1))
        [ "$i" -lt "$reg_tries" ] || die "no required checks registered on the head after $reg_tries tries of ${reg_secs}s"
        echo "merge-pr: no checks reported yet; waiting ${reg_secs}s ($i of $reg_tries)"
        sleep "$reg_secs"
    done
}

all_secs=${MERGE_PR_ALL_CHECKS_SECS:-1800}
GATE='All checks pass'
read_ci_runs() { # sets ci_run, state and concl to the head's newest ci run, and older to the ids of those before it
    rows=$(timeout 60 gh run list --workflow ci.yml --commit "$sha" --event pull_request --limit 20 \
        --json databaseId,status,conclusion --jq '.[] | [.databaseId, .status, .conclusion] | @tsv' </dev/null) ||
        die "cannot read the ci runs of the head $sha"
    [ -n "$rows" ] || die "the head $sha has no ci run"
    IFS=$'\t' read -r ci_run state concl <<<"$rows"
    older=" $(tail -n +2 <<<"$rows" | cut -f 1 | tr '\n' ' ')"
}
without_older() { # stdin: gh pr checks; leaves out the checks of the older ci runs, by the run in their link
    awk -F '\t' -v older="$older" '
        { run = $4 }
        sub(/.*\/runs\//, "", run) { sub(/\/.*/, "", run); if (index(older, " " run " ")) next }
        { print }'
}
# The newest ci run tested the head merged into main, and not into another base that the pull request had
# before. Its commit is GitHub's merge of the two, which the run names as in scripts/ci-reuse.sh.
tested_against_main() {
    again='closing and reopening the pull request starts a new run'
    commit=$(timeout 60 gh api "repos/{owner}/{repo}/actions/runs/$ci_run" \
        --jq "[.referenced_workflows[] | select(.ref == \"refs/pull/$n/merge\") | .sha] | unique | select(length == 1)[0]" </dev/null) && [ -n "$commit" ] ||
        die "ci run $ci_run does not say which commit it tested ($again)"
    parents=$(timeout 60 gh api "repos/{owner}/{repo}/git/commits/$commit" --jq '[.parents[].sha] | join(" ")' </dev/null) ||
        die "cannot read the commit $commit that ci run $ci_run tested ($again)"
    [ "${parents#* }" = "$sha" ] || die "ci run $ci_run tested another commit than the head $sha"
    # main can have moved between the fetch of the head and the start of the run
    git_ fetch origin main </dev/null >/dev/null 2>&1 || die "cannot fetch origin main"
    git_ merge-base --is-ancestor "${parents% *}" origin/main 2>/dev/null ||
        die "ci run $ci_run tested the pull request against ${parents% *}, which is not on main: it needs a run against main ($again)"
}
complete_run() { # the head's newest ci run has every job
    [ "$state $concl" = "completed success" ] || die "the head's newest ci run $ci_run is not finished and green ($state $concl)"
    tested_against_main
    jobs=$(timeout 60 gh run view "$ci_run" --json jobs --jq '.jobs[] | [.name, .conclusion] | @tsv' </dev/null) ||
        die "cannot read the jobs of the head's ci run $ci_run"
    wanted=$(git_ show "$sha:.github/workflows/ci.yml" | sed -n '/^jobs:/,$s/^  \([A-Za-z0-9_-]*\):.*/\1/p')
    [ -n "$wanted" ] || die "cannot read the jobs of ci.yml at $sha"
    # a job of a matrix is "JOB (...)", one of a called workflow "JOB / ..."
    bad=$(awk -F '\t' -v gate="$GATE" '
        NR == FNR { want[$1]; next }
        { job = $1; sub(/ [(\/].*/, "", job); there[job] }
        $1 == gate && $2 == "success" { passed = 1 }
        $2 != "success" && !($2 == "skipped" && (job == "ios" || job == "pages-comment")) {
            print "  " $1 " (" ($2 == "" ? "unknown" : $2) ")" }
        END {
            for (job in want) if (job != "gate" && !(job in there)) print "  " job " (missing)"
            if (!passed) print "  " gate " (did not succeed in this run)"
        }' <(printf '%s\n' "$wanted") <(printf '%s\n' "$jobs"))
    if [ -n "$bad" ]; then
        printf 'merge-pr: jobs that ci run %s has not passed:\n%s\n' "$ci_run" "$bad" >&2
        die "the head $sha has no complete ci run"
    fi
}
# skipped checks outside the ci run, but for web-llvm's with a cached compiler
unexplained_skips() {
    printf '%s\n' "$out" | awk -F '\t' -v ci="$ci_run" '
        { run = $4; sub(/.*\/runs\//, "", run); sub(/\/.*/, "", run) }
        $2 == "pass" { job = $1; sub(/ \(.*/, "", job); passed[run, job] }
        $2 == "skipping" && run != ci { n++; name[n] = $1; of[n] = run }
        END { for (i = 1; i <= n; i++)
            if (!((name[i] == "first" || name[i] == "second") && (of[i], "look") in passed && (of[i], "check") in passed))
                print "  " name[i] " (skipped)" }'
}
wait_all_checks() { # every check on the head, required or not, must pass
    echo "merge-pr: waiting for all checks"
    timeout "$all_secs" gh pr checks "$n" --watch </dev/null >/dev/null 2>&1 || true
    read_ci_runs
    out=$( (timeout 60 gh pr checks "$n" </dev/null 2>&1 || true) | without_older)
    printf '%s\n' "$out"
    bad=$(printf '%s\n' "$out" | awk -F '\t' 'NF >= 2 && $2 != "pass" && $2 != "skipping" { print "  " $1 " (" $2 ")" }')
    if [ -n "$bad" ] || ! printf '%s\n' "$out" | grep -q "$(printf '\tpass\t')"; then
        [ -z "$bad" ] || printf 'merge-pr: checks not passing:\n%s\n' "$bad" >&2
        die "not every check passed"
    fi
    complete_run
    bad=$(unexplained_skips)
    if [ -n "$bad" ]; then
        printf 'merge-pr: skipped checks that nothing explains:\n%s\n' "$bad" >&2
        die "not every check passed"
    fi
}

wt=
cleanup() {
    if [ -n "$wt" ] && [ -d "$wt" ]; then
        git_ worktree remove --force "$wt" >/dev/null 2>&1 || true
    fi
}
trap cleanup EXIT

verify_local() {
    wt="$root/build/merge-pr/$n"
    mkdir -p "$root/build/merge-pr"
    [ ! -e "$wt" ] || die "$wt already exists"
    git_ worktree add --detach "$wt" "$sha" </dev/null >/dev/null 2>&1 || die "cannot create worktree $wt"
    log=$(mktemp)
    trap 'rm -f "$log"; cleanup' EXIT
    echo "merge-pr: make"
    (timeout 900 make -C "$wt" </dev/null >"$log" 2>&1) || { tail -n 30 "$log"; die "make failed"; }
    if grep -n "warning:" "$log" | head -n 20 | grep .; then die "make printed warnings"; fi
    for t in test rt-test; do
        echo "merge-pr: make $t"
        (timeout 900 make -C "$wt" "$t" </dev/null >"$log" 2>&1) || { tail -n 30 "$log"; die "make $t failed"; }
        tail -n 3 "$log"
    done
    cleanup
    wt=
}

# Bring the head up to date, check it, and re-check just before merging: if
# main moved while waiting, update again (bounded by max_updates).
while :; do
    fetch_head
    if is_behind; then update_branch; fi
    echo "merge-pr: PR #$n head $sha"

    wait_registered
    echo "merge-pr: waiting for required checks"
    timeout 1800 gh pr checks "$n" --required --watch </dev/null || die "required checks did not pass"
    wait_all_checks

    if [ "$local_check" -eq 1 ]; then verify_local; fi

    checked=$sha
    fetch_head
    [ "$sha" = "$checked" ] || die "head changed from $checked to $sha during verification"
    is_behind || break
    echo "merge-pr: main moved while waiting; updating again"
done

check_main_green
echo "merge-pr: merging #$n at $sha"
timeout 120 gh pr merge "$n" --merge --match-head-commit "$sha" </dev/null || die "merge failed"

res=$(view state,mergeCommit) || die "cannot confirm merge"
info=$res
[ "$(field state)" = MERGED ] || die "PR #$n is not MERGED after merge (state $(field state))"
echo "merge-pr: merged; merge commit $(printf '%s' "$res" | sed -n 's/.*"oid":"\([^"]*\)".*/\1/p' | head -n 1)"

# Tidy up locally; failures here are warnings only.
main_wt=$(git_ worktree list --porcelain | sed -n '1s/^worktree //p')
if [ "$(git -C "$main_wt" symbolic-ref --short -q HEAD || true)" = main ] &&
    [ -z "$(git -C "$main_wt" status --porcelain --untracked-files=no)" ]; then
    timeout 120 git -C "$main_wt" pull --ff-only </dev/null || echo "merge-pr: warning: could not fast-forward main" >&2
fi
holder=$(git_ worktree list --porcelain | awk -v b="refs/heads/$branch" '
    $1 == "worktree" { p = substr($0, 10) }
    $1 == "branch" && $2 == b { print p; exit }')
if [ -n "$holder" ] && [ "$holder" != "$main_wt" ]; then
    if [ -z "$(git -C "$holder" status --porcelain --untracked-files=no)" ]; then
        git -C "$main_wt" worktree remove "$holder" || echo "merge-pr: warning: could not remove worktree $holder" >&2
    else
        echo "merge-pr: worktree $holder is not clean; left in place" >&2
    fi
fi
if git -C "$main_wt" show-ref --verify --quiet "refs/heads/$branch"; then
    git -C "$main_wt" branch -d "$branch" || echo "merge-pr: warning: could not delete local branch $branch" >&2
fi
echo "merge-pr: done"
exit 0
