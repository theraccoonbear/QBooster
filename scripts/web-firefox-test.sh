#!/usr/bin/env bash
# Some checks of the browser IDE in headless Firefox (docs/adr/1811-*.md), on the page that the site publishes: it
# opens, builds and runs a program, keeps files and unsaved text, starts when it cannot read that, asks before the page
# is left, takes text from a phone's keyboard, is heard only after a touch, opens a file of the device and puts a
# download on the disk, shows a help page of a stand-in for the wiki, builds a program in a hidden tab, builds and runs
# the IDE's own source (docs/adr/1929-*.md) and programs in that IDE (docs/adr/1930-*.md), and a question, a message box, Stop and the page's buttons can be used by
# the keyboard alone. The checks are those of scripts/web-ide-test.mjs, which Chrome passes too.
# One more, boxfield, is of scripts/web-run-test.mjs: a text box and a colour box beside an editor that has the focus.
# So are capitals, Ctrl with a letter of a phone's keyboard that gives capitals, and editing: Run and Stop leave that
# keyboard to the editor.
# The last two, saves and sizes, are of another page, SSS's: the saves that earlier published versions left in the browser
# are there and read by the game (scripts/web-test-saves.mjs), and the buttons for the display size with full screen, by
# the mouse, the keyboard and touch (scripts/web-test-size.mjs, docs/adr/1959-*.md; on the IDE's page: size, phonesize).
#
# usage: scripts/web-firefox-test.sh [--page DIR] [--sss DIR] [--show] [NAME...]
#   --page DIR  what scripts/web-ide-publish.sh made (default build/web-apps/web-app-ide, the artifact of the job
#               web-ide as the job web-firefox downloads it)
#   --sss DIR   SSS's page as scripts/sss-web.sh made it, for saves and sizes (default build/sss-web-page, where the job puts it)
#   --show      a failed check prints the IDE's screen; not in CI, whose logs are public (#708)
#   NAME        only these checks
#
# Before it, with a network: scripts/fetch-firefox.sh, which puts Firefox in build/firefox, and
# scripts/fetch-firefox-libs.sh, which puts the libraries that the emscripten stage of the dev image lacks in
# build/firefox-libs.
set -uo pipefail

ROOT=$(cd "$(dirname "$0")/.." && pwd -P)
FIREFOX=$ROOT/build/firefox/firefox/firefox
LIBS=$ROOT/build/firefox-libs/usr
PAGE=$ROOT/build/web-apps/web-app-ide
SSS=$ROOT/build/sss-web-page
CHECKS=(run saved unsaved unsavedlarge unsavedbusy leave asks box help device phone phoneclose phonedevice phonehelp sound hidden own lookalike size phonesize)
RUN_CHECKS=(boxfield capitals editing)
SAVES=1 SIZES=1
die() { echo "web-firefox-test: $*" >&2; exit 2; }
SHOW=()
while :; do
    case "${1:-}" in
    --page) [ $# -ge 2 ] || die "--page needs a directory"; PAGE=$(cd "$2" && pwd -P) || exit 2; shift 2 ;;
    --sss) [ $# -ge 2 ] || die "--sss needs a directory"; SSS=$(cd "$2" && pwd -P) || exit 2; shift 2 ;;
    --show) SHOW=(--show 1); shift ;;
    --*) die "usage: $0 [--page DIR] [--sss DIR] [--show] [NAME...]" ;;
    *) break ;;
    esac
done
if [ $# -gt 0 ]; then
    all=" ${RUN_CHECKS[*]} "
    CHECKS=() RUN_CHECKS=() SAVES='' SIZES=''
    for n in "$@"; do
        [ "$n" != saves ] || { SAVES=1; continue; }
        [ "$n" != sizes ] || { SIZES=1; continue; }
        case "$all" in *" $n "*) RUN_CHECKS+=("$n") ;; *) CHECKS+=("$n") ;; esac
    done
