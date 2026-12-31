#!/usr/bin/env bash
# Tests of scripts/ci-reuse.sh (docs/adr/1802-*.md): when a run on main leaves out the tests that another run
# has passed with the same files, and every doubt that makes it a full run. GitHub's answers are those recorded
# for the pull request run 52409801794, whose ios job was skipped, cut to the fields that are read; a stub for
# gh gives them out by address, and the commits are those of a scratch repository. Then ci.yml itself: every
# job has the condition or is one of the site's. No network.
set -uo pipefail

ROOT=$(cd "$(dirname "$0")/.." && pwd -P)
SCRIPT=$ROOT/scripts/ci-reuse.sh
CI=$ROOT/.github/workflows/ci.yml
T=$(mktemp -d)
trap 'rm -rf "$T"' EXIT
fail=0
ok() { # NAME CONDITION-STATUS
    if [ "$2" -eq 0 ]; then echo "ok   $1"; else echo "FAIL $1"; head -n 12 "$T/out" "$T/err" 2>/dev/null; fail=$((fail + 1)); fi
}
finish() {
    [ "$fail" -eq 0 ] || { echo "ci-reuse-test: $fail failed" >&2; exit 1; }
    echo "ci-reuse-test: ok"
    exit 0
}

# ci.yml: the jobs that make the site always run on main; every other one can be left out, by its own name
SITE="changes gate pages pages-comment site sss-web-ref sss-web-reusable sss-web-reusable-check web-apps web-apps-list web-ide "
site=${SITE% } site=${site// /|}
without() { # WORKFLOW: the jobs that have no condition on their own name, or do not need the job that sets it
    awk '
        function end() { if (job != "" && !(cond && need)) print job }
        /^jobs:/ { jobs = 1; next }
        !jobs { next }
        /^  [a-z0-9-]+:$/ { end(); job = $1; sub(/:$/, "", job); cond = need = 0 }
        /^    needs: (changes|\[changes, .*\])$/ { need = 1 }
        /^    if: / && index($0, "!contains(fromJSON(needs.changes.outputs.reuse), \047" job "\047)") { cond = 1 }
        END { end() }' "$1" | LC_ALL=C sort | tr '\n' ' '
}
bare=$(without "$CI")
[ "$bare" = "$SITE" ]; ok "ci.yml: only the site's jobs have no condition: $bare" $?
{ cat "$CI"; printf '\n  a-new-job:\n    runs-on: ubuntu-24.04\n'; } >"$T/ci.yml"
[ "$(without "$T/ci.yml")" = "a-new-job $SITE" ]; ok "ci.yml: a new job without the condition is found" $?
sed "s/reuse), 'wiiu')/reuse), 'vita')/" "$CI" >"$T/ci.yml"
[ "$(without "$T/ci.yml")" = "${SITE}wiiu " ]
ok "ci.yml: a condition on another job's name is found" $?
# gate's needs and results
gate=$(sed -n '/^  gate:/,$p' "$CI")
missing=
for job in $(grep -oE '^  [a-z0-9-]+:$' <(sed -n '/^jobs:/,$p' "$CI") | tr -d ' :'); do
    case $job in gate | pages | pages-comment | sss-web-ref) continue ;; esac
    grep -qx "      - $job" <<<"$gate" && grep -qF " $job=\${{ needs.$job.result }}" <<<"$gate" || missing+="$job "
