#!/usr/bin/env bash
# Tests of scripts/sss-published.sh, scripts/sss-publish.sh and scripts/pages-order.sh (docs/adr/1773-*.md) with
# stubs for gh and for the scripts that fetch, build and test: which SSS commit a run publishes, that whatever
# fails on the way leaves the tested site in place with exit status 0 and a summary that says why, and that a
# run does not deploy over the site of a later one. No network, no build.
set -uo pipefail

ROOT=$(cd "$(dirname "$0")/.." && pwd -P)
mkdir -p "$ROOT/build" || exit 2
T=$(mktemp -d "$ROOT/build/sss-publish-test.XXXXXX") || exit 2
trap 'rm -rf "$T"' EXIT
fail=0
ok() { # NAME CONDITION-STATUS
    if [ "$2" -eq 0 ]; then echo "ok   $1"; else echo "FAIL $1"; head -n 5 "$T/out" "$T/summary" 2>/dev/null; fail=$((fail + 1)); fi
}
has() { grep -qF -- "$2" "$1"; }
PIN=1111111111111111111111111111111111111111
GREEN=2222222222222222222222222222222222222222
HEAD=3333333333333333333333333333333333333333

# a tree with the two scripts, a pin, and stubs for everything they call
mkdir -p "$T/tree/scripts" "$T/bin" || exit 2
cp "$ROOT/scripts/sss-published.sh" "$ROOT/scripts/sss-publish.sh" "$T/tree/scripts/" || exit 2
printf '# the pin\n%s\n' "$PIN" >"$T/tree/sss.ref"
# gh api PATH --jq EXPR: the answers are files; without one it fails as gh does
cat >"$T/bin/gh" <<'EOF'
#!/usr/bin/env bash
echo "$2" >>"$STUB/gh.calls"
case $2 in
*/actions/workflows/build.yml/runs?branch=master\&event=push\&status=success\&per_page=1) f=green ;;
*/commits/master) f=head ;;
*) f=none ;;
esac
[ -f "$STUB/$f" ] || { echo "gh: HTTP 403" >&2; exit 1; }
cat "$STUB/$f"
EOF
printf '#!/bin/sh\nexit 0\n' >"$T/bin/sleep"
# each step's script: records its call, fails when $STUB/fail names it
cat >"$T/stub" <<'EOF'
#!/usr/bin/env bash
me=$(basename "$0")
[ "$me" != dev.sh ] || me="dev.sh ${1##*/}"
[ "$me" != sss-web-check.sh ] || me="sss-web-check.sh $1"
echo "$me|$*|${SSS_COMMIT:-}|${SSS_DIR:-}|${QBOOSTER_DEV_TARGET:-}" >>"$STUB/calls"
! grep -qxF -- "$me" "$STUB/fail" 2>/dev/null || exit 1
if [ "$me" = web-site.sh ]; then
    [ "$1" = --out ] && mkdir -p "$2" && echo new >"$2/index.html"
fi
EOF
chmod +x "$T/bin/gh" "$T/bin/sleep" "$T/stub"
for s in fetch-sss.sh sss-web-check.sh dev.sh web-site.sh; do cp "$T/stub" "$T/tree/scripts/$s" || exit 2; done
export STUB=$T/stubs PATH=$T/bin:$PATH
unset GH SSS_REPO SSS_COMMIT SSS_DIR QBOOSTER_DEV_TARGET

published() { # EVENT: status in $got, output in out, summary in summary
    rm -f "$T/summary"
    got=0
    GITHUB_STEP_SUMMARY=$T/summary "$T/tree/scripts/sss-published.sh" "$1" </dev/null >"$T/out" 2>"$T/err" || got=$?
}
wants() { [ "$got" -eq 0 ] && [ "$(cat "$T/out")" = "$(printf 'sha=%s\npublished=%s' "$PIN" "$1")" ]; }

rm -rf "$STUB"; mkdir -p "$STUB"; echo $GREEN >"$STUB/green"; echo $GREEN >"$STUB/head"
published pull_request
wants $PIN && [ ! -e "$STUB/gh.calls" ] && [ ! -e "$T/summary" ]
ok "published: a pull request keeps the pin and asks nothing" $?
for event in push schedule workflow_dispatch; do
    published $event
    wants $GREEN && has "$T/summary" "${GREEN:0:12}" && has "$T/summary" "${PIN:0:12}" && ! has "$T/summary" "has none (yet)"
    ok "published: $event takes master's newest green commit" $?
done
echo $HEAD >"$STUB/head"
published push
wants $GREEN && has "$T/summary" "${HEAD:0:12}" && has "$T/summary" "has none (yet)"
ok "published: a head of master that is not green is named, and not taken" $?
rm "$STUB/head"
published push
wants $GREEN
ok "published: no answer for the head changes nothing" $?
rm "$STUB/green" "$STUB/gh.calls"
published push
wants $PIN && has "$T/summary" "no commit of" && has "$T/err" "::warning" && [ "$(wc -l <"$STUB/gh.calls")" -eq 3 ]
ok "published: no answer after three attempts: the pin, with a warning" $?
: >"$STUB/green"
published push
wants $PIN && has "$T/err" "::warning"
ok "published: no green commit: the pin" $?
echo '<html>' >"$STUB/green"
published push
wants $PIN
ok "published: an answer that is no commit: the pin" $?
echo junk >"$T/tree/sss.ref"
published push
[ "$got" -eq 1 ] && ! has "$T/out" "sha="
ok "published: an sss.ref without a commit fails" $?
printf '# the pin\n%s\n' "$PIN" >"$T/tree/sss.ref"

