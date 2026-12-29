#!/usr/bin/env bash
# Tests of scripts/sss-published.sh, scripts/sss-publish.sh and scripts/pages-order.sh (docs/adr/1773-*.md) with
# stubs for gh and for the scripts that fetch, build and test: which SSS commits a run tries to publish, that
# whatever fails on the way leads to the next one and at last to the tested site, with exit status 0 and a summary
# that says why, that a run does not deploy over the site of a later one, and that a deploy that puts an older
# SSS back says so. No network, no build.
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
LAST=4444444444444444444444444444444444444444

# a tree with the two scripts, a pin, and stubs for everything they call
mkdir -p "$T/tree/scripts" "$T/bin" || exit 2
cp "$ROOT/scripts/sss-published.sh" "$ROOT/scripts/sss-publish.sh" "$T/tree/scripts/" || exit 2
printf '# the pin\n%s\n' "$PIN" >"$T/tree/sss.ref"
# gh api PATH --jq EXPR: the answers are files, and so are the messages of failures (NAME.error)
cat >"$T/bin/gh" <<'EOF'
#!/usr/bin/env bash
echo "$2" >>"$STUB/gh.calls"
case $2 in
*/actions/workflows/build.yml/runs?branch=master\&event=push\&status=success\&per_page=1) f=green ;;
*/commits/master) f=head ;;
*/contents/apps.json\?ref=gh-pages) f=last ;;
*/contents/apps/sss/index.html\?ref=gh-pages) f=page ;;
*/compare/*) f=${2##*/compare/} f=compare-${f%\?per_page=1} ;;
*) f=none ;;
esac
[ -f "$STUB/$f" ] || { cat "$STUB/$f.error" 2>/dev/null || echo "gh: HTTP 403"; exit 1; } >&2
cat "$STUB/$f"
EOF
printf '#!/bin/sh\nexit 0\n' >"$T/bin/sleep"
# each step's script: records its call, fails when $STUB/fail names it, alone or as SHA|NAME for one commit
cat >"$T/stub" <<'EOF'
#!/usr/bin/env bash
me=$(basename "$0")
[ "$me" != dev.sh ] || me="dev.sh ${1##*/}"
[ "$me" != sss-web-check.sh ] || me="sss-web-check.sh $1"
echo "$me|$*|${SSS_COMMIT:-}|${SSS_DIR:-}|${QBOOSTER_DEV_TARGET:-}" >>"$STUB/calls"
if [ "$me" = fetch-sss.sh ]; then
    echo "$SSS_COMMIT" >"$STUB/now"
    [ ! -e build/sss ] && [ ! -e build/site-published ] || echo "$SSS_COMMIT" >>"$STUB/unclean"
    mkdir -p build/sss && echo "$SSS_COMMIT" >build/sss/left
fi
! grep -qxF -e "$me" -e "$(cat "$STUB/now")|$me" "$STUB/fail" 2>/dev/null || exit 1
if [ "$me" = web-site.sh ]; then
    [ "$1" = --out ] && mkdir -p "$2" && echo "$4" >"$2/index.html"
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
echo 'gh: Not Found (HTTP 404)' | tee "$STUB/last.error" >"$STUB/page.error"
published pull_request
wants $PIN && [ ! -e "$STUB/gh.calls" ] && [ ! -e "$T/summary" ]
ok "published: a pull request keeps the pin and asks nothing" $?
for event in push schedule workflow_dispatch; do
    published $event
    wants $GREEN && has "$T/summary" "${GREEN:0:12}" && has "$T/summary" "${PIN:0:12}" && ! has "$T/summary" "has none (yet)" && ! has "$T/err" "::warning"
    ok "published: $event takes master's newest green commit, alone when nothing is published yet" $?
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
wants $PIN && has "$T/summary" "no commit of" && has "$T/err" "::warning" && [ "$(grep -c build.yml "$STUB/gh.calls")" -eq 3 ]
ok "published: no answer after three attempts: the pin, with a warning" $?
: >"$STUB/green"
published push
wants $PIN && has "$T/err" "::warning"
ok "published: no green commit: the pin" $?
echo '<html>' >"$STUB/green"
published push
wants $PIN
ok "published: an answer that is no commit: the pin" $?