done
[ -z "$missing" ]; ok "ci.yml: the gate needs and checks every other job ${missing:+(not: $missing)}" $?
grep -qF -- "--reused '\${{ needs.changes.outputs.reuse }}'" <<<"$gate" && grep -qxF "    if: always() && needs.changes.outputs.mode != 'site'" <<<"$gate"
ok "ci.yml: the gate gets the list, and is there unless only the site's jobs run" $?
# what decides must run always: without it the daily run would have no tests, and nothing would say so
job() { sed -n "/^  $1:\$/,/^  [a-z0-9-]*:\$/p" "$CI" | sed '$d'; }
[ -n "$(job changes)" ] && ! job changes | grep -qE '^    (if|needs):'; ok "ci.yml: the job changes has no condition and waits for no job" $?
[ "$(sed -n '/^on:/,/^[a-z]*:$/p' "$CI" | grep -cE '^  schedule:$|^    - cron: "[0-9]+ [0-9]+ \* \* \*"$')" -eq 2 ]; ok "ci.yml: one run every day" $?
job pages | grep -qF "needs.site.result == 'success' &&" &&
    job pages | grep -qF "(needs.web.result == 'success' || (needs.web.result == 'skipped' && contains(fromJSON(needs.changes.outputs.reuse), 'web'))) &&"
