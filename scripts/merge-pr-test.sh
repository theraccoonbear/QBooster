#!/usr/bin/env bash
# Tests of scripts/merge-pr.sh with a stand-in gh on PATH: argument validation
# and the precondition checks that stop before any check-wait, local build or
# merge, the behind-main decision (git ancestry, in a scratch repo), and that
# any check that is not passing blocks the merge, and the red-main stop. The
# stand-in refuses every gh call other than "pr view", "run list", "run view"
# and, when a test sets them up, "pr checks" and "pr merge". Main's runs come
# from $T/done[.N] (completed runs; N is the call number) and $T/prog, one
# "id<TAB>conclusion<TAB>url[<TAB>event<TAB>began<TAB>ended]" row each (a push of
# 2026-01-01 without the last three), and their jobs from $T/jobs.ID. With
# $T/raw.json the script's own --jq filter picks the rows from it. The ci run
# of the pull request's head is $T/head, "id<TAB>status<TAB>conclusion", with
# older ones below it; $T/head.any is what gh lists without --event. The run
# tested $T/commit, a merge of $T/parents: "BASE HEAD", main and the head
# without that file.
set -uo pipefail

ROOT=$(cd "$(dirname "$0")/.." && pwd -P)
SCRIPT="$ROOT/scripts/merge-pr.sh"
T=$(mktemp -d)
trap 'rm -rf "$T"' EXIT
mkdir -p "$T/bin"
cat >"$T/bin/gh" <<'STUB'
#!/bin/sh
echo "$*" >>"$STUB_LOG"
if [ "$1 $2" = "pr view" ]; then
    case "$*" in
        *--jq*) cat "$STUB_BODY"; exit 0 ;;
    esac
    cat "$STUB_JSON"
    exit 0
fi
if [ "$1 $2" = "run list" ]; then
    case "$*" in
        *--commit*"--event pull_request"*) cat "$STUB_DIR/head"; exit 0 ;;
        *--commit*) cat "$STUB_DIR/head.any"; exit 0 ;;
        *"--status completed"*)
            c=$(cat "$STUB_DIR/calls" 2>/dev/null || echo 0)
            c=$((c + 1))
            echo "$c" >"$STUB_DIR/calls"
            rows=$STUB_DIR/done
            [ ! -f "$rows.$c" ] || rows=$rows.$c
            if [ -f "$STUB_DIR/raw.json" ]; then
                while [ "$1" != --jq ]; do shift; done
                exec jq -r "$2" "$STUB_DIR/raw.json"
            fi ;;
        *) rows=$STUB_DIR/prog ;;
    esac
    awk -F '\t' -v OFS='\t' '{ if (NF < 6) { $4 = "push"; $5 = $6 = "2026-01-01T00:00:00Z" } print $1, $3, $4, $5, $6, $2 }' "$rows"
    exit 0