# with a commit that the site has now
echo $GREEN >"$STUB/green"; echo $LAST >"$STUB/last"; echo identical >"$STUB/compare-$LAST...master"
echo ahead >"$STUB/compare-$LAST...$GREEN"
published push
wants "$GREEN $LAST" && has "$T/summary" "If that fails: [\`${LAST:0:12}" && ! has "$T/err" "::warning"
ok "published: the commit that the site has is the fallback" $?
echo behind >"$STUB/compare-$LAST...$GREEN"
published push
wants "$LAST $GREEN" && has "$T/summary" "is older"
ok "published: the newest green commit is older than the site's: the site's first" $?
echo $LAST >"$STUB/green"
published push
wants $LAST
ok "published: the site has the newest green commit: that alone" $?
rm "$STUB/green"
published push
wants $LAST && has "$T/err" "::warning title=SSS published as before::"
ok "published: no green commit: the one that the site has, not the pin, with a warning" $?
echo $GREEN >"$STUB/green"
unused() { # NAME REASON: the site's commit is not used, and both places say why
    published push
    wants $GREEN && has "$T/summary" "is no fallback: $2" && has "$T/err" "::warning title=The published SSS is no fallback::$2"
    ok "published: $1: only the green commit, with a warning" $?
}
for status in diverged behind; do
    echo $status >"$STUB/compare-$LAST...master"
    unused "the site's commit is not on master ($status)" "$LAST is not on"
done
rm "$STUB/compare-$LAST...master"
echo 'gh: Not Found (HTTP 404)' >"$STUB/compare-$LAST...master.error"
unused "the site's commit is gone from the repository" "$LAST is not on"
rm "$STUB/green"
published push
wants $PIN && has "$T/err" "::warning title=SSS published from sss.ref::"
ok "published: neither a green commit nor a usable one of the site: the pin" $?
echo $GREEN >"$STUB/green"
rm "$STUB/compare-$LAST...master.error"
unused "no answer on whether the site's commit is on master" "nobody could tell"
echo ahead >"$STUB/compare-$LAST...master"
for bad in "" "${LAST:1}" "${LAST}4" "${LAST/4/A}" "master" "$LAST
$LAST" "$LAST/../../x"; do
    printf '%s\n' "$bad" >"$STUB/last"
    unused "the published record is '${bad//$'\n'/ }'" "the published apps.json does not name a commit"
done
! grep -q '/\.\./' "$STUB/gh.calls"
ok "published: a damaged record is never asked for" $?
rm "$STUB/last"; echo 'jq: error' >"$STUB/last.error"
unused "the published record cannot be read" "the published apps.json could not be read"
echo 'gh: Not Found (HTTP 404)' >"$STUB/last.error"; echo apps/sss/index.html >"$STUB/page"
unused "a site with SSS is published, and its record is absent" "the published site has no apps.json"
rm "$STUB/page"