ok "ci.yml: pages needs a site and a web that passed, here or in the run that is reused" $?
job build-test | grep -qF "outputs.reuse), 'build-test')"; ok "ci.yml: build-test, which tells a run without the tests, can be left out" $?
# web-ide and site leave out their full checks only when the mode is reuse: an empty or unknown one, a pull
# request, a manual and a daily run have them. What they build, keep and publish has no such condition
steps() { # JOB: "CONDITION: COMMAND" of each step that depends on the mode
    job "$1" | awk '/^      - / { cond = "" } /^      - if: .*outputs\.mode/ { cond = $0; sub(/^      - if: /, "", cond) }
        cond != "" && /^        run: / { sub(/^        run: /, ""); print cond ": " $0 }'
}
[ "$(steps web-ide)" = "needs.changes.outputs.mode != 'reuse': scripts/dev.sh make TARGET=wasm web-ide-test
needs.changes.outputs.mode == 'reuse': scripts/dev.sh scripts/web-ide.sh --build-only" ] && [ "$(job web-ide | grep -c 'outputs\.mode')" -eq 2 ]
ok "ci.yml: web-ide checks the IDE unless the mode is reuse, and builds it then too" $?
[ "$(steps site)" = "needs.changes.outputs.mode != 'reuse': scripts/dev.sh scripts/web-site-test.sh
needs.changes.outputs.mode == 'reuse': scripts/dev.sh scripts/web-site-test.sh --sss site" ] && [ "$(job site | grep -c 'outputs\.mode')" -eq 2 ]
ok "ci.yml: site makes every check unless the mode is reuse, and starts the gallery and SSS then too" $?
job web-ide | grep -qE '^    needs: (changes|\[changes, .*\])$' && job site | grep -qE '^    needs: \[changes, '
ok "ci.yml: both know the mode: without the need it would be empty" $?
# whoever takes sss-http's artifact is a job for which ci-reuse.sh keeps sss-http
[ "$(grep -B1 'reuse), ' "$CI" | grep -oE '^    needs: \[.*' | sort -u | grep -vxF '    needs: [changes, sss-web-reusable, web-ide]')" = "    needs: [changes, sss-http]" ] &&
    [ "$(grep -c 'needs: \[changes, sss-http\]' "$CI")" -eq 3 ]
ok "ci.yml: ios, http-macos and http-windows, and nothing else, need another test job" $?
job web-firefox | grep -qxF '    needs: [changes, sss-web-reusable, web-ide]' && [[ " $SITE" = *" web-ide "* ]]; ok "ci.yml: web-firefox needs a job that is never left out" $?
[[ " $SITE" = *" sss-web-reusable "* ]]; ok "ci.yml: and so is the one that makes SSS's page for it" $?

# what the caches are made from
caches() { printf '%s\n' "$@" | "$SCRIPT" --match >/dev/null; }
for p in $(cat "$CI" "$ROOT"/.github/actions/*/action.yml | grep -oE "hashFiles\('[^']*'\)" | cut -d "'" -f 2 | sort -u | grep -v '^build/' | grep -v '^scripts/pages-deploy.sh$') \
    $(sed -n '/^INPUTS=(/,/)/p' "$ROOT/scripts/dev.sh" | tr -d '()' | sed 's/^INPUTS=//') $(grep -oE 'PULL_REF=[^ ]+' "$ROOT/scripts/dev.sh" | cut -d = -f 2); do
    [ -e "$ROOT/$p" ] && caches "$p"
    ok "caches: $p" $?
done
! caches README.md compiler/src/emit.c scripts/conformance.sh .github/workflows/ci.yml docs/x.reference; ok "caches: other files" $?
# the pins left out by name, and nothing of what they fetch in a cache; the loop above finds one that is in a key
uncached="tools/firefox/firefox.ref tools/vita/qemu.ref tools/wiiu/qemu-ppc.ref"
for p in $uncached; do
    [ -e "$ROOT/$p" ] && ! caches "$p"; ok "caches: not $p" $?
done
! cat "$CI" "$ROOT"/.github/actions/*/action.yml | grep -E '^ +(path: |  )[^#]*build/(firefox|qemu)'; ok "caches: neither Firefox nor QEMU is kept" $?
caches tools/new/new.ref && caches tools/firefox/new.ref && [ "$(printf '%s\n' $uncached a sss.ref | "$SCRIPT" --match)" = sss.ref ]
ok "caches: a new pin, and one beside those left out" $?

command -v jq >/dev/null 2>&1 || { echo "skip the decision: jq is not installed"; finish; }

JOBS='All checks pass|success
android|success
build-test|success
changes|success
host-driven-sdl2|success
host-driven-sss-game|success
host-driven-sss|success
host-driven-watchdog|success
host-driven|success
http-macos|success
http-windows|success
ios|skipped
libretro-playthrough|success
libretro|success
oracle-programs|success
pages-comment|success
pages|success
portability (ubuntu-24.04-arm, cases)|success
portability (ubuntu-24.04-arm, sss)|success
qb64pe-tests|success
sdl2-macos (host)|success
sdl2-macos (straight)|success
sdl2-sss|success
sdl2|success
site|success
sss-game-sdl2|success
sss-game|success
sss-http|success
sss-tests|success
sss-web-ref|success
sss-web-reusable / build|success
sss-web-reusable-check|success
steamdeck|success
switch-newlib|success
switch|success
vita-native|success
vita-newlib|success
vita|success
wasm (asyncify, asyncify-check)|success
wasm (asyncify, cases)|success
wasm (asyncify, cases-stress)|success
wasm (asyncify, scripts)|success
wasm (asyncify, split)|success
wasm (jspi, cases)|success
wasm (jspi, cases-stress)|success
wasm (jspi, scripts)|success
wasm (jspi, split)|success
wasm-sss (asyncify)|success
wasm-sss (jspi)|success
web-apps (artillery)|success
web-apps (deepcable)|success
web-apps (mars-rescue)|success
web-apps (qtrek)|success
web-apps (revolution)|success
web-apps-list|success
web-ide|success
web-firefox|success
web-kit|success
web-run|success
web|success
wiiu-newlib|success
wiiu|success
windows (cases)|success
windows (sss)|success'

# the scratch repository: main, a pull request's branch, GitHub's merge of the two, and main's merge commit
G=$T/repo
g() { git -C "$G" -c user.name=t -c user.email=t@t -c commit.gpgsign=false "$@" >/dev/null 2>&1; }
tests=$(cut -d '|' -f 1 <<<"$JOBS" | sed 's| [(/].*||' | sort -u | grep -vxE "All checks pass|$site")
mkdir -p "$G/.github/workflows"
git init -q "$G"
g checkout -q -B main
for job in $tests; do printf "  %s:\n    if: \${{ !contains(fromJSON(needs.changes.outputs.reuse), '%s') }}\n" "$job" "$job"; done >"$G/.github/workflows/ci.yml"
echo a >"$G/a"; echo a >"$G/sss.ref"
g add a sss.ref .github/workflows/ci.yml; g commit -q -m base
g checkout -q -b pull; echo b >"$G/a"; g commit -q -am work; HEAD_SHA=$(git -C "$G" rev-parse HEAD)
g checkout -q main; g merge -q --no-ff -m "GitHub's merge" pull; TESTED=$(git -C "$G" rev-parse HEAD); TREE=$(git -C "$G" rev-parse 'HEAD^{tree}')
g reset -q --hard HEAD^; g merge -q --no-ff -m "the merge on main" pull; MERGED=$(git -C "$G" rev-parse HEAD)

mkdir -p "$T/bin"
cat >"$T/bin/gh" <<'EOF'
#!/usr/bin/env bash
echo "$2" >>"$STUB/calls"
case $2 in
"repos/o/r/actions/workflows/ci.yml/runs?event=pull_request&head_sha=$HEAD_SHA&per_page=1") f=runs ;;
"repos/o/r/actions/workflows/ci.yml/runs?branch=main&head_sha=$MERGED&status=success&per_page=20") f=main ;;
"repos/o/r/actions/workflows/ci.yml/runs?branch=main&status=completed&per_page=100") f=done ;;
repos/o/r/git/commits/*) f=commit.${2##*/} ;;
"repos/o/r/actions/runs/"*"/jobs?filter=latest&per_page=100") f=${2#*/runs/}; f=jobs.${f%%/*} ;;
*) f=none ;;
esac
# as gh does: the answer of an error goes to stdout too
[ -f "$STUB/$f" ] || { echo '{"message":"Not Found","status":"404"}'; echo "gh: Not Found (HTTP 404)" >&2; exit 1; }
cat "$STUB/$f"
EOF
printf '#!/bin/sh\nexit 0\n' >"$T/bin/sleep"
chmod +x "$T/bin/gh" "$T/bin/sleep"
export STUB=$T/stubs PATH=$T/bin:$PATH HEAD_SHA MERGED GITHUB_REPOSITORY=o/r GITHUB_STEP_SUMMARY=$T/summary
unset GH

