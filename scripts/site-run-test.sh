#!/usr/bin/env bash
# Tests of scripts/site-run.sh and scripts/sss-behind.sh (docs/adr/1773-*.md) with a stub for gh: when the
# site's jobs run and publish, by event, by what a pull request changes and by what is published already; and
# when the published SSS counts as behind its master. The pull request cases use a scratch repository with a
# merge commit like the one actions/checkout checks out. No network.
set -uo pipefail

ROOT=$(cd "$(dirname "$0")/.." && pwd -P)
T=$(mktemp -d)
trap 'rm -rf "$T"' EXIT
fail=0
ok() { # NAME CONDITION-STATUS
    if [ "$2" -eq 0 ]; then echo "ok   $1"; else echo "FAIL $1"; cat "$T/out" "$T/err" "$T/summary" 2>/dev/null | head -n 12; fail=$((fail + 1)); fi
}
has() { grep -qF -- "$2" "$1"; }
finish() {
    [ "$fail" -eq 0 ] || { echo "site-run-test: $fail failed" >&2; exit 1; }
    echo "site-run-test: ok"
    exit 0
}
HERE=1111111111111111111111111111111111111111
GREEN=2222222222222222222222222222222222222222
LAST=4444444444444444444444444444444444444444

# gh api PATH ...: the answers are files; without one it fails as gh does
mkdir -p "$T/bin" "$T/stubs"
cat >"$T/bin/gh" <<'EOF'
#!/usr/bin/env bash
echo "$2" >>"$STUB/calls"
case $2 in
repos/o/r/actions/workflows/ci.yml/runs\?head_sha=1111111111111111111111111111111111111111\&event=push\&per_page=1) f=run ;;
repos/o/r/contents/apps.json\?ref=gh-pages) f=there ;;
repos/s/s/actions/workflows/build.yml/runs\?branch=master\&event=push\&per_page=100) f=builds ;;
*) f=none ;;
esac
[ -f "$STUB/$f" ] || { echo "gh: HTTP 403" >&2; exit 1; }
cat "$STUB/$f"
EOF
printf '#!/bin/sh\nexit 0\n' >"$T/bin/sleep"
chmod +x "$T/bin/gh" "$T/bin/sleep"
export STUB=$T/stubs PATH=$T/bin:$PATH GITHUB_REPOSITORY=o/r GITHUB_SHA=$HERE SSS_REPO=s/s GITHUB_STEP_SUMMARY=$T/summary
unset GH NOW

call() { # SCRIPT ARGS...: status in $got
    rm -f "$T/summary" "$STUB/calls"
    got=0
    "$ROOT/scripts/$1" "${@:2}" </dev/null >"$T/out" 2>"$T/err" || got=$?
}
gives() { [ "$got" -eq 0 ] && [ "$(cat "$T/out")" = "$(printf 'build=%s\npublish=%s' "$1" "$2")" ]; }

for event in push workflow_dispatch; do
    call site-run.sh $event "$GREEN $LAST"
    gives true true && [ ! -e "$STUB/calls" ]
    ok "run: $event builds and publishes, and asks nothing" $?
done

# the daily run
echo "completed success" >"$STUB/run"; echo "$HERE $GREEN" >"$STUB/there"
call site-run.sh schedule "$GREEN $LAST"
gives false false && has "$T/summary" "is not built: the published site is from $HERE and has SSS at $GREEN"
ok "run: daily, nothing has changed: nothing is built, and the summary says so" $?
echo "$HERE $LAST" >"$STUB/there"
call site-run.sh schedule "$GREEN $LAST"
gives true true && [ ! -e "$T/summary" ]
ok "run: daily, a new SSS" $?
for run in "completed failure" "in_progress none"; do
    echo "$run" >"$STUB/run"
    call site-run.sh schedule "$GREEN $LAST"
    gives true true
    ok "run: daily, a new SSS on a commit that is published already, its push run '$run'" $?
