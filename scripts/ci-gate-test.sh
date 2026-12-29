#!/usr/bin/env bash
# Tests of scripts/ci-gate.sh and scripts/ci-ios-paths.sh: a skipped ios job
# passes the gate only when the change filter said it need not run, and the
# filter runs ios off pull requests, on train branches and whenever an iOS path
# changed. The git cases use a scratch repository with a merge commit like the
# one actions/checkout checks out for a pull request. Then ci.yml itself: on the daily run that refreshes the site its
# jobs run and no other, and a run from another cron line has every job (docs/adr/1773-*.md). No network is used.
set -uo pipefail

ROOT=$(cd "$(dirname "$0")/.." && pwd -P)
GATE=$ROOT/scripts/ci-gate.sh
PATHS=$ROOT/scripts/ci-ios-paths.sh
T=$(mktemp -d)
trap 'rm -rf "$T"' EXIT
fail=0
check() { # NAME CONDITION-EXIT-STATUS
    if [ "$2" -eq 0 ]; then echo "ok   $1"; else echo "FAIL $1"; fail=$((fail + 1)); fi
}
status() { # EXPECTED-STATUS COMMAND...: 0 if the command exits with that status
    local want=$1
    shift
    "$@" </dev/null >"$T/out" 2>&1
    [ $? -eq "$want" ]
}

# The gate.
status 0 "$GATE" build-test=success ios=success; check "gate: every job succeeded" $?
status 1 "$GATE" build-test=success ios=skipped; check "gate: a skipped job fails without a filter" $?
status 0 "$GATE" --filtered ios=false changes=success ios=skipped; check "gate: ios skipped by its filter passes" $?
grep -q "^ok   ios .*skipped" "$T/out"; check "gate: the filtered skip is reported as ok" $?
status 1 "$GATE" --filtered ios=true changes=success ios=skipped; check "gate: ios skipped while its filter said run fails" $?
status 0 "$GATE" --filtered ios=true changes=success ios=success; check "gate: ios run by its filter passes" $?
status 1 "$GATE" --filtered ios=false changes=success ios=failure; check "gate: a failed ios fails whatever its filter said" $?
status 1 "$GATE" --filtered ios=false changes=success ios=cancelled; check "gate: a cancelled ios fails whatever its filter said" $?
status 1 "$GATE" --filtered ios=false changes=success ios=skipped portability=skipped
check "gate: the filter excuses only the job it names" $?
status 1 "$GATE" --filtered ios=false changes=failure ios=skipped; check "gate: a failed filter job fails" $?
status 2 "$GATE" --filtered ios= changes=success ios=skipped; check "gate: an empty filter decision is an error" $?
status 2 "$GATE" --filtered ios=maybe changes=success ios=skipped; check "gate: a filter decision other than true/false is an error" $?
status 2 "$GATE" --filtered ios=false build-test=success; check "gate: a filter for a job with no result is an error" $?
status 2 "$GATE"; check "gate: no arguments is an error" $?

# The path filter's list.
match() { printf '%s\n' "$@" | "$PATHS" --match >/dev/null; }
for p in runtime/backends/sdl2/sdl2.c runtime/backends/sdl2/ios_main.c runtime/backends/thread/qbrt_thread.c \
    runtime/backends/headless/headless.c runtime/core/qbrt_host.c runtime/core/qbrt_entry.c runtime/platform.h \
    runtime/tests/ios/probe.bas scripts/ios-build.sh scripts/ios-sim-test.sh scripts/macos-ios-deps.sh \
    scripts/sss-playthrough.sh scripts/sss-game.sh scripts/fetch-sss.sh conformance/sss-game/milestones/x.log \
    sss.ref tools/ios/x .github/actions/sss/action.yml .github/workflows/ci.yml Makefile; do
    match "$p"; check "filter: $p affects iOS" $?
done
for p in compiler/src/emit.c runtime/core/qbrt_print.c runtime/backends/libretro/libretro.c conformance/x.bas \
    docs/adr/1307-x.md README.md scripts/conformance.sh .github/workflows/oracle.yml runtime/tests/x.c; do
    if match "$p"; then false; else true; fi
    check "filter: $p does not affect iOS" $?
done
match docs/x.md runtime/platform.h; check "filter: one iOS path among others is enough" $?

# The decision, by event and branch.
status 0 "$PATHS" push ""; grep -qx "ios=true" "$T/out"; check "decide: a push runs ios" $?
status 0 "$PATHS" workflow_dispatch ""; grep -qx "ios=true" "$T/out"; check "decide: a manual run runs ios" $?
status 0 "$PATHS" schedule ""; grep -qx "ios=true" "$T/out"; check "decide: a scheduled run runs ios" $?
status 0 "$PATHS" pull_request train/42; grep -qx "ios=true" "$T/out"; check "decide: a train branch runs ios" $?