run_json() { # ID EVENT HEAD-SHA TESTED-COMMIT REF
    jq -n --argjson id "$1" --arg event "$2" --arg sha "$3" --arg tested "$4" --arg ref "$5" '{id: $id, event: $event, head_sha: $sha, head_branch: "x",
        path: ".github/workflows/ci.yml", status: "completed", conclusion: "success", run_attempt: 1, head_repository: {full_name: "o/r"},
        referenced_workflows: [{path: "o/r/.github/workflows/sss-web.yml@\($tested)", sha: $tested, ref: $ref}]}'
}
jobs_json() { jq -Rn '[inputs | split("|") | {name: .[0], conclusion: .[1], status: "completed", run_attempt: 1}] | {total_count: length, jobs: .}' <<<"$1"; }
fresh() { # the answers as recorded
    rm -rf "$STUB"; mkdir -p "$STUB"
    jq -n --argjson run "$(run_json 7 pull_request "$HEAD_SHA" "$TESTED" refs/pull/3/merge)" '{total_count: 1, workflow_runs: [$run]}' >"$STUB/runs"
    jq -n --arg tree "$TREE" '{tree: {sha: $tree}}' | tee "$STUB/commit.$TESTED" >"$STUB/commit.$MERGED"
    jobs_json "$JOBS" >"$STUB/jobs.7"
    main 8 push "$ALL"
    net "20 success schedule 60 30"
}
ALL=${JOBS/ios|skipped/ios|success}
left=$(sed -E "/^($site|All checks pass)( .*)?\|/!s/\|.*/|skipped/" <<<"$JOBS")
net() { # "ID CONCLUSION EVENT BEGAN ENDED"...: main's finished runs, newest first, in minutes ago; every job passed
    printf '%s\n' "$@" | jq -Rn '[inputs | split(" ") | {id: (.[0] | tonumber), conclusion: .[1], event: .[2], status: "completed",
        created_at: (now - (.[3] | tonumber) * 60 | floor | todate), updated_at: (now - (.[4] | tonumber) * 60 | floor | todate)}]
        | {total_count: length, workflow_runs: .}' >"$STUB/done"
    for r in "$@"; do jobs_json "$ALL" >"$STUB/jobs.${r%% *}"; done
}
without_tests() { jobs_json "$left" >"$STUB/jobs.$1"; }
fails() { change "jobs.$1" "(.jobs[] | select(.name == \"$2\" or .name == \"All checks pass\")).conclusion = \"failure\""; } # ID JOB
main() { # ID EVENT JOBS: the one run on main
    jq -n --argjson run "$(run_json "$1" "$2" "$MERGED" "$MERGED" refs/heads/main)" '{total_count: 1, workflow_runs: [$run]}' >"$STUB/main"
    jobs_json "$3" >"$STUB/jobs.$1"
}
change() { jq "$2" "$STUB/$1" >"$T/changed" && mv "$T/changed" "$STUB/$1"; } # ANSWER JQ-PROGRAM
call() { # EVENT [REF]
    rm -f "$T/summary" "$STUB/calls"
    (cd "$G" && GITHUB_REF=${2:-refs/heads/main} "$SCRIPT" "$1") </dev/null >"$T/out" 2>"$T/err"
}
list() { tr ' ' '\n' | grep . | jq -Rnc '[inputs]'; }
gives() { # MODE JOBS TEXT-OF-THE-SUMMARY
    [ "$(sed -n 1p "$T/out")" = "mode=$1" ] && [ "$(wc -l <"$T/out")" -eq 2 ] &&
        [ "$(sed -n 's/^reuse=//p' "$T/out" | jq -c sort)" = "$(list <<<"$2" | jq -c sort)" ] &&
        grep -qF -- "$3" "$T/err" && { [ ! -e "$T/summary" ] || grep -qF -- "$3" "$T/summary"; }
}
full() { gives full "" "$1" && [ -s "$T/summary" ]; }
most=$(grep -vxE 'ios|sss-http' <<<"$tests")