fi
[ -x "$FIREFOX" ] || die "no Firefox in build/firefox (scripts/fetch-firefox.sh)"
[ -d "$LIBS/lib/x86_64-linux-gnu" ] || die "no libraries in build/firefox-libs (scripts/fetch-firefox-libs.sh)"
[ -f "$PAGE/page/index.html" ] && [ -d "$PAGE/ide/v" ] || die "$PAGE is not the published IDE (scripts/web-ide-publish.sh)"
[ -z "$SAVES$SIZES" ] || [ -f "$SSS/index.html" ] || die "$SSS is not SSS's page (scripts/sss-web.sh --build-only)"
for t in node python3 ldd; do command -v "$t" >/dev/null 2>&1 || die "no $t here"; done
missing=$(LD_LIBRARY_PATH=$ROOT/build/firefox/firefox:$LIBS/lib/x86_64-linux-gnu ldd "$ROOT/build/firefox/firefox/libxul.so" | grep 'not found') && die "libraries of Firefox are in neither the image nor tools/firefox/packages.txt: $missing"
cd "$ROOT" || exit 2
mkdir -p "$HOME" || exit 2
T=$(mktemp -d "$ROOT/build/web-firefox-test.XXXXXX") || exit 2
server=
trap 'kill $server 2>/dev/null; rm -rf "$T"' EXIT

# where scripts/web-site.sh puts them
mkdir -p "$T/site/apps" && cp -r "$PAGE/page" "$T/site/apps/ide" && cp -r "$PAGE/ide" "$T/site/ide" || exit 2
# the run page of scripts/web-run.sh: the IDE has all of it, packed, but these two
run=$(cd "$T/site" && echo ide/v/*/run) || exit 2
cp tools/web-run/{index.html,page.mjs} "$T/site/$run/" || exit 2
[ -z "$SAVES$SIZES" ] || cp -r "$SSS" "$T/site/apps/sss" || exit 2
python3 scripts/web-serve.py --port 0 "$T/site" >"$T/server.txt" 2>"$T/server.err" </dev/null &
server=$!
for _ in $(seq 100); do
    [ -s "$T/server.txt" ] && break
    sleep 0.1
done
base=$(head -n 1 "$T/server.txt")
case "$base" in http://127.0.0.1:*) ;; *) die "the server did not start: $(cat "$T/server.txt" "$T/server.err")" ;; esac

timeout 60 node scripts/web-bidi-test.mjs </dev/null || exit 1
export LD_LIBRARY_PATH=$LIBS/lib/x86_64-linux-gnu XDG_DATA_DIRS=$LIBS/share:/usr/share
failed=0
if [ ${#CHECKS[@]} -gt 0 ]; then
    timeout 1500 node scripts/web-ide-test.mjs --firefox "$FIREFOX" --url "${base}apps/ide/" --site 1 "${SHOW[@]}" "${CHECKS[@]}" </dev/null
    [ $? -eq 0 ] || failed=1
fi
if [ ${#RUN_CHECKS[@]} -gt 0 ]; then
    timeout 300 node scripts/web-run-test.mjs --firefox "$FIREFOX" --url "${base}$run/" "${RUN_CHECKS[@]}" </dev/null
    [ $? -eq 0 ] || failed=1
fi
if [ -n "$SAVES" ]; then
    timeout 300 node scripts/web-test-saves.mjs --firefox "$FIREFOX" --url "${base}apps/sss/" runtime/tests/browser/sss-saves/*.json </dev/null
    [ $? -eq 0 ] || failed=1
fi
if [ -n "$SIZES" ]; then
    for broken in "wake --touch 1 --taps 1" "held --touch 1 --taps 1" "delay"; do
        # shellcheck disable=SC2086
        timeout 300 node scripts/web-test-size.mjs --firefox "$FIREFOX" --url "${base}apps/sss/?args=--no-telem" --name "broken-${broken%% *}" --broken $broken </dev/null
        [ $? -eq 0 ] || failed=1
    done
    for touch in 0 1; do
        timeout 300 node scripts/web-test-size.mjs --firefox "$FIREFOX" --url "${base}apps/sss/?args=--no-telem" --touch "$touch" --taps "$touch" </dev/null
        [ $? -eq 0 ] || failed=1
    done
fi
exit $failed