# a pin that has moved past the commit that the site has
echo $LAST >"$STUB/last"; echo ahead >"$STUB/compare-$LAST...$PIN"; echo ahead >"$STUB/compare-$LAST...$GREEN"
published push
wants $GREEN && has "$T/summary" "is older than that of \`sss.ref\` and is not tried" && ! has "$T/err" "::warning"
ok "published: the pin is newer than the site's commit: the green one, then the pin" $?
echo behind >"$STUB/compare-$LAST...$GREEN"
published push
wants $PIN && has "$T/summary" "${GREEN:0:12}\`](https://github.com/theraccoonbear/Super-Spaceguy-Shooter/commit/$GREEN), is older"
ok "published: the pin is newer than the site's commit, and the green one is older than that: the pin" $?
rm "$STUB/green"
published push
wants $PIN && has "$T/err" "::warning title=SSS published from sss.ref::"
ok "published: the pin is newer than the site's commit, and there is no green one: the pin" $?
# a pin that is newer than the green commit
to_publish() { has "$T/summary" "SSS to publish: [\`${1:0:12}\`]"; }
echo $LAST >"$STUB/green"
published push
wants $PIN && to_publish $PIN && has "$T/summary" "is not tried"
ok "published: the site has the newest green commit, and the pin is newer: the pin" $?
echo $GREEN >"$STUB/green"; echo ahead >"$STUB/compare-$LAST...$GREEN"; echo ahead >"$STUB/compare-$GREEN...$PIN"
published push
wants $PIN && to_publish $PIN && has "$T/summary" "is older than that of \`sss.ref\`"
ok "published: the green commit lies between the site's and the pin: the pin" $?
echo behind >"$STUB/compare-$LAST...$PIN"; echo behind >"$STUB/compare-$LAST...$GREEN"
published push
wants $LAST && to_publish $LAST && ! has "$T/summary" "is not tried"
ok "published: the pin is newer than the green commit, and the site's is newer than both: the site's" $?
rm "$STUB/last"
published push
wants $PIN && to_publish $PIN
ok "published: the pin is newer than the green commit, and nothing is published yet: the pin" $?
echo behind >"$STUB/compare-$GREEN...$PIN"
published push
wants $GREEN && to_publish $GREEN
ok "published: the pin is older than the green commit: the green one" $?
rm "$STUB/compare-$GREEN...$PIN"
echo $LAST >"$STUB/last"; echo ahead >"$STUB/compare-$LAST...$PIN"
echo $GREEN >"$STUB/green"; echo ahead >"$STUB/compare-$LAST...$GREEN"
for status in behind diverged ""; do
    rm -f "$STUB/compare-$LAST...$PIN"
    [ -z "$status" ] || echo $status >"$STUB/compare-$LAST...$PIN"
    published push
    wants "$GREEN $LAST" && ! has "$T/summary" "is not tried"
    ok "published: the pin against the site's commit is '${status:-no answer}': the site's stays the fallback" $?
done
echo $PIN >"$STUB/last"; echo ahead >"$STUB/compare-$PIN...master"; echo ahead >"$STUB/compare-$PIN...$GREEN"
published push
wants "$GREEN $PIN"
ok "published: the site has the pin: the green one, then the pin" $?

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
[ "$got" -eq 0 ] && site_is sss=$GREEN && [ ! -e "$T/tree/build/site-published" ] && has "$T/summary" "SSS published: $GREEN of master" && ! has "$T/out" "::warning"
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
    # with a second commit
    echo "$GREEN|$what" >"$STUB/fail"
    publish "$GREEN $LAST" --pages build/web-apps
    [ "$got" -eq 0 ] && site_is sss=$LAST && has "$T/summary" "**SSS published: $LAST of master**, not $GREEN: " && has "$T/out" "::warning" &&
        [ "$(wc -l <"$STUB/calls")" -eq $((n + 6)) ] && ! has "$T/summary" "sss.ref**"
    ok "publish: $what fails for the first commit: the second is published, not the pin" $?
    echo "$what" >"$STUB/fail"
    publish "$GREEN $LAST"
    [ "$got" -eq 0 ] && site_is tested && has "$T/summary" "**SSS published: $PIN, the commit of sss.ref**, not $GREEN: " && has "$T/summary" "failed, nor $LAST: " &&
        has "$T/out" "::warning" && [ "$(wc -l <"$STUB/calls")" -eq $((2 * n)) ]
    ok "publish: $what fails for both commits: the tested site stays, and the summary names both" $?
done <"$T/want"
[ ! -e "$STUB/unclean" ]
ok "publish: each attempt starts without the checkout and the site of the one before" $?
echo "$LAST|dev.sh make" >"$STUB/fail"
publish "$LAST $PIN $GREEN"
[ "$got" -eq 0 ] && site_is tested && has "$T/summary" "**SSS published: $PIN, the commit of sss.ref**, not $LAST: " && ! has "$STUB/calls" $GREEN
ok "publish: the pin in the list ends it" $?
rm "$STUB/fail"
publish --test --pages build/web-apps
[ "$got" -eq 0 ] && site_is tested && [ ! -e "$T/tree/build/site-published" ] && has "$T/summary" "works with $PIN" && ! has "$T/out" "::" &&
    [ "$(sed "s/$GREEN/$PIN/" "$T/want")" = "$(cat "$STUB/calls")" ]