# The decision on a pull request's merge commit, as actions/checkout leaves it.
R=$T/repo
g() { git -C "$R" -c user.name=t -c user.email=t@t -c commit.gpgsign=false "$@" >/dev/null 2>&1; }
mkdir -p "$R/docs" "$R/runtime"
git init -q -b main "$R" 2>/dev/null || git init -q "$R"
g checkout -q -B main
echo a >"$R/docs/a.md"
echo a >"$R/runtime/platform.h"
g add -A
g commit -q -m base
g checkout -q -b docs-only
echo b >"$R/docs/a.md"
g commit -q -am docs
g checkout -q -b ios-change main
echo b >"$R/runtime/platform.h"
g commit -q -am platform
# main moves on with an iOS path of its own, which a pull request's diff must not count
g checkout -q main
echo c >"$R/Makefile"
g add -A
g commit -q -m main-moved
decide_on() { # BRANCH: the decision for a pull request of BRANCH into main
    g checkout -q --detach main
    g merge -q --no-ff --no-edit "$1"
    (cd "$R" && GITHUB_OUTPUT="$T/gh-output" "$PATHS" pull_request "$1") </dev/null >"$T/out" 2>&1
}
: >"$T/gh-output"
decide_on docs-only; grep -qx "ios=false" "$T/out"
check "decide: a docs-only pull request skips ios, main's own Makefile change not counted" $?
grep -qx "ios=false" "$T/gh-output"; check "decide: the decision goes to GITHUB_OUTPUT" $?
decide_on ios-change; grep -qx "ios=true" "$T/out"; check "decide: a pull request changing runtime/platform.h runs ios" $?
g checkout -q main
(cd "$R" && "$PATHS" pull_request docs-only) </dev/null >"$T/out" 2>&1
grep -qx "ios=true" "$T/out"; check "decide: no merge commit runs ios" $?
(cd "$R" && "$PATHS" pull_request docs-only no-such-rev HEAD) </dev/null >"$T/out" 2>&1
grep -qx "ios=true" "$T/out"; check "decide: a failed diff runs ios" $?

# The daily run. A job is off when its condition says so, or when a job that it needs is off and its own
# condition does not ask for more than that. Prints the names of the jobs that are on.
daily() { # WORKFLOW [CRON]: the jobs of a run from that cron line, the site's refresh without one
    awk -v cron="${2:-23 9 * * *}" '
        /^jobs:/ { jobs = 1; next }
        !jobs { next }
        /^  [a-z0-9-]+:$/ { job = $1; sub(/:$/, "", job); order[++n] = job; part = ""; next }
        /^    [a-z-]+:/ { part = $1 }
        part == "if:" { cond[job] = cond[job] " " $0 }
        part == "needs:" { line = $0; sub(/^ *(needs:|-)/, "", line); gsub(/[][,]/, " ", line); needs[job] = needs[job] " " line }
        END {
            for (i = 1; i <= n; i++) {
                j = order[i]
                off[j] = index(cond[j], "github.event.schedule != \047" cron "\047") ||
                    (cron != "23 9 * * *" && cond[j] !~ /\|\|/ && index(cond[j], "github.event.schedule == \04723 9 * * *\047")) || cond[j] ~ /^ *if: github\.event_name == .pull_request.$/
            }
            do {
                changed = 0
                for (i = 1; i <= n; i++) {
                    j = order[i]
                    if (off[j] || cond[j] ~ /always\(\)|cancelled\(\)|failure\(\)/) continue
                    m = split(needs[j], need, " ")
                    for (k = 1; k <= m; k++) if (off[need[k]]) { off[j] = 1; changed = 1 }
                }
            } while (changed)
            for (i = 1; i <= n; i++) if (!off[order[i]]) print order[i]
        }' "$1" | sort | tr '\n' ' '
}
CI=$ROOT/.github/workflows/ci.yml
SITE="pages site sss-behind sss-web-ref sss-web-reusable sss-web-reusable-check web-apps web-apps-list web-ide "
[ "$(daily "$CI")" = "$SITE" ]; check "daily run: the site's jobs and no other: $(daily "$CI")" $?
{ cat "$CI"; printf '\n  new-job:\n    runs-on: ubuntu-24.04\n'; } >"$T/ci.yml"
[ "$(daily "$T/ci.yml")" = "new-job $SITE" ]; check "daily run: a new job without the condition is found" $?
grep -qF -- '- cron: "23 9 * * *"' "$CI" && [ -z "$(grep -o "github\.event\.schedule [!=]= '[^']*'" "$CI" | grep -vF "'23 9 * * *'")" ]
check "daily run: every condition names the cron line of the refresh" $?
all=$(awk '/^jobs:/ { j = 1; next } j && /^  [a-z0-9-]+:$/ { sub(/:$/, "", $1); if ($1 != "sss-behind" && $1 != "pages-comment") print $1 }' "$CI" | sort | tr '\n' ' ')
[ "$(daily "$CI" "7 2 * * *")" = "$all" ]; check "another cron line: every job runs, but for the refresh's and the pull requests' own" $?

[ "$fail" -eq 0 ] || { echo "$fail ci-gate test(s) failed"; exit 1; }
echo "all ci-gate tests passed"