# a push to main
fresh; call push
gives reuse "$most" "Besides the site's jobs this run has: ios, sss-http." && grep -qF "actions/runs/7)" "$T/summary" && grep -qF "$TREE" "$T/summary"
ok "push: the same files: ios, which the pull request left out, and sss-http, which it needs, run; the summary names the run" $?
! grep -qE "\"($site)\"" "$T/out"; ok "push: no job of the site is left out" $?
"$ROOT/scripts/ci-gate.sh" --reused "$(sed -n 's/^reuse=//p' "$T/out")" web=skipped build-test=skipped ios=success >/dev/null &&
    ! "$ROOT/scripts/ci-gate.sh" --reused "$(sed -n 's/^reuse=//p' "$T/out")" web=skipped ios=skipped >/dev/null
ok "push: the gate reads the list" $?
fresh; jobs_json "${JOBS/ios|skipped/ios|success}" >"$STUB/jobs.7"; call push
gives reuse "$tests" "this run has: no other."
ok "push: the same files and every job passed: no test runs" $?
fresh; change runs '.workflow_runs[0].run_attempt = 2'; change jobs.7 '.jobs[].run_attempt = 2'; call push
gives reuse "$most" "run [7]"
ok "push: a second attempt that passed counts" $?
for result in failure cancelled timed_out startup_failure action_required null; do
    fresh; change jobs.7 "(.jobs[] | select(.name == \"windows (cases)\")).conclusion = $(jq -Rn --arg r "$result" 'if $r == "null" then null else $r end')"; call push
    full "windows ($result)"
    ok "push: a job of a matrix ended with $result" $?