done
echo "$HERE " >"$STUB/there"
call site-run.sh schedule "$GREEN"
gives true true
ok "run: daily, the published SSS has no record: built" $?
echo "completed success" >"$STUB/run"
echo "$LAST $GREEN" >"$STUB/there"
call site-run.sh schedule "$GREEN"
gives true true
ok "run: daily, a new commit here that no run has deployed" $?
for there in "" " $GREEN" "<html>"; do
    echo "$there" >"$STUB/there"
    call site-run.sh schedule "$GREEN"
    gives true true
    ok "run: daily, the published record is '$there': built" $?
done
rm "$STUB/there"
call site-run.sh schedule "$GREEN"
gives true true
ok "run: daily, the published record cannot be read: built" $?
for run in "in_progress none" "queued none"; do
    echo "$run" >"$STUB/run"
    call site-run.sh schedule "$GREEN"
    gives false false && has "$T/summary" "is not finished" && ! has "$T/err" "::warning"
    ok "run: daily, the push run is '$run': left to it" $?
done
for run in "completed failure" "completed cancelled" "completed timed_out" "none none"; do
    echo "$run" >"$STUB/run"
    call site-run.sh schedule "$GREEN"
    gives false false && has "$T/err" "::warning"
    ok "run: daily, the push run is '$run': not published, with a warning" $?
done
rm "$STUB/run"
call site-run.sh schedule "$GREEN"
[ "$got" -eq 1 ] && [ ! -s "$T/out" ] && [ "$(grep -c "workflows/ci.yml" "$STUB/calls")" -eq 3 ]
ok "run: daily, the push run cannot be read, after three attempts: fails" $?

# pull requests
matches() { printf '%s\n' "$@" | "$ROOT/scripts/site-run.sh" --match >/dev/null; }
for p in scripts/sss-publish.sh scripts/sss-published.sh scripts/site-run.sh scripts/fetch-sss.sh scripts/sss-web.sh \
    scripts/sss-web-check.sh scripts/sss-game.sh scripts/web-site.sh scripts/web-site-test.sh scripts/web-build.sh \
    scripts/web-runtime-link.sh scripts/web-serve.py scripts/web-app.sh scripts/apps-check.sh scripts/app-pin.sh \
    scripts/dev.sh scripts/web-test.mjs apps/apps.json apps/gallery/gallery.js runtime/backends/browser/page.js \
    .github/workflows/ci.yml .github/workflows/sss-web.yml sss.ref Makefile; do
    [ -e "$ROOT/$p" ] && matches "$p"
    ok "paths: $p is there and part of the publishing" $?
done
for p in README.md docs/adr/1773-x.md compiler/src/emit.c scripts/conformance.sh scripts/sss-publish-test.sh .github/workflows/oracle.yml; do
    ! matches "$p"
    ok "paths: $p is not" $?
done
G=$T/repo
g() { git -C "$G" -c user.name=t -c user.email=t@t -c commit.gpgsign=false "$@" >/dev/null 2>&1; }
mkdir -p "$G/scripts"
git init -q "$G"
g checkout -q -B main
echo a >"$G/README.md"; echo a >"$G/Makefile"; echo a >"$G/scripts/web-site.sh"
g add README.md Makefile scripts/web-site.sh
g commit -q -m base
g checkout -q -b docs; echo b >"$G/README.md"; g commit -q -am docs
g checkout -q -b site main; echo b >"$G/scripts/web-site.sh"; g commit -q -am site
g checkout -q main; echo c >"$G/Makefile"; g commit -q -am main-moved
pull() { # BRANCH: the decision on its merge commit
    g checkout -q --detach main
    g merge -q --no-ff --no-edit "$1"
    cd "$G" || exit 2
    call site-run.sh pull_request "$LAST"
    cd "$ROOT" || exit 2
}
pull docs
gives true false && [ ! -e "$STUB/calls" ]
ok "run: a pull request that changes nothing of the publishing, main's own change not counted" $?
pull site
gives true test && has "$T/err" "scripts/web-site.sh"
ok "run: a pull request that changes the publishing tests it" $?
g checkout -q main
cd "$G" && call site-run.sh pull_request "$LAST"; cd "$ROOT" || exit 2
gives true test
ok "run: no merge commit: tested" $?
call site-run.sh schedule
[ "$got" -eq 2 ] && [ ! -s "$T/out" ]
ok "run: a wrong call" $?