ok "publish: --test: every step with the pin, and the tested site stays" $?
n=0
while IFS='|' read -r what _; do
    n=$((n + 1))
    echo "$what" >"$STUB/fail"
    publish --test
    [ "$got" -eq 1 ] && site_is tested && has "$T/summary" "does not work" && has "$T/out" "::error" && [ "$(wc -l <"$STUB/calls")" -eq $n ]
    ok "publish: --test: $what fails: exit 1" $?
done <"$T/want"
rm "$STUB/fail"
publish $PIN
[ "$got" -eq 0 ] && site_is tested && [ ! -e "$STUB/calls" ] && has "$T/summary" "SSS published: $PIN, the commit of sss.ref." && ! has "$T/out" "::warning"
ok "publish: the pin itself: nothing to build" $?
for bad in master "$GREEN $LAST x" "$GREEN  $LAST" " $GREEN" ""; do
    publish "$bad"
    [ "$got" -eq 2 ] && site_is tested && [ ! -e "$STUB/calls" ]
    ok "publish: not commit SHAs: '$bad'" $?
done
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
[[ $* != */compare/* && $* != */apps/sss/index.html* ]] || exec gh "$@"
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
says true && [ "$(wc -l <"$STUB/order.calls")" -eq 2 ] && ! has "$T/err" "::"
ok "order: nothing published: deployed, no warning" $?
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

# which SSS goes in the place of which
sss() { printf '{"run": %s, "apps": [{"name": "other"}, {"name": "sss", "built": {"commit": "%s"}}]}\n' "$1" "$2"; }
silent() { ! has "$T/err" "::" && [ ! -e "$T/summary" ]; }
warned() { has "$T/err" "::warning title=An older SSS may lose saves::$1" && has "$T/summary" "**$1" && has "$T/summary" "story save"; }
rm -f "$STUB"/compare-*
sss 90 $LAST >"$STUB/there"
order "$(sss 91 $LAST)"
says true && silent && ! has "$STUB/order.calls" compare
ok "order: the same SSS: nothing asked, no warning" $?
echo ahead >"$STUB/compare-$LAST...$GREEN"
order "$(sss 91 $GREEN)"
says true && silent
ok "order: a newer SSS: no warning" $?
echo behind >"$STUB/compare-$LAST...$GREEN"
order "$(sss 91 $GREEN)"
says true && warned "SSS goes back: $GREEN is older than the published $LAST"
ok "order: an older SSS: deployed, with a warning and in the summary" $?
order "$(sss 89 $GREEN)"
says false && ! has "$T/summary" "goes back"
ok "order: an older SSS in an earlier run: not deployed" $?
echo diverged >"$STUB/compare-$LAST...$GREEN"
order "$(sss 91 $GREEN)"
says true && warned "SSS may go back: "
ok "order: a rewritten history: deployed, with a warning" $?
rm "$STUB/compare-$LAST...$GREEN"
order "$(sss 91 $GREEN)"
says true && warned "SSS may go back: " && [ "$(grep -c compare "$STUB/order.calls")" -eq 3 ]
ok "order: no answer on which is older, after three attempts: deployed, with a warning" $?
echo 'gh: Not Found (HTTP 404)' >"$STUB/compare-$LAST...$GREEN.error"
order "$(sss 91 $GREEN)"
says true && warned "SSS may go back: " && [ "$(grep -c compare "$STUB/order.calls")" -eq 1 ]
ok "order: the published commit is gone: deployed, with a warning" $?
sss 90 "x%0A::error::$LAST" >"$STUB/there"
order "$(sss 91 $GREEN)"
says true && warned "SSS may go back: " && ! has "$T/err" "::error" && ! has "$STUB/order.calls" compare
ok "order: a damaged published record: deployed, with a warning that does not repeat it" $?
rm "$STUB/there"; echo 'gh: Not Found (HTTP 404)' >"$STUB/error"; echo apps/sss/index.html >"$STUB/page"
order "$(sss 91 $GREEN)"
says true && warned "SSS may go back: "
ok "order: a published site with SSS and no apps.json: deployed, with a warning" $?
rm "$STUB/page" "$STUB/page.error"
order "$(sss 91 $GREEN)"
says true && warned "SSS may go back: " && [ "$(grep -c index.html "$STUB/order.calls")" -eq 3 ]
ok "order: no apps.json, and no answer on whether there is a site: deployed, with a warning" $?

finish