done
fresh; change jobs.7 '.jobs |= map(select(.name != "android")) | .total_count -= 1'; call push
full "android (missing)"
ok "push: a job is missing" $?
fresh; change jobs.7 '.jobs |= map(select(.name != "All checks pass")) | .total_count -= 1'; call push
full "no All checks pass"
ok "push: the gate is missing" $?
fresh; change jobs.7 '(.jobs[] | select(.name == "All checks pass")).conclusion = "skipped"'; call push
full "no All checks pass"
ok "push: the gate was skipped" $?
fresh; change jobs.7 '.total_count = 162'; call push
full "the jobs of run"
ok "push: not every job is on the page" $?
fresh; change jobs.7 '(.jobs[] | select(.name == "wasm (jspi, split)")).conclusion = "skipped"'; call push
gives reuse "$(grep -vx wasm <<<"$most")" "this run has: ios, sss-http, wasm."
ok "push: a matrix of which one job was skipped runs" $?
for change in 'ended with failure|.conclusion = "failure"' 'ended with cancelled|.conclusion = "cancelled"' \
    'is not finished|.status = "in_progress" | .conclusion = null' 'is not finished|.status = "queued"'; do
    fresh; change runs ".workflow_runs[0] |= (${change#*|})"; call push
    full "actions/runs/7) ${change%%|*}"
    ok "push: the run ${change%%|*}: ${change#*|}" $?
done
fresh; change runs '.workflow_runs[0].path = ".github/workflows/other.yml"'; call push
full "is one of .github/workflows/other.yml"
ok "push: a run of another workflow" $?
fresh; change runs '.workflow_runs[0].head_repository.full_name = "fork/r"'; call push
full "is from fork/r"
ok "push: a run from a fork" $?
fresh; change "commit.$TESTED" '.tree.sha = "4b825dc642cb6eb9a060e54bf8d69288fbee4904"'; call push
full "tested other files"
ok "push: the run tested another tree, although it is of the merged head" $?
fresh; change runs '.workflow_runs[0].referenced_workflows = []'; call push
full "does not say which commit"
ok "push: the run does not name the commit it tested" $?
fresh; change runs '.workflow_runs[0].referenced_workflows[0].ref = "refs/heads/x"'; call push
full "does not say which commit"
ok "push: the commit is not GitHub's merge of the pull request" $?
fresh; echo '{"total_count": 0, "workflow_runs": []}' >"$STUB/runs"; call push
full "no ci run of a pull request"
ok "push: the merged head has no run, as after a run of another branch" $?
for answer in runs "commit.$TESTED" jobs.7; do
    fresh; rm "$STUB/$answer"; call push
    full "read" && [ "$(sort "$STUB/calls" | uniq -c | sort -rn | awk 'NR == 1 { print $1 }')" -eq 3 ]
    ok "push: GitHub does not answer for $answer, after three attempts" $?
    for text in "" "<html>" "{}" "null"; do
        fresh; echo "$text" >"$STUB/$answer"; call push
        full ""
        ok "push: the answer for $answer is '$text'" $?
    done