command -v jq >/dev/null 2>&1 || { echo "skip behind: jq is not installed"; finish; }

export NOW=1800000000
DAY=86400
runs() { # "SHA CONCLUSION AGE-IN-DAYS"...: newest first; each takes 600 s
    printf '%s\n' "$@" | jq -Rn --argjson now $NOW --argjson day $DAY '{workflow_runs: [inputs | split(" ") | {head_sha: .[0],
        conclusion: (if .[1] == "-" then null else .[1] end), created_at: ($now - (.[2] | tonumber) * $day - 600 | todate),
        updated_at: ($now - (.[2] | tonumber) * $day | todate)}]}' >"$STUB/builds"
}
site() { echo "{\"apps\": [{\"name\": \"a\"}, {\"name\": \"sss\", \"built\": {\"commit\": \"$1\"}}]}" >"$STUB/there"; }
fine() { [ "$got" -eq 0 ] && ! has "$T/out" "::" && [ ! -e "$T/summary" ]; }
red() { [ "$got" -eq 1 ] && has "$T/out" "::error title=$1::" && has "$T/summary" "**$1:**"; }
site $GREEN; runs "$GREEN success 30"
call sss-behind.sh
fine
ok "behind: the newest green commit is published, however old it is" $?
site $LAST; runs "$GREEN success 1" "$LAST success 5"
call sss-behind.sh
fine
ok "behind: another one is, for one day" $?
runs "$GREEN success 3" "$LAST success 5"
call sss-behind.sh
red "SSS's master is not published" && has "$T/out" "$LAST. $GREEN" && has "$T/out" "3 days"
ok "behind: another one is, for three days: red, with both commits" $?
site $GREEN; runs "$HERE failure 1" "$GREEN success 9"
call sss-behind.sh
fine
ok "behind: master is red for one day" $?
runs "$HERE - 0" "$LAST failure 3" "$GREEN success 9"
call sss-behind.sh
red "SSS's master is red" && has "$T/out" "2 push(es) after $GREEN" && ! has "$T/out" "not published"
ok "behind: master is red for three days, with a newer push: red" $?
site $LAST; runs "$LAST failure 1" "$GREEN success 9"
call sss-behind.sh
fine
ok "behind: the published commit is newer than the green one: not behind" $?
site $LAST; runs "$HERE failure 4" "$GREEN success 9" "$LAST success 10"
call sss-behind.sh
red "SSS's master is red" && has "$T/out" "::error title=SSS's master is not published::"
ok "behind: both" $?
runs "$HERE failure 4" "$LAST failure 9"
call sss-behind.sh
red "SSS's master is red"
ok "behind: no green commit at all: red" $?
for bad in '{"workflow_runs": []}' '<html>' '{}'; do
    echo "$bad" >"$STUB/builds"
    call sss-behind.sh
    [ "$got" -eq 1 ] && has "$T/out" "::error"
    ok "behind: the runs are '$bad': red" $?
done
rm "$STUB/builds"
call sss-behind.sh
red "SSS not checked" && [ "$(wc -l <"$STUB/calls")" -eq 3 ]
ok "behind: the runs cannot be read, after three attempts: red" $?
site master; runs "$GREEN success 1"
call sss-behind.sh
red "SSS not checked"
ok "behind: the published record names no commit: red" $?

finish