fi
if [ "$1" = api ]; then
    case $2 in
    */actions/runs/*)
        case "$*" in *'"refs/pull/7/merge"'*) cat "$STUB_DIR/commit" ;; esac
        exit 0 ;;
    */git/commits/*)
        [ ! -f "$STUB_DIR/gone" ] || exit 1
        [ ! -f "$STUB_DIR/later" ] || git -C "$STUB_DIR/origin.git" update-ref refs/heads/main "$(cat "$STUB_DIR/later")"
        if [ -f "$STUB_DIR/parents" ]; then exec cat "$STUB_DIR/parents"; fi
        echo "$(git -C "$STUB_DIR/origin.git" rev-parse main) $(git -C "$STUB_DIR/origin.git" rev-parse refs/pull/7/head)"
        exit 0 ;;
    esac
fi
if [ "$1 $2" = "run view" ]; then
    cat "$STUB_DIR/jobs.$3"
    exit 0
fi
if [ "$1 $2" = "pr merge" ] && [ -n "${STUB_MERGE_OK:-}" ]; then
    printf '{"state":"MERGED","mergeCommit":{"oid":"deadbeef"}}\n' >"$STUB_JSON"
    exit 0
fi
if [ "$1 $2" = "pr checks" ] && [ -n "${STUB_ALL_CHECKS:-}" ]; then
    case "$*" in
        *--required*) printf 'build-test\tpass\t1m\turl\t\n'; exit 0 ;;
    esac
    cat "$STUB_ALL_CHECKS"
    exit 1
fi
if [ "$1 $2" = "pr checks" ] && [ -n "${STUB_CHECKS_OUT:-}" ]; then
    echo "$STUB_CHECKS_OUT"
    exit 1
fi
echo "stub gh: unexpected call: $*" >&2
exit 99
STUB
chmod +x "$T/bin/gh"
export PATH="$T/bin:$PATH" STUB_LOG="$T/log" STUB_JSON="$T/json" STUB_DIR="$T" STUB_BODY="$T/body"

fail=0
check() {
    if [ "$2" -eq 0 ]; then echo "ok   $1"; else echo "FAIL $1"; fail=$((fail + 1)); fi
}
status() { "$SCRIPT" "$@" </dev/null >"$T/out" 2>&1; echo $?; }
pr() { # STATE DRAFT BASE MERGEABLE
    printf '{"baseRefName":"%s","headRefName":"x","headRefOid":"abc","isDraft":%s,"mergeStateStatus":"CLEAN","mergeable":"%s","state":"%s"}\n' \
        "$3" "$2" "$4" "$1" >"$T/json"
}

: >"$T/log"
[ "$(status)" = 2 ]; check "no argument is a usage error" $?
[ "$(status 1 2)" = 2 ]; check "two arguments are a usage error" $?
[ "$(status abc)" = 2 ]; check "non-numeric argument is a usage error" $?
[ "$(status 0)" = 2 ]; check "zero is a usage error" $?
[ "$(status -5)" = 2 ]; check "negative number is a usage error" $?
[ "$(status --force 5)" = 2 ]; check "unknown option is a usage error" $?
[ "$(status --no-local 5)" = 2 ]; check "--no-local, the default now, is a usage error" $?
[ ! -s "$T/log" ]; check "usage errors make no gh call" $?

green() { # main is green: a successful completed run, nothing in progress
    rm -f "$T"/done.* "$T"/calls
    printf '900\tsuccess\thttps://example.invalid/runs/900\n' >"$T/done"
    : >"$T/prog"
    printf 'build-test\tsuccess\npages\tcancelled\nios\tskipped\n' >"$T/jobs.900"
}
green
: >"$T/body"

pr MERGED false main MERGEABLE
[ "$(status 7)" = 1 ] && grep -q "not open" "$T/out"; check "closed PR is refused" $?
pr OPEN true main MERGEABLE
[ "$(status 7)" = 1 ] && grep -q "draft" "$T/out"; check "draft PR is refused" $?
pr OPEN false dev MERGEABLE
[ "$(status 7)" = 1 ] && grep -q "not main" "$T/out"; check "non-main base is refused" $?
pr OPEN false main CONFLICTING
[ "$(status 7)" = 1 ] && grep -q "conflicts" "$T/out"; check "conflicting PR is refused" $?
! grep -qv '^pr view' "$T/log"; check "refusals make only pr view calls" $?

# Behind decision from git ancestry: a scratch repo with an origin whose main
# has a commit the PR head lacks. mergeStateStatus is UNSTABLE, as GitHub
# reports while a non-required check fails. The stand-in refuses update-branch
# and pr checks, so the log shows which one the script reached first.
G="$T/repo"
git init -q --bare "$T/origin.git"
git init -q "$G"
git -C "$G" config user.email t@example.invalid
git -C "$G" config user.name t
git -C "$G" remote add origin "$T/origin.git"
mkdir -p "$G/.github/workflows"
printf 'name: ci\non:\n  push:\njobs:\n  build-test:\n    runs-on: x\n  # a comment:\n  wasm:\n  ios:\n  sss-web:\n  pages-comment:\n  gate:\n    name: All checks pass\n' >"$G/.github/workflows/ci.yml"
git -C "$G" add .github/workflows/ci.yml
git -C "$G" commit -q -m base
whole_head() { # the head's ci run has every job
    echo 0123456789 >"$T/commit"
    rm -f "$T/parents"
    printf '700\tcompleted\tsuccess\n' >"$T/head"
    printf '%s\tsuccess\n' build-test 'wasm (jspi)' 'wasm (asyncify)' ios 'sss-web / build' pages-comment 'All checks pass' >"$T/jobs.700"
}
whole_head
git -C "$G" branch -M main
git -C "$G" push -q origin main
git -C "$G" commit -q --allow-empty -m pr-work
git -C "$G" push -q origin HEAD:refs/pull/7/head
git -C "$G" checkout -q -B main HEAD~1
git -C "$G" commit -q --allow-empty -m main-moved
git -C "$G" push -q -f origin main
unstable() {
    printf '{"baseRefName":"main","headRefName":"x","headRefOid":"abc","isDraft":false,"mergeStateStatus":"UNSTABLE","mergeable":"MERGEABLE","state":"OPEN"}\n' >"$T/json"
}
runin() { (cd "$G" && "$SCRIPT" "$@" </dev/null >"$T/out" 2>&1; echo $?); }

unstable
: >"$T/log"
[ "$(runin 7)" = 1 ] && grep -q "update-branch failed" "$T/out" && grep -q '^pr update-branch 7' "$T/log"
check "behind head is updated although mergeStateStatus is UNSTABLE" $?

git -C "$G" push -q -f origin main~0:refs/pull/7/head
: >"$T/log"
[ "$(runin 7)" = 1 ] && grep -q "required checks did not pass" "$T/out" && ! grep -q 'update-branch' "$T/log"
check "up-to-date head is not updated" $?

: >"$T/log"
STUB_CHECKS_OUT="no checks reported on the 'x' branch" MERGE_PR_REGISTER_TRIES=3 MERGE_PR_REGISTER_SECS=0 \
    runin 7 >"$T/rc"
[ "$(cat "$T/rc")" = 1 ] && grep -q "no required checks registered" "$T/out" &&
    [ "$(grep -c '^pr checks' "$T/log")" = 3 ] && ! grep -q -e --watch "$T/log"
check "checks not yet registered are retried a bounded number of times" $?

printf 'build-test\tpass\t1m\turl\t\nportability (macos-latest)\tfail\t1m\turl\t\n' >"$T/checks"
: >"$T/log"
STUB_ALL_CHECKS="$T/checks" runin 7 >"$T/rc"
[ "$(cat "$T/rc")" = 1 ] && grep -q "not every check passed" "$T/out" &&
    grep -q "portability (macos-latest) (fail)" "$T/out" && ! grep -q '^pr merge' "$T/log"
check "a failing non-required check blocks the merge" $?

printf 'build-test\tpass\t1m\turl\t\nportability (macos-latest)\tpending\t0\turl\t\n' >"$T/checks"
: >"$T/log"
STUB_ALL_CHECKS="$T/checks" MERGE_PR_ALL_CHECKS_SECS=1 runin 7 >"$T/rc"
[ "$(cat "$T/rc")" = 1 ] && grep -q "portability (macos-latest) (pending)" "$T/out" && ! grep -q '^pr merge' "$T/log"
check "a check still pending at the timeout blocks the merge" $?

# Red main. After the precondition checks and before any check-wait.
red() { # RUN_ID CONCLUSION JOB-CONCLUSION
    printf '%s\t%s\thttps://example.invalid/runs/%s\n' "$1" "$2" "$1" >"$T/done"
    printf 'build-test\tsuccess\ncontainer\t%s\n' "$3" >"$T/jobs.$1"
}
pr OPEN false main MERGEABLE
red 901 failure failure
: >"$T/log"
[ "$(status 7)" = 1 ] && grep -q "main is red: merging stops until main is green; see CLAUDE.md CI triage" "$T/out" &&
    grep -q "runs/901" "$T/out" && grep -q "container (failure)" "$T/out" && ! grep -q 'build-test (' "$T/out" &&
    ! grep -q -e '^pr checks' -e '^pr merge' "$T/log"
check "main red (failure) refuses, naming the run and the failed job" $?

red 902 failure timed_out
[ "$(status 7)" = 1 ] && grep -q "container (timed_out)" "$T/out"
check "main red via timed_out refuses" $?

red 903 startup_failure startup_failure
[ "$(status 7)" = 1 ] && grep -q "container (startup_failure)" "$T/out"
check "main red via startup_failure refuses" $?

printf '904\tfailure\thttps://example.invalid/runs/904\n' >"$T/done"
: >"$T/jobs.904"
[ "$(status 7)" = 1 ] && grep -q "run failure" "$T/out"
check "a failed run with no jobs is red" $?

green
printf '910\tsuccess\thttps://example.invalid/runs/910\n' >"$T/done"
printf 'build-test\tsuccess\npages\tcancelled\n' >"$T/jobs.910"
: >"$T/log"
[ "$(runin 7)" = 1 ] && ! grep -q "main is red" "$T/out" && grep -q '^pr checks' "$T/log"
check "main with only a cancelled pages job is not red" $?

green
printf '911\t\thttps://example.invalid/runs/911\n' >"$T/prog"
printf 'build-test\tfailure\nportability\t\n' >"$T/jobs.911"
[ "$(status 7)" = 1 ] && grep -q "main is red" "$T/out" && grep -q "build-test (failure)" "$T/out"
check "an in-progress main run with a failed job is red" $?

green
printf '912\t\thttps://example.invalid/runs/912\n' >"$T/prog"
printf 'build-test\tsuccess\nportability\t\n' >"$T/jobs.912"
[ "$(runin 7)" = 1 ] && ! grep -q "main is red" "$T/out" && grep -q "required checks did not pass" "$T/out"
check "an in-progress main run with no failed job is not red" $?

# A run cancelled by a later push says nothing about main: the red run behind
# it still counts, and --fixes-red must name that red run.
behind_cancelled() { # CANCELLED-ID RUN-ID RUN-CONCLUSION JOB-CONCLUSION
    red "$2" "$3" "$4"
    printf '%s\tcancelled\thttps://example.invalid/runs/%s\n%s\t%s\thttps://example.invalid/runs/%s\n' \
        "$1" "$1" "$2" "$3" "$2" >"$T/done"
}
green
behind_cancelled 941 940 failure failure
printf 'build-test\tpass\t1m\turl\t\n' >"$T/checks"
printf '942\t\thttps://example.invalid/runs/942\n' >"$T/prog"
printf 'build-test\t\n' >"$T/jobs.942"
[ "$(status 7)" = 1 ] && grep -q "main is red" "$T/out" && grep -q "runs/940" "$T/out" && grep -q "container (failure)" "$T/out"
check "a red run behind a cancelled run still refuses" $?

pr OPEN false main MERGEABLE
printf 'Fixes main red run 940\n' >"$T/body"
: >"$T/log"
STUB_ALL_CHECKS="$T/checks" STUB_MERGE_OK=1 runin --fixes-red 940 7 >"$T/rc"
[ "$(cat "$T/rc")" = 0 ] && grep -q "RED-MAIN EXCEPTION" "$T/out"
check "--fixes-red names the red run behind a cancelled run" $?

pr OPEN false main MERGEABLE
printf 'Fixes main red run 941\n' >"$T/body"
: >"$T/log"
STUB_ALL_CHECKS="$T/checks" STUB_MERGE_OK=1 runin --fixes-red 941 7 >"$T/rc"
[ "$(cat "$T/rc")" = 1 ] && grep -q "current red run is 940" "$T/out" && ! grep -q '^pr merge' "$T/log"
check "--fixes-red naming the cancelled run refuses" $?
: >"$T/body"

green
behind_cancelled 943 944 success success
pr OPEN false main MERGEABLE
[ "$(runin 7)" = 1 ] && ! grep -q "main is red" "$T/out" && grep -q "required checks did not pass" "$T/out"
check "a green run behind a cancelled run is not red" $?

green
printf '945\tcancelled\thttps://example.invalid/runs/945\n946\tcancelled\thttps://example.invalid/runs/946\n' >"$T/done"
: >"$T/log"
[ "$(status 7)" = 1 ] && grep -q "no judgeable completed ci run" "$T/out" && ! grep -q -e '^pr checks' -e '^pr merge' "$T/log"
check "a window of only cancelled runs refuses" $?

green
: >"$T/done"
[ "$(status 7)" = 1 ] && grep -q "no judgeable completed ci run" "$T/out"
check "no completed run refuses" $?
green

# Up-to-date head, every check green, merge allowed: the full path.
git -C "$G" push -q -f origin main:refs/pull/7/head
printf 'build-test\tpass\t1m\turl\t\n' >"$T/checks"
pr OPEN false main MERGEABLE
green
: >"$T/log"
STUB_ALL_CHECKS="$T/checks" STUB_MERGE_OK=1 runin 7 >"$T/rc"
[ "$(cat "$T/rc")" = 0 ] && grep -q "merge-pr: done" "$T/out" && grep -q '^pr merge 7 --merge' "$T/log"
check "main green: a verified PR merges and the script exits 0" $?
! grep -q "merge-pr: make" "$T/out"; check "nothing is built on this machine by default" $?

pr OPEN false main MERGEABLE
: >"$T/log"
STUB_ALL_CHECKS="$T/checks" STUB_MERGE_OK=1 runin --local 7 >"$T/rc"
[ "$(cat "$T/rc")" = 1 ] && grep -q "merge-pr: make$" "$T/out" && grep -q "make failed" "$T/out" && ! grep -q '^pr merge' "$T/log"
check "--local builds the head, and a failure there blocks the merge" $?

# The head's own run must be complete (docs/adr/1802-*.md, addendum for #868).
head_says() { # merges | refuses PATTERN
    pr OPEN false main MERGEABLE
    : >"$T/log"
    [ -z "$broken" ] || { broken=; echo "  the case could not be prepared"; return 1; }
    STUB_ALL_CHECKS="$T/checks" STUB_MERGE_OK=1 runin 7 >"$T/rc"
    case $1 in
    merges) [ "$(cat "$T/rc")" = 0 ] && grep -q '^pr merge' "$T/log" ;;
    refuses) [ "$(cat "$T/rc")" = 1 ] && grep -qF -e "$2" "$T/out" && ! grep -q '^pr merge' "$T/log" ;;
    esac
}
broken= # set when a preparation failed or changed nothing; the case after it fails then
change() { # RULE JOB [VALUE]: an awk rule for the lines of the head's run whose job is JOB
    awk -F '\t' -v OFS='\t' -v job="$2" -v value="${3:-}" "\$1 ~ job { hit = 1; $1 } { print } END { exit !hit }" \
        "$T/jobs.700" >"$T/changed" && mv "$T/changed" "$T/jobs.700" || broken=1
}
ends() { change '$2 = value' "^$1\$" "$2"; } # JOB RESULT
ends ios skipped
ends pages-comment skipped
head_says merges; check "ios by its filter and pages-comment may be skipped" $?
whole_head; ends 'wasm [(]jspi[)]' skipped
head_says refuses "wasm (jspi) (skipped)"; check "any other skipped job refuses, although the gate passed" $?
whole_head; ends build-test ''
head_says refuses "build-test (unknown)"; check "a job without a result refuses" $?
whole_head; change next '^wasm'
head_says refuses "wasm (missing)"; check "a job of ci.yml that the run does not have refuses" $?
whole_head; change '$1 = value' '^All checks pass$' 'Short run passes'
head_says refuses "All checks pass (did not succeed in this run)"; check "a run whose gate has another name, the mark of a short run, refuses" $?
whole_head; printf '700\tin_progress\t\n' >"$T/head"
head_says refuses "newest ci run 700 is not finished and green"; check "an unfinished newest run refuses" $?
printf '700\tcompleted\tcancelled\n' >"$T/head"
head_says refuses "(completed cancelled)"; check "a cancelled newest run refuses" $?
: >"$T/head"
head_says refuses "has no ci run"; check "a head without a ci run refuses" $?
whole_head; ends no-such-job skipped
! head_says merges >/dev/null; check "a case whose preparation failed fails" $?
# a manual run of the same head, newer and complete, says nothing about the pull request
whole_head; cp "$T/jobs.700" "$T/jobs.701"
printf '700\tcompleted\tcancelled\n' >"$T/head"
printf '701\tcompleted\tsuccess\n700\tcompleted\tcancelled\n' >"$T/head.any"
head_says refuses "newest ci run 700"; check "only runs of the pull request count" $?

# marked ready for review: an older run of the same head, 700, before the complete one, 701
two_runs() { # "NAME|STATE|RUN"...: the checks of the head besides one of 701
    whole_head; cp "$T/jobs.700" "$T/jobs.701"
    printf '701\tcompleted\tsuccess\n700\tcompleted\tfailure\n' >"$T/head"
    printf 'build-test\tpass\t1m\thttps://example.invalid/runs/701/job/1\t\n' >"$T/checks"
    for c in "$@"; do
        printf '%s\t%s\t0\thttps://example.invalid/runs/%s/job/2\t\n' "${c%%|*}" "$(cut -d '|' -f 2 <<<"$c")" "${c##*|}" >>"$T/checks"
    done
}
two_runs "windows|skipping|700" 'portability (${{ matrix.os }}, ${{ matrix.part }})|skipping|700' "web-apps|skipping|700" "Short run passes|pass|700"
head_says merges; check "the skipped jobs of an older short run do not count" $?
two_runs "Short run passes|fail|700" "wasm (jspi, cases)|fail|700"
head_says merges; check "nor does the failed gate of a short run that was cancelled" $?
two_runs "windows (cases)|fail|700" "All checks pass|fail|700"
head_says merges; check "nor does an older red run with every job: the newest run decides" $?
for id in 70 00 7001; do
    two_runs "windows (cases)|fail|$id"
    head_says refuses "windows (cases) (fail)"; check "a run whose id $id is only like that of the older one, 700, counts" $?
done
two_runs "windows (cases)|fail|701"
head_says refuses "windows (cases) (fail)"; check "a failed check of the newest run does" $?
two_runs "Short run passes|fail|800"
head_says refuses "Short run passes (fail)"; check "and so does one of another workflow, whatever its name" $?
two_runs "web|skipping|800"
head_says refuses "web (skipped)"; check "and a skipped one of another workflow" $?
two_runs; sed 's/^All checks pass/Short run passes/' "$T/jobs.700" >"$T/jobs.701"
head_says refuses "All checks pass (did not succeed in this run)"; check "a complete run before a newer short one does not count" $?

# the base that the run tested against
whole_head; now=$(git -C "$G" rev-parse origin/main) before=$(git -C "$G" rev-parse origin/main~1)
other_base=$(git -C "$G" commit-tree -p origin/main -m other 'origin/main^{tree}')
printf 'build-test\tpass\t1m\turl\t\n' >"$T/checks"
echo "$other_base $now" >"$T/parents"
head_says refuses "tested the pull request against $other_base, which is not on main"; check "a run against another base refuses" $?
echo "1111111111111111111111111111111111111111 $now" >"$T/parents"
head_says refuses "which is not on main"; check "so does one against a base that is not known here" $?
echo "$before $now" >"$T/parents"
head_says merges; check "an earlier main is main" $?
echo "$now $other_base" >"$T/parents"
head_says refuses "tested another commit than the head"; check "a run that tested another head refuses" $?
whole_head; : >"$T/commit"
head_says refuses "does not say which commit it tested"; check "a run that does not name its commit refuses" $?
whole_head; : >"$T/gone"
head_says refuses "cannot read the commit 0123456789 that ci run 700 tested (closing and reopening" && ! grep -qF "tested another commit" "$T/out"; check "a commit that cannot be read refuses" $?
rm "$T/gone"
later=$(git -C "$G" commit-tree -p origin/main -m later 'origin/main^{tree}')
git -C "$G" push -q origin "$later:refs/heads/later"
echo "$later" >"$T/later"; echo "$later $now" >"$T/parents"
head_says refuses "main moved while waiting; updating again"; check "a run against a main that moved after the first fetch is one against main" $?
rm "$T/later"; git -C "$T/origin.git" update-ref refs/heads/main "$now"
grep -qF 'uses: ./.github/workflows/sss-web.yml' "$ROOT/.github/workflows/ci.yml"; check "ci.yml calls a workflow, without which no run names its commit" $?
whole_head
other() { # "NAME|STATE"...: checks of run 800, next to one of the ci run
    printf 'build-test\tpass\t1m\thttps://example.invalid/runs/700/job/1\t\nios\tskipping\t0\thttps://example.invalid/runs/700/job/2\t\n' >"$T/checks"
    for c in "$@"; do printf '%s\t%s\t0\thttps://example.invalid/runs/800/job/3\t\n' "${c%|*}" "${c#*|}" >>"$T/checks"; done
}
other "look|pass" "first|skipping" "second|skipping" "check (a-test.sh --compiler own)|pass"
head_says merges; check "the two jobs that build the compiler may be skipped when its check passed" $?
other "look|pass" "first|skipping" "second|skipping" "check|skipping"
head_says refuses "second (skipped)"; check "but not when its check did not run" $?
other "look|pass" "check (a-test.sh --compiler own)|pass" "sanitize|skipping"
head_says refuses "sanitize (skipped)"; check "a skipped check of another workflow refuses" $?
printf 'build-test\tpass\t1m\turl\t\n' >"$T/checks"
grep -qF "|| 'All checks pass' }}" "$ROOT/.github/workflows/ci.yml"; check "ci.yml's gate has the name that merge-pr.sh asks for" $?

# The daily run (docs/adr/1802-*.md). Rows: newest first, as gh lists them.
runs() { # "ID CONCLUSION EVENT BEGAN ENDED"... on one day, hours and minutes
    for r in "$@"; do
        set -- $r
        printf '%s\t%s\thttps://example.invalid/runs/%s\t%s\t2026-01-01T%s:00Z\t2026-01-01T%s:00Z\n' "$1" "$2" "$1" "$3" "$4" "$5"
    done
}
whole='build-test\tsuccess\nios\t%s\n' site='changes\tsuccess\nbuild-test\tskipped\nsite\t%s\nAll checks pass\tskipped\n'
says() { # red|green: what the script makes of main's runs
    pr OPEN false main MERGEABLE
    rm -f "$T/calls"
    case $1 in
    red) [ "$(runin 7)" = 1 ] && grep -q "main is red" "$T/out" && grep -q "$2" "$T/out" ;;
    green) [ "$(runin 7)" = 1 ] && ! grep -q "main is red" "$T/out" && grep -q "required checks did not pass" "$T/out" ;;
    esac
}
green
printf "$whole" failure >"$T/jobs.950"
printf "$whole" success >"$T/jobs.951"
runs "950 failure schedule 09:23 10:00" "951 success push 08:00 08:30" >"$T/done"
says red runs/950; check "a red complete daily run makes main red" $?
runs "950 failure workflow_dispatch 09:23 10:00" "951 success push 08:00 08:30" >"$T/done"
says red runs/950; check "so does a red manual run on main" $?
runs "951 success push 09:40 09:50" "950 failure schedule 09:23 10:00" >"$T/done"
says red runs/950; check "a green push that began before the red daily run ended does not hide it" $?
runs "951 success push 10:20 10:30" "950 failure schedule 09:23 10:00" >"$T/done"
says green; check "a green push after the red daily run, which only its fix can be, ends it" $?
runs "951 success push 09:40 10:10" "950 failure push 09:23 10:00" >"$T/done"
says green; check "a green push after a red push counts, as before" $?
runs "951 success schedule 09:23 10:00" "950 failure push 08:00 08:30" >"$T/done"
says green; check "a green complete daily run after a red push ends it" $?
printf "$site" success >"$T/jobs.952"
printf "$site" failure >"$T/jobs.953"
runs "952 success schedule 09:23 09:40" "950 failure push 08:00 08:30" >"$T/done"
says red runs/950; check "a green daily run without the tests does not hide a red push" $?
runs "953 failure schedule 09:23 09:40" "951 success push 08:00 08:30" >"$T/done"
says green; check "a red daily run without the tests is not a red main" $?
printf 'changes\tfailure\nbuild-test\tskipped\nsite\tsuccess\nAll checks pass\tfailure\n' >"$T/jobs.953"
says red "changes (failure)"; check "a daily run whose job changes failed, so that no test ran, is" $?
printf 'changes\tfailure\nbuild-test\tskipped\n' >"$T/jobs.953"
green
runs "953 - schedule 09:23 09:23" >"$T/prog"
says red runs/953; check "also while it is in progress" $?
printf "$site" failure >"$T/jobs.953"
green
runs "951 - push 09:40 09:40" "950 - schedule 09:23 09:23" >"$T/prog"
says red runs/950; check "a failed job of a daily run in progress makes main red, also behind a newer run" $?
runs "953 - schedule 09:23 09:23" >"$T/prog"
says green; check "one without the tests does not" $?
green
printf "$site" success >"$T/jobs.951"
runs "951 success push 10:20 10:30" >"$T/done"
says green; check "a push that did not repeat the tests is a green main" $?
printf "$site" failure >"$T/jobs.951"
runs "951 failure push 10:20 10:30" >"$T/done"
says red "site (failure)"; check "one whose site failed is red" $?
if command -v jq >/dev/null 2>&1; then
    green
    printf "$whole" success >"$T/jobs.951"
    jq -n '[{databaseId: 950, event: "pull_request", conclusion: "failure"}, {databaseId: 951, event: "push", conclusion: "success"}
        | . + {url: "https://example.invalid/runs/\(.databaseId)", createdAt: "2026-01-01T09:00:00Z", updatedAt: "2026-01-01T09:30:00Z"}]' >"$T/raw.json"
    says green; check "a red pull request run from a fork's branch main is not main's" $?
    jq '.[0].event = "schedule"' "$T/raw.json" >"$T/raw" && mv "$T/raw" "$T/raw.json"
    says red runs/950; check "a daily run is read" $?
    rm "$T/raw.json"
fi

pr OPEN false main MERGEABLE
green
red 920 failure failure
rm -f "$T/calls"
printf '900\tsuccess\thttps://example.invalid/runs/900\n' >"$T/done.1"
: >"$T/log"
STUB_ALL_CHECKS="$T/checks" STUB_MERGE_OK=1 runin 7 >"$T/rc"
[ "$(cat "$T/rc")" = 1 ] && grep -q "main is red" "$T/out" && grep -q "runs/920" "$T/out" &&
    grep -q '^pr checks' "$T/log" && ! grep -q '^pr merge' "$T/log"
check "main going red during the wait refuses at the second check" $?

# --fixes-red
red 930 failure failure
pr OPEN false main MERGEABLE
: >"$T/body"
printf 'Closes #1\nFixes main red run 930\n' >"$T/body"
: >"$T/log"
STUB_ALL_CHECKS="$T/checks" STUB_MERGE_OK=1 runin --fixes-red 930 7 >"$T/rc"
[ "$(cat "$T/rc")" = 0 ] && grep -q "RED-MAIN EXCEPTION" "$T/out" && grep -q '^pr merge 7 --merge' "$T/log"
check "--fixes-red with the red run and the PR text merges, loudly" $?

pr OPEN false main MERGEABLE
: >"$T/log"
STUB_ALL_CHECKS="$T/checks" STUB_MERGE_OK=1 runin --fixes-red 931 7 >"$T/rc"
[ "$(cat "$T/rc")" = 1 ] && grep -q "current red run is 930" "$T/out" && grep -q "main is red" "$T/out" && ! grep -q '^pr merge' "$T/log"
check "--fixes-red with another run id refuses" $?

printf 'Closes #1\n' >"$T/body"
pr OPEN false main MERGEABLE
: >"$T/log"
STUB_ALL_CHECKS="$T/checks" STUB_MERGE_OK=1 runin --fixes-red 930 7 >"$T/rc"
[ "$(cat "$T/rc")" = 1 ] && grep -q "has no line containing" "$T/out" && ! grep -q '^pr merge' "$T/log"
check "--fixes-red without the PR text refuses" $?

printf 'Fixes main red run 930\n' >"$T/body"
green
pr OPEN false main MERGEABLE
: >"$T/log"
STUB_ALL_CHECKS="$T/checks" STUB_MERGE_OK=1 runin --fixes-red 930 7 >"$T/rc"
[ "$(cat "$T/rc")" = 0 ] && ! grep -q "RED-MAIN EXCEPTION" "$T/out"
check "--fixes-red on a green main is not an exception" $?

[ "$(status --fixes-red)" = 2 ]; check "--fixes-red needs a run id" $?
[ "$(status --fixes-red abc 7)" = 2 ]; check "--fixes-red needs a numeric run id" $?

# Friction: gh words the empty required list "no required checks reported".
green
pr OPEN false main MERGEABLE
: >"$T/log"
STUB_CHECKS_OUT="no required checks reported on the 'x' branch" MERGE_PR_REGISTER_TRIES=3 MERGE_PR_REGISTER_SECS=0 \
    runin 7 >"$T/rc"
[ "$(cat "$T/rc")" = 1 ] && grep -q "no required checks registered" "$T/out" && [ "$(grep -c '^pr checks' "$T/log")" = 3 ]
check "'no required checks reported' is waited for, bounded" $?

[ "$fail" -eq 0 ]