done
fresh; call push refs/heads/x
full "refs/heads/x is not main" && [ ! -e "$STUB/calls" ]
ok "push: another branch" $?
fresh; g checkout -q --detach pull; call push
full "HEAD is no merge commit"
ok "push: no merge commit" $?
g checkout -q --detach main; echo c >"$G/.github/workflows/ci.yml"; g commit -q --amend -a -m "changed workflow"; fresh; call push
full "names no job"
ok "push: a workflow without the conditions" $?
g checkout -q --detach main; echo '# changed' >>"$G/.github/workflows/ci.yml"; g commit -q --amend -a -m "changed workflow"; fresh; call push
full "tested other files"
ok "push: a changed workflow file" $?
g checkout -q -B ref main^; echo b >"$G/sss.ref"; g commit -q -am ref; REF_SHA=$(git -C "$G" rev-parse HEAD)
g checkout -q --detach main^; g merge -q --no-ff -m "the merge on main" ref; fresh; HEAD_SHA=$REF_SHA call push
full "the caches for pull requests have to be made again: sss.ref"
ok "push: a change of what the caches are made from" $?
g checkout -q -B ref-moved main^; g mv sss.ref moved; g commit -q -m moved; REF_SHA=$(git -C "$G" rev-parse HEAD)
g checkout -q --detach main^; g merge -q --no-ff -m "the merge on main" ref-moved; fresh; HEAD_SHA=$REF_SHA call push
full "the caches for pull requests have to be made again: sss.ref"
ok "push: a file that the caches are made from is moved elsewhere" $?
g checkout -q -B pin main^; mkdir -p "$G/tools/firefox"; echo b >"$G/tools/firefox/firefox.ref"; g add tools/firefox/firefox.ref; g commit -q -m pin; REF_SHA=$(git -C "$G" rev-parse HEAD)
g checkout -q --detach main^; g merge -q --no-ff -m "the merge on main" pin
HEAD_SHA=$REF_SHA fresh; change "commit.$TESTED" ".tree.sha = \"$(git -C "$G" rev-parse 'HEAD^{tree}')\""; HEAD_SHA=$REF_SHA call push
gives reuse "$most" "run [7]"
ok "push: a changed pin that no cache is made from" $?
g checkout -q main

# the net: main's last run with every job
day=1440
fresh; net "22 success push 10 5" "21 failure push 40 30" "20 success schedule 600 560"; without_tests 22; without_tests 21; fails 21 site; call push
gives reuse "$most" "run [7]"
ok "net: runs without the tests, red ones too, do not count, and the green daily run behind them does" $?
fresh; fails 20 "windows (cases)"; change done '.workflow_runs[0].conclusion = "failure"'; call push
full "the last complete run of main, [20](https://github.com/o/r/actions/runs/20), is not green"
ok "net: after a red daily run every job runs" $?
for event in push workflow_dispatch; do
    fresh; net "21 failure $event 50 20" "20 success schedule 600 560"; fails 21 ios; call push
    full "[21](https://github.com/o/r/actions/runs/21), is not green"
    ok "net: so it does after a red complete $event run" $?