publish() { # ARGS...: a fresh tested site, then the script
    rm -rf "$T/tree/build" "$T/summary" "$STUB/calls"
    mkdir -p "$T/tree/build/site" && echo tested >"$T/tree/build/site/index.html"
    got=0
    GITHUB_STEP_SUMMARY=$T/summary "$T/tree/scripts/sss-publish.sh" "$@" </dev/null >"$T/out" 2>&1 || got=$?
}
site_is() { [ "$(cat "$T/tree/build/site/index.html")" = "$1" ]; }

rm -f "$STUB/fail"
publish $GREEN --pages build/web-apps
[ "$got" -eq 0 ] && site_is new && [ ! -e "$T/tree/build/site-published" ] && has "$T/summary" "SSS published: $GREEN of master" && ! has "$T/out" "::warning"
ok "publish: everything passes: the new site takes the place" $?
cat >"$T/want" <<EOF
fetch-sss.sh||$GREEN||
sss-web-check.sh --source|--source build/sss|||
dev.sh make|make TARGET=wasm web||$T/tree/build/sss|emscripten
sss-web-check.sh --site|--site build/web|||
web-site.sh|--out $T/tree/build/site-published --commit sss=$GREEN --pages build/web-apps sss=build/web|||
dev.sh web-site-test.sh|scripts/web-site-test.sh --sss site-published|||emscripten
EOF
diff "$T/want" "$STUB/calls" >"$T/out"
ok "publish: the steps, each with the commit it needs" $?
n=0
while IFS='|' read -r what _; do
    n=$((n + 1))
    echo "$what" >"$STUB/fail"
    publish $GREEN
    [ "$got" -eq 0 ] && site_is tested && has "$T/summary" "**SSS published: $PIN, the commit of sss.ref**, not $GREEN" &&
        has "$T/out" "::warning" && [ "$(wc -l <"$STUB/calls")" -eq $n ]
    ok "publish: $what fails: the tested site stays, exit 0, summary and warning" $?
done <"$T/want"
rm "$STUB/fail"
publish $PIN
[ "$got" -eq 0 ] && site_is tested && [ ! -e "$STUB/calls" ] && has "$T/summary" "SSS published: $PIN, the commit of sss.ref." && ! has "$T/out" "::warning"
ok "publish: the pin itself: nothing to build" $?
publish master
[ "$got" -eq 2 ] && site_is tested
ok "publish: not a commit SHA" $?
rm -rf "$T/tree/build"
got=0
"$T/tree/scripts/sss-publish.sh" $GREEN </dev/null >"$T/out" 2>&1 || got=$?
[ "$got" -eq 2 ]
ok "publish: no tested site" $?

finish() {
    [ "$fail" -eq 0 ] || { echo "sss-publish-test: $fail failed" >&2; exit 1; }
    echo "sss-publish-test: ok"
    exit 0
}
# pages-order.sh runs on Linux only
command -v jq >/dev/null 2>&1 || { echo "skip order: jq is not installed"; finish; }

# gh api -H ACCEPT PATH: the published apps.json, or the message of a failure
cat >"$T/bin/gh-pages" <<'EOF'
#!/usr/bin/env bash
echo "$*" >>"$STUB/order.calls"
echo "gh: a note" >&2
[ ! -f "$STUB/there" ] || { cat "$STUB/there"; exit 0; }
cat "$STUB/error" >&2
exit 1
EOF
chmod +x "$T/bin/gh-pages"
order() { # RUN: whether the site of that run may be deployed
    rm -rf "$T/summary" "$STUB/order.calls"
    mkdir -p "$T/site" && echo "$1" >"$T/site/apps.json"
    got=0
    GH=gh-pages GITHUB_REPOSITORY=o/r GITHUB_STEP_SUMMARY=$T/summary "$ROOT/scripts/pages-order.sh" "$T/site" </dev/null >"$T/out" 2>"$T/err" || got=$?
}
says() { [ "$got" -eq 0 ] && [ "$(cat "$T/out")" = "deploy=$1" ]; }
echo '{"run": 90, "apps": []}' >"$STUB/there"
order '{"run": 100}'
says true && [ ! -e "$T/summary" ] && has "$STUB/order.calls" "repos/o/r/contents/apps.json?ref=gh-pages"
ok "order: later than the published site: deployed (100 after 90, compared as numbers)" $?
order '{"run": 90}'
says true
ok "order: the same run, started again: deployed" $?
order '{"run": 89}'
says false && has "$T/summary" "from run 90 of ci, later than this one (89)" && has "$T/err" "::notice"
ok "order: earlier than the published site: not deployed, and the summary says so" $?
echo '{"apps": []}' >"$STUB/there"
order '{"run": 89}'
says true
ok "order: the published site has no number: deployed" $?
rm "$STUB/there"
echo 'gh: Not Found (HTTP 404)' >"$STUB/error"
order '{"run": 89}'
says true && [ "$(wc -l <"$STUB/order.calls")" -eq 1 ]
ok "order: nothing published: deployed" $?
echo 'gh: HTTP 502' >"$STUB/error"
order '{"run": 89}'
[ "$got" -eq 1 ] && [ ! -s "$T/out" ] && has "$T/err" "HTTP 502" && [ "$(wc -l <"$STUB/order.calls")" -eq 3 ]
ok "order: no answer after three attempts: fails, nothing deployed" $?
echo '<html>' >"$STUB/there"
order '{"run": 89}'
[ "$got" -eq 1 ] && [ ! -s "$T/out" ]
ok "order: an answer that is no list: fails, nothing deployed" $?
order '{"apps": []}'
[ "$got" -eq 2 ] && [ ! -s "$T/out" ]
ok "order: a site without a number: fails" $?

finish