done
fresh; net "22 success push 10 5" "21 failure schedule 60 30" "20 success push 600 560"; without_tests 22; fails 21 ios; call push
full "[21]"
ok "net: a green run without the tests does not end a red one" $?
fresh; net "22 success push 20 5" "21 failure schedule 60 30"; fails 21 ios; call push
gives reuse "$most" ""
ok "net: a green run with every job does" $?
fresh; net "22 success push 50 20" "21 failure schedule 60 30"; fails 21 ios; call push
full "[21]"
ok "net: not if it began before the red one ended" $?
fresh; net "21 failure schedule 60 58" "20 success push 600 560"; jobs_json "$(sed -E 's/^changes\|.*/changes|failure/' <<<"$left")" >"$STUB/jobs.21"; call push
full "[21]"
ok "net: a run whose job changes failed tested nothing, and is not green" $?
fresh; net "21 cancelled schedule 60 30" "20 success push 600 560"; change jobs.21 '(.jobs[] | select(.name == "ios")).conclusion = "cancelled"'; call push
full "[21]"
ok "net: a cancelled one is not green" $?
for result in skipped missing; do
    fresh; change jobs.20 "if \"$result\" == \"missing\" then .jobs |= map(select(.name != \"All checks pass\")) | .total_count -= 1
        else (.jobs[] | select(.name == \"ios\")).conclusion = \"skipped\" end"; call push
    full "[20]"
    ok "net: nor one in which a job or the gate is $result" $?
done
fresh; change done '.workflow_runs[0].conclusion = "failure"'; change jobs.20 '(.jobs[] | select(.name == "site")).conclusion = "failure"'; call push
full "[20]"
ok "net: nor one in which every test passed and the site failed" $?
fresh; change jobs.20 '.jobs |= map(select(.name != "android")) | .total_count -= 1'; call push
gives reuse "$most" ""
ok "net: a job that is new since that run does not matter" $?
fresh; net "20 success schedule $((2 * day - 10)) $((2 * day - 40))"; call push
gives reuse "$most" ""
ok "net: a complete run of almost two days ago" $?
fresh; net "20 success schedule $((2 * day + 10)) $((2 * day - 40))"; call push
full "main has had no complete run for two days"
ok "net: an older one is too old" $?
fresh; net "21 success push 10 5"; without_tests 21; call push
full "no complete run"
ok "net: there is no complete run" $?
fresh; net "21 success pull_request 10 5"; call push
full "no complete run"
ok "net: a pull request's run from a fork's branch main is not main's" $?
for answer in done jobs.20; do
    fresh; rm "$STUB/$answer"; call push
    full "cannot be read" && [ "$(sort "$STUB/calls" | uniq -c | sort -rn | awk 'NR == 1 { print $1 }')" -eq 3 ]
    ok "net: GitHub does not answer for $answer, after three attempts" $?
    for text in "" "<html>" "{}" "null"; do
        fresh; echo "$text" >"$STUB/$answer"; call push
        full ""
        ok "net: the answer for $answer is '$text'" $?
    done
done

# the daily run
fresh; call schedule
gives site "$tests" "run [8](https://github.com/o/r/actions/runs/8) has tested this commit with every job"
ok "daily: main has a complete green run of this commit: the site's jobs only" $?
for event in schedule workflow_dispatch; do
    fresh; main 9 $event "${JOBS/ios|skipped/ios|success}"; call schedule
    gives site "$tests" "run [9]"
    ok "daily: so does a complete $event run" $?
done
# as run 52433324687, a push to main: ios failed in the first attempt and passed in the second
fresh; change main '.workflow_runs[0].run_attempt = 2'; change jobs.8 '.jobs[].run_attempt = 2'; call schedule
gives site "$tests" "run [8]"
ok "daily: a run that passed in its second attempt is complete" $?
change jobs.8 '(.jobs[] | select(.name == "ios" or .name == "All checks pass")).conclusion = "failure"'; call schedule
full "no run on main"
ok "daily: its last attempt has a failed job" $?
fresh; main 8 push "$JOBS"; call schedule
full "no run on main has tested $MERGED with every job"
ok "daily: the run on main left out a job" $?
fresh; main 8 pull_request "${JOBS/ios|skipped/ios|success}"; call schedule
full "no run on main"
ok "daily: a pull request's run is none on main" $?
fresh; jq -s '{workflow_runs: map(.workflow_runs[0])}' "$STUB/main" "$STUB/main" >"$T/two" && mv "$T/two" "$STUB/main"
change main '.workflow_runs[0].id = 6'; jobs_json "$JOBS" >"$STUB/jobs.6"; call schedule
gives site "$tests" "run [8]"
ok "daily: a complete run behind an incomplete one" $?
fresh; echo '{"total_count": 0, "workflow_runs": []}' >"$STUB/main"; call schedule
full "no run on main"
ok "daily: main has changed since its last run" $?
fresh; rm "$STUB/main"; call schedule
full "cannot be read"
ok "daily: GitHub does not answer" $?

# the others
fresh; call pull_request refs/pull/3/merge
gives full "" "event pull_request" && [ ! -e "$STUB/calls" ] && [ ! -e "$T/summary" ]
ok "a pull request: every job, and nothing is asked" $?
fresh; call workflow_dispatch
full "event workflow_dispatch" && [ ! -e "$STUB/calls" ]
ok "a manual run: every job" $?
"$SCRIPT" </dev/null >/dev/null 2>&1; [ $? -eq 2 ]; ok "a wrong call" $?

finish
