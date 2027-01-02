#!/usr/bin/env bash
# The browser page in headless Chrome, with both builds (docs/adr/1066-*.md).
#
# usage: scripts/web-test.sh [--no-sss] [--wasm jspi|asyncify] [NAME...]
#   --wasm   the checks of this build alone; CI runs the two side by side (docs/adr/1803-*.md)
#
# Builds each case NAME (default: the list below; an input case in
# conformance/, or a test of the page in runtime/tests/browser/) for the browser with
# scripts/web-build.sh into build/web-test/NAME, and SSS's game into build/web
# (scripts/sss-web.sh --build-only) unless --no-sss; serves build/ on
# 127.0.0.1 with scripts/web-serve.py, so every page is under a sub-path as on
# a project site; then, for the JSPI and the Asyncify build each, runs
# scripts/web-test.mjs in headless Chrome: every case must print its blessed
# output with its input script played as Chrome key and mouse events, and SSS
# must run 600 frames with audio and no error. On an emulated touch screen
# (docs/adr/1071-*.md): win_mouse_touch with its mouse input as touches, the
# touch controls' pad (runtime/tests/pads/touch.bas, built into
# build/web-test/touch-pad) against runtime/tests/pads/touch.txt, and SSS on a
# phone's screen in landscape and portrait with the controls clear of the game.
# The phone's keyboard (docs/adr/1779-*.md): runtime/tests/browser/typed.bas,
# built into build/web-test/typed, typed to by touch alone, and into
# build/web-test/typed-pad with a pad and a button for the keyboard
# (scripts/web-test-keyboard.mjs).
#
# The buttons for the display size (docs/adr/1959-*.md): scripts/web-test-size.mjs on the page of typed.bas, with a mouse and by touch.
# The sizes of the window (docs/adr/1701-*.md): runtime/tests/browser/resize.bas, in pages of many sizes.
#
# INPUT on the screen and INPUT$ (docs/adr/1599-*.md): the win_input_* cases of the list below, and
# runtime/tests/browser/ask.bas, answered with keys and by the phone's keyboard, with composed
# text and the text cursor in view.
#
# INPUT in a console program (docs/adr/1830-*.md): the input_console* cases, their '< lines typed into the page's
# field, and runtime/tests/browser/ask_line.bas and ask_console.bas, answered with keys and by the phone's keyboard.
#
# Much console text (docs/adr/1842-*.md): runtime/tests/browser/long_text.bas prints 100,000 lines, more than the
# page keeps, one long line, and for ever, which a button beside its frame must stop at once.
#
# _MESSAGEBOX (docs/adr/1692-*.md): conformance/dialog-tools/box.bas, answered in the page as scripts/dialog-test.sh
# answers it on a desktop, with the same results; runtime/tests/browser/box.bas, what a box shows, its buttons by
# mouse, key and touch, and that the program gets nothing of them; box_console.bas, a box between two lines of
# console input (scripts/web-test-box.mjs).
#
# _INPUTBOX$ and _COLORCHOOSERDIALOG (docs/adr/1904-*.md): conformance/dialog-tools/answers.bas, whose results must
# be those of qb64pe, and runtime/tests/browser/box_field.bas, what is typed and pasted into the box's field, with
# keys, by touch above a phone's keyboard, and with a controller (scripts/web-test-field.mjs).
#
# Gamepads (docs/adr/1498-*.md): runtime/tests/browser/pads.bas, built into
# build/web-test/pads, against synthetic navigator.getGamepads objects, alone
# and beside the touch controls' pad.
#
# Keys that arrive before a program polls (docs/adr/1670-*.md): win_keys_early (taps during a busy
# wait and a _DELAY, SLEEP after a tap) is played as Chrome key events like the other input cases;
# runtime/tests/browser/early_keys.bas gets 600 taps with no pause and must read all of them.
#
# _TITLE (docs/adr/1337-*.md): runtime/tests/browser/title.bas sets the page's title three times, last to the empty string; each time
# document.title must be the title title.txt, the program's output from qb64pe, has.
#
# _ICON (docs/adr/1691-*.md): runtime/tests/browser/icon.bas sets the page's favicon twice; each time
# the favicon must have the image's pixels. icon.txt is the program's output from qb64pe.
#
# SHELL (docs/adr/1711-*.md): runtime/tests/browser/shell.bas with a function of the page that serves
# its commands (shell.mjs) must print what the program built with qb64pe prints (shell.txt), and
# without one, that no command had an effect (shell_none.txt).
#
# _CLIPBOARD$ (docs/adr/1709-*.md): runtime/tests/browser/clipboard.bas copies to and pastes from Chrome's own
# system clipboard, with keys, with copies refused and with no clipboard at all.
#
# SOUND and PLAY (docs/adr/1622-*.md): runtime/tests/browser/sound_voices.bas, recorded on the audio thread
# (scripts/web-test-sound.mjs): voices that start together, a tune and a second voice while the program computes,
# two notes of which the first begins late, 4000 short sounds, silence after the end, and the sound output
# before and after the user's gesture and after a reload; with Chrome's own clock, and with one that stands still
# while a script runs in a page that is slow to make its blocks.
#
# qbooster --qbasic-sound (docs/adr/1914-*.md): runtime/tests/qbasic_sound.bas keeps the pace measured with a DOS
# build, and its tunes are heard without a gap.
#
# The page-hidden signal (docs/adr/1511-*.md): runtime/tests/browser/page_hidden.bas
# in a page whose hiding and showing are emulated, as a visibilitychange and as
# a pagehide with a pageshow: the file /tmp/qbrt_hidden must appear and go, and
# the program step on, with no animation frame given while hidden.
#
# Automatic frames (docs/adr/1066-*.md): runtime/tests/browser/auto_frames.bas, how often they are shown, and
# that only those which differ from the canvas are drawn.
#
# Files kept across visits and HTTP (docs/adr/1067-*.md):
#   - conformance/files_persist.bas, built with its directory under the kept
#     $HOME and the argument "once", is loaded three times in one browser
#     profile, the page reloaded in between: load N must print the "--- run N"
#     section of its blessed output. A copy of the page in its pr-1/
#     sub-directory (where GitHub Pages puts a preview under main's page) is
#     loaded after the first load and must print run 1: it starts afresh, and
#     the next load of the first page still prints run 2.
#   - runtime/tests/browser/start_dir.bas saves files in the directory the page
#     starts in, with its path and with no path, and is loaded three times the
#     same way, with the default start directory and with --start-dir in a
#     --persist directory; it also reads a packaged file by a relative path.
#     start_dir.txt is the output of three runs of the program built with qb64pe,
#     started from the directory given to it, each under a "--- run N" line.
#   - runtime/tests/browser/keep_files.bas is loaded three times for each of its
#     parts: a file saved with a bare name, NAME of files and folders from the
#     program's directory to the start directory and back, and a file emptied
#     with OPEN FOR OUTPUT and CLOSE. keep_files_PART.txt is the output of three
#     runs built with qb64pe, each under a "--- run N" line. A fourth part moves
#     a folder that holds a kept directory, which fails into that directory as
#     in qb64pe, and elsewhere as a mount does (that line is the page's own).
#     The directories in config.js are checked for each rule of web-build.sh's
#     default.
#   - runtime/tests/browser/keep_store.bas is loaded with "make", "move" and
#     "look" with a fault put in (--check keep, scripts/web-test-keep.mjs): a
#     database that cannot be opened, a refused store, a page closed in the
#     middle of a move, files with the same time, files in the databases of an
#     earlier version of the page, and no fault, when a load that changes
#     nothing must store nothing. keep_store.txt is the output of the runs
#     make, look, move, look built with qb64pe, each under a "--- run N" line.
#   - runtime/tests/browser/keep_ops.bas writes, renames and deletes files as
#     the check tells it to (--check ops, scripts/web-test-ops.mjs): fixed
#     orders of operations and random ones from a fixed seed, with refused
#     stores and pages that are gone after a transaction. After every
#     transaction each stored file that the program still has must be stored.
#     With --check keep --kind tabs, two tabs move the files of an earlier
#     version of the page at once, each waiting at each step for the other,
#     and then change and delete the same files.
#   - Unless --no-sss: SSS's mock HTTP server (tools/http_mock_server.bas,
#     built with qb64pe) listens on 127.0.0.1:QBOOSTER_HTTP_PORT (default
#     18752) and the server forwards /mock/ to it, so the page reaches it as its
#     own origin. tools/sss-http/curl_qb64_probe.bas built with qb64pe runs
#     against the mock natively; built for the browser, it must print the same,
#     leaving out the header buffer lines ("hdrs "), which show the browser's
#     view of the headers. SSS's tests/http_queue_test.bas must pass in the page.
#     qb64pe is QB64PE, else qb64pe on PATH, else /opt/qb64pe/qb64pe.
#     runtime/tests/browser/http_keepalive.bas POSTs a small body and one over
#     64 KiB: the first must reach fetch with keepalive: true, the second
#     without it (--check keepalive).
#   - the start_dir page is also loaded with each of its files missing, cut short or silent
#     (scripts/web-load-test.mjs): it asks once more, and then names the file (docs/adr/1066-*.md).
#   - console_end is also loaded once with WebAssembly.promising deleted and no
#     ?wasm=: the page must take the Asyncify build (docs/adr/1066-*.md).
#
# The cases: those whose input the browser can give as a person would. Not
# run here: the cases that press Caps Lock or Num Lock (the lock state
# headless Chrome reports with DevTools key events does not follow the
# script's lock presses: win_keys_caps saw Caps Lock still on after its second
# press; keys.js follows the browser's lock state, and
# scripts/browser-keys-test.sh checks it with every lock case), the
# cases on text screens, and
# the cases whose window behaviour a page does not have (a close button for
# _EXIT, full screen without a user's gesture).
#
# Runs in the dev image's emscripten stage, which has emcc, node, python3 and
# Chrome's headless shell (QBOOSTER_CHROME):
#   QBOOSTER_DEV_TARGET=emscripten scripts/dev.sh make TARGET=wasm web-test
# Every program runs under a time limit; the server, the mock and the browsers
# it starts are stopped by their process ids.
set -uo pipefail

ROOT=$(cd "$(dirname "$0")/.." && pwd -P)
OUT="$ROOT/build/web-test"
CHROME=${QBOOSTER_CHROME:-/opt/emsdk/chrome/chrome-headless-shell}
die() { echo "web-test: $*" >&2; exit 2; }

SSS=1
MECHS=(jspi asyncify)
while :; do
    case ${1:-} in
    --no-sss) SSS=0 ;;
    --wasm)
        case ${2:-} in jspi | asyncify) MECHS=("$2") ;; *) die "--wasm needs jspi or asyncify" ;; esac
        shift ;;
    *) break ;;
    esac
    shift
done
CASES=("$@")
if [ ${#CASES[@]} -eq 0 ]; then
    CASES=(win_keys_hit win_keys_shift win_keys_ctrl_alt win_keydown win_keyclear win_sleep_key win_alt_enter
        win_keys_early win_input_keys win_input_early win_input_image win_input_state
        win_input_dollar_keys win_input_dollar_state win_input_dollar_early win_mouse win_mouse_device win_mouse_touch win_exit_mouse win_resize_stretch console_end
        input_console input_console_types input_console_targets input_console_text input_console_end input_dest_console
        filedrop_window window_place_window screenmove_window name_slash name_slash_order)
    for f in "$ROOT"/conformance/win_keyboard_*.bas; do
        [ -f "$f" ] || continue
        grep -q "^'> .*\(Caps_Lock\|Num_Lock\)" "$f" || CASES+=("$(basename "$f" .bas)")
    done
fi
# the cases also played as touches; with any of them, the touch controls' pad
TOUCH=()
for name in "${CASES[@]}"; do
    case $name in win_mouse_touch) TOUCH+=("$name") ;; esac
done

[ -x "$CHROME" ] || die "no Chrome at $CHROME (set QBOOSTER_CHROME; the emscripten stage of the dev image has one)"
for t in emcc node python3; do command -v "$t" >/dev/null 2>&1 || die "no $t here"; done
cd "$ROOT" || exit 2

rm -rf "$OUT"
mkdir -p "$OUT" || exit 2
# A case is conformance/NAME.bas with its blessed output, or a test of the
# page itself, runtime/tests/browser/NAME.bas with NAME.txt.
src() { # NAME
    if [ -f "conformance/$1.bas" ]; then
        echo "conformance/$1.bas conformance/expected/$1.txt"
    elif [ -f "runtime/tests/browser/$1.bas" ]; then
        echo "runtime/tests/browser/$1.bas runtime/tests/browser/$1.txt"
    fi
}
for name in "${CASES[@]}"; do
    read -r bas _ <<<"$(src "$name")"
    [ -n "$bas" ] || die "no conformance/$name.bas or runtime/tests/browser/$name.bas"
    scripts/web-build.sh "$bas" "$OUT/$name" >/dev/null || die "cannot build $name for the browser"
done
if [ ${#TOUCH[@]} -gt 0 ]; then
    scripts/web-build.sh --touch '"pad"' runtime/tests/pads/touch.bas "$OUT/touch-pad" >/dev/null || die "cannot build touch.bas for the browser"
fi
scripts/web-build.sh --touch '"pad"' runtime/tests/browser/pads.bas "$OUT/pads" >/dev/null || die "cannot build pads.bas for the browser"
# the phone's keyboard, which a program without touch controls gets, and a pad with a button for it (docs/adr/1779-*.md)
scripts/web-build.sh runtime/tests/browser/typed.bas "$OUT/typed" >/dev/null || die "cannot build typed for the browser"
scripts/web-build.sh --touch '{ "pad": true, "keyboard": true }' runtime/tests/browser/typed.bas "$OUT/typed-pad" >/dev/null ||
    die "cannot build typed with a pad for the browser"
scripts/web-build.sh runtime/tests/browser/resize.bas "$OUT/resize" >/dev/null || die "cannot build resize for the browser"
said=$(scripts/web-build.sh --touch '{ "pad": 1 }' runtime/tests/browser/typed.bas "$OUT/typed_bad" 2>&1)
[ $? -eq 2 ] && [ "$said" = "web-build: --touch: the touch layout: pad must be true" ] || die "web-build.sh --touch with a bad layout was not refused: $said"
scripts/web-build.sh runtime/tests/browser/ask.bas "$OUT/ask" >/dev/null || die "cannot build ask for the browser"
# the line of console input (docs/adr/1830-*.md)
for name in ask_line ask_console; do
    scripts/web-build.sh "runtime/tests/browser/$name.bas" "$OUT/$name" >/dev/null || die "cannot build $name for the browser"
done
# _MESSAGEBOX as a box in the page (docs/adr/1692-*.md)
for bas in conformance/dialog-tools/box runtime/tests/browser/box runtime/tests/browser/box_console; do
    name=${bas##*/}
    [ "$bas" = conformance/dialog-tools/box ] && name=box_desktop
    scripts/web-build.sh "$bas.bas" "$OUT/$name" >/dev/null || die "cannot build $name for the browser"
done
# _INPUTBOX$ and _COLORCHOOSERDIALOG, a box with a field (docs/adr/1904-*.md)
scripts/web-build.sh conformance/dialog-tools/answers.bas "$OUT/answers_desktop" >/dev/null || die "cannot build answers_desktop for the browser"
scripts/web-build.sh runtime/tests/browser/box_field.bas "$OUT/box_field" >/dev/null || die "cannot build box_field for the browser"
# much console text, and programs that print for ever (docs/adr/1842-*.md)
scripts/web-build.sh --watchdog runtime/tests/browser/long_text.bas "$OUT/long_text" >/dev/null || die "cannot build long_text for the browser"
scripts/web-build.sh runtime/tests/browser/early_keys.bas "$OUT/early_keys" >/dev/null || die "cannot build early_keys for the browser"
# _TITLE as the page's title (docs/adr/1337-*.md)
scripts/web-build.sh runtime/tests/browser/title.bas "$OUT/title" >/dev/null || die "cannot build title for the browser"
# _ICON as the page's favicon (docs/adr/1691-*.md)
scripts/web-build.sh runtime/tests/browser/icon.bas "$OUT/icon" >/dev/null || die "cannot build icon for the browser"
# SHELL with and without a function of the page (docs/adr/1711-*.md)
scripts/web-build.sh runtime/tests/browser/shell.bas "$OUT/shell_none" >/dev/null || die "cannot build shell for the browser"
scripts/web-build.sh --shell shell.mjs runtime/tests/browser/shell.bas "$OUT/shell" >/dev/null && cp runtime/tests/browser/shell.mjs "$OUT/shell/" || die "cannot build shell with --shell for the browser"
# _CLIPBOARD$ and the system clipboard (docs/adr/1709-*.md)
scripts/web-build.sh runtime/tests/browser/clipboard.bas "$OUT/clipboard" >/dev/null || die "cannot build clipboard for the browser"
# the voices of SOUND and PLAY (docs/adr/1622-*.md)
scripts/web-build.sh runtime/tests/browser/sound_voices.bas "$OUT/sound_voices" >/dev/null || die "cannot build sound_voices for the browser"
scripts/web-build.sh --qbasic-sound --args wait runtime/tests/qbasic_sound.bas "$OUT/qbasic_sound" >/dev/null || die "cannot build qbasic_sound for the browser"
# the page-hidden signal (docs/adr/1511-*.md)
scripts/web-build.sh runtime/tests/browser/page_hidden.bas "$OUT/page_hidden" >/dev/null || die "cannot build page_hidden for the browser"
# automatic frames (docs/adr/1066-*.md)
scripts/web-build.sh runtime/tests/browser/auto_frames.bas "$OUT/auto_frames" >/dev/null || die "cannot build auto_frames for the browser"
# files kept across reloads: the program's directory under the kept $HOME
scripts/web-build.sh --program /home/web_user/files_persist/files_persist --args once \
    conformance/files_persist.bas "$OUT/files_persist" >/dev/null || die "cannot build files_persist for the browser"
# files saved in the start directory, kept by default, and in one given with --start-dir
mkdir -p "$OUT/start_dir.pkg" && echo "from the package" >"$OUT/start_dir.pkg/note.txt" || exit 2
scripts/web-build.sh --data "$OUT/start_dir.pkg@/app/data" --args /home/web_user \
    runtime/tests/browser/start_dir.bas "$OUT/start_dir" >/dev/null || die "cannot build start_dir for the browser"
scripts/web-build.sh --data "$OUT/start_dir.pkg@/app/data" --persist /keep --start-dir /keep/files --args /keep/files \
    runtime/tests/browser/start_dir.bas "$OUT/start_dir_option" >/dev/null || die "cannot build start_dir with --start-dir for the browser"
said=$(scripts/web-build.sh --start-dir files runtime/tests/browser/start_dir.bas "$OUT/start_dir_bad" 2>&1)
[ $? -eq 2 ] && [ "$said" = "web-build: --start-dir files: not an absolute path" ] || die "web-build.sh --start-dir files was not refused: $said"
# files beside the program, kept by default, NAME between two kept directories and an emptied file
scripts/web-build.sh runtime/tests/browser/keep_files.bas "$OUT/keep_files" >/dev/null || die "cannot build keep_files for the browser"
# the same with a fault put in
scripts/web-build.sh runtime/tests/browser/keep_store.bas "$OUT/keep_store" >/dev/null || die "cannot build keep_store for the browser"
scripts/web-build.sh runtime/tests/browser/keep_ops.bas "$OUT/keep_ops" >/dev/null || die "cannot build keep_ops for the browser"
# the directories a page keeps: the program's own one, unless something is packaged in or above it, a kept
# directory lies in it, or it is / or in /tmp
keeps() { # PAGE DIR...
    local page=$1 got
    shift
    got=$(timeout 30 node -e 'eval(require("fs").readFileSync(process.argv[1], "utf8") + "; console.log(qbrtConfig.persist.join(\" \"))")' \
        "$OUT/$page/config.js" </dev/null)
    [ "$got" = "$*" ] || die "$page keeps '$got', not '$*'"
}
keeps keep_files /app /home/web_user
keeps files_persist /home/web_user
keeps start_dir /home/web_user
keeps start_dir_option /home/web_user /keep
while read -r want options; do
    # shellcheck disable=SC2086
    scripts/web-build.sh $options runtime/tests/browser/keep_files.bas "$OUT/keep_files_not" >/dev/null </dev/null || die "cannot build keep_files with $options"
    keeps keep_files_not "$want"
done <<EOF
/home/web_user --program /keep_files
/home/web_user --program /tmp/keep_files
/home/web_user --program /games/one/keep_files --data $OUT/start_dir.pkg@/games
EOF
scripts/web-build.sh --program /game/keep_files --persist /game/saves runtime/tests/browser/keep_files.bas \
    "$OUT/keep_files_mounts" >/dev/null || die "cannot build keep_files with --persist"
keeps keep_files_mounts /game/saves /home/web_user
# the same page in a sub-directory, as a pull request's preview lies under
# main's page on GitHub Pages: one origin, its own files
cp -r "$OUT/files_persist" "$OUT/files_persist.pr" && mv "$OUT/files_persist.pr" "$OUT/files_persist/pr-1" || exit 2

server= mock= proxy=()
trap 'kill $server $mock 2>/dev/null' EXIT
if [ "$SSS" = 1 ]; then
    scripts/sss-web.sh --build-only || die "cannot build SSS for the browser"
    # the same game with a telemetry server nothing listens at (port 9), for the failed-request check
    SSS_DB_URL=http://127.0.0.1:9 SSS_DB_KEY=test scripts/sss-web.sh --build-only --out "$ROOT/build/web-net" ||
        die "cannot build SSS with an unreachable server for the browser"

    # HTTP through fetch against SSS's mock server (built with qb64pe; it uses
    # _OPENHOST), which the page reaches as its own origin under /mock/
    SSSDIR=$(scripts/fetch-sss.sh | tail -n 1) && [ -f "$SSSDIR/tests/http_queue_test.bas" ] || die "no SSS checkout"
    SSSDIR=$(cd "$SSSDIR" && pwd -P)
    QB64PE=${QB64PE:-$(command -v qb64pe || echo /opt/qb64pe/qb64pe)}
    [ -x "$QB64PE" ] || die "no qb64pe at $QB64PE (set QB64PE)"
    HOUT="$OUT/http"
    mkdir -p "$HOUT/probe" || exit 2
    scripts/with-qb64pe-lock.sh timeout 300 "$QB64PE" -x -q -m "$SSSDIR/tools/http_mock_server.bas" \
        -o "$HOUT/http_mock_server" </dev/null >"$HOUT/http_mock_server.log" 2>&1
    [ -x "$HOUT/http_mock_server" ] || { tail -n 20 "$HOUT/http_mock_server.log" >&2; die "qb64pe failed for the mock server"; }
    cp tools/sss-http/curl_qb64_probe.bas "$SSSDIR/src/sys/curl_qb64.h" "$HOUT/probe/" || exit 2
    scripts/with-qb64pe-lock.sh timeout 300 "$QB64PE" -x -q -m "$HOUT/probe/curl_qb64_probe.bas" \
        -o "$HOUT/probe/qb64pe" </dev/null >"$HOUT/probe/qb64pe.log" 2>&1
    [ -x "$HOUT/probe/qb64pe" ] || { tail -n 20 "$HOUT/probe/qb64pe.log" >&2; die "qb64pe failed for the probe"; }
    scripts/web-build.sh tools/sss-http/curl_qb64_probe.bas "$OUT/curl_qb64_probe" >/dev/null ||
        die "cannot build curl_qb64_probe for the browser"
    scripts/web-build.sh "$SSSDIR/tests/http_queue_test.bas" "$OUT/http_queue_test" >/dev/null ||
        die "cannot build http_queue_test for the browser"
    scripts/web-build.sh runtime/tests/browser/http_keepalive.bas "$OUT/http_keepalive" >/dev/null ||
        die "cannot build http_keepalive for the browser"

    PORT=${QBOOSTER_HTTP_PORT:-18752}
    timeout 1800 "$HOUT/http_mock_server" --port "$PORT" --max-secs 1700 </dev/null >"$HOUT/mock.out" 2>"$HOUT/mock.err" &
    mock=$!
    for _ in $(seq 150); do
        timeout 2 node -e 'fetch(process.argv[1]).then((r) => process.exit(r.ok ? 0 : 1), () => process.exit(1))' \
            "http://127.0.0.1:$PORT/requests" </dev/null && break
        sleep 0.1
    done
    # the qb64pe probe's output, straight to the mock
    (cd "$HOUT/probe" && timeout 60 ./qb64pe "http://127.0.0.1:$PORT" "$((PORT + 1))" </dev/null 2>&1 |
        head -c 1048576 >qb64pe.out)
    grep -q '^--- GET bad scheme' "$HOUT/probe/qb64pe.out" || { head -n 20 "$HOUT/probe/qb64pe.out" >&2; die "the qb64pe probe did not run"; }
    proxy=(--proxy "/mock/=http://127.0.0.1:$PORT/")
fi

python3 scripts/web-serve.py --port 0 ${proxy[@]+"${proxy[@]}"} "$ROOT/build" >"$OUT/server.txt" 2>&1 </dev/null &
server=$!
for _ in $(seq 100); do
    [ -s "$OUT/server.txt" ] && break
    sleep 0.1
done
base=$(head -n 1 "$OUT/server.txt")
case "$base" in http://127.0.0.1:*) ;; *) die "the server did not start: $(cat "$OUT/server.txt")" ;; esac

failed=0 passed=0
check() { # SECONDS ARGS...: one run of web-test.mjs, counted
    local limit=$1
    shift
    if timeout "$limit" node scripts/web-test.mjs --chrome "$CHROME" "$@" </dev/null; then
        passed=$((passed + 1))
    else
        failed=$((failed + 1))
    fi
}
built=$SECONDS times="built in ${SECONDS}s"
for mech in "${MECHS[@]}"; do
    for name in "${CASES[@]}"; do
        read -r bas expected <<<"$(src "$name")"
        # at 1:1, as a desktop window shows it, so that the pointer positions
        # beyond the screen the scripts use are inside the browser's viewport
        if timeout 180 node scripts/web-test.mjs --chrome "$CHROME" --url "${base}web-test/$name/?scale=1" --wasm "$mech" \
            --check case --case "$bas" --expected "$expected" </dev/null; then
            passed=$((passed + 1))
        else
            failed=$((failed + 1))
        fi
    done
    # The touch controls (docs/adr/1071-*.md): cases whose mouse input a
    # finger can give, played as touches (at 4 page pixels per screen pixel,
    # so that a finger lands on a whole page pixel inside the screen pixel);
    # the controls' pad against the QBRT_PADS run of the same sequence
    # (scripts/pad-test.sh); SSS on a phone's screen.
    for name in ${TOUCH[@]+"${TOUCH[@]}"}; do
        check 180 --url "${base}web-test/$name/?scale=4" --wasm "$mech" --touch 1 \
            --check case --case "conformance/$name.bas" --expected "conformance/expected/$name.txt"
    done
    if [ ${#TOUCH[@]} -gt 0 ]; then
        check 180 --url "${base}web-test/touch-pad/" --wasm "$mech" \
            --check touch --case runtime/tests/pads/touch.bas --expected runtime/tests/pads/touch.txt
    fi
    # gamepads (docs/adr/1498-*.md): synthetic ones against runtime/tests/browser/pads.bas, and
    # the touch controls' pad beside a standard one
    check 180 --url "${base}web-test/pads/" --wasm "$mech" --check pads
    check 180 --url "${base}web-test/pads/" --wasm "$mech" --check pads --touch 1
    # the phone's keyboard, and a desktop without it (docs/adr/1779-*.md)
    check 240 --url "${base}web-test/typed/" --wasm "$mech" --check keyboard --name keyboard --touch 1 --shot "$OUT/keyboard-$mech.png"
    check 120 --url "${base}web-test/typed/" --wasm "$mech" --check keyboard --name 'keyboard on a desktop'
    check 120 --url "${base}web-test/typed-pad/" --wasm "$mech" --check keyswitch --touch 1
    # the buttons for the display size (docs/adr/1959-*.md): the page's own work, which is the same with each build
    [ "$mech" != jspi ] || for args in "typed" "typed --touch 1 --taps 1" "typed-pad --touch 1"; do
        # shellcheck disable=SC2086
        set -- $args
        if timeout 240 node scripts/web-test-size.mjs --chrome "$CHROME" --url "${base}web-test/$1/" --wasm "$mech" "${@:2}" </dev/null; then
            passed=$((passed + 1))
        else
            failed=$((failed + 1))
        fi
    done
    # the sizes of the window for a program with $RESIZE:ON (docs/adr/1701-*.md)
    check 120 --url "${base}web-test/resize/" --wasm "$mech" --check resize
    if [ "$mech" = jspi ]; then
        cp -r "$OUT/resize" "$OUT/resize-none" && cp -r "$OUT/resize" "$OUT/resize-full" && ls "$OUT/resize/jspi"
        for f in "$OUT"/resize-none/jspi/*.js; do node scripts/web-mutant.mjs "$f" 'resizes ?= ?mode ?> ?0' 'resizes=false'; done
        for f in "$OUT"/resize-full/jspi/*.js; do node scripts/web-mutant.mjs "$f" '(![\w.]+\.resizes ?\|\|) ?!![\w.]+\.fsMode ?\|\|' '$1'; done
        for m in none full; do timeout 120 node scripts/web-test.mjs --chrome "$CHROME" --url "${base}web-test/resize-$m/" --wasm jspi --check resize --name "mutant $m" </dev/null | sed 's/^/mutant: /'; done
    fi
    # INPUT, answered with keys and by the phone's keyboard (docs/adr/1599-*.md)
    check 120 --url "${base}web-test/ask/" --wasm "$mech" --check ask --name ask
    check 120 --url "${base}web-test/ask/" --wasm "$mech" --check ask --name ask --touch 1 --shot "$OUT/ask-$mech.png"
    # the line of console input in the page (docs/adr/1830-*.md)
    for name in ask_line ask_console; do
        check 120 --url "${base}web-test/$name/" --wasm "$mech" --check line --name "$name"
        check 120 --url "${base}web-test/$name/" --wasm "$mech" --check line --name "$name" --touch 1 --shot "$OUT/$name-$mech.png"
    done
    # _MESSAGEBOX, a box in the page (docs/adr/1692-*.md)
    for type in ok okcancel yesno yesnocancel; do
        check 120 --url "${base}web-test/box_desktop/?args=$type" --wasm "$mech" --check box --kind keys --name "box_desktop $type"
    done
    check 180 --url "${base}web-test/box/" --wasm "$mech" --check box --kind page --name box --shot "$OUT/box-$mech.png"
    check 120 --url "${base}web-test/box/" --wasm "$mech" --check box --kind page --name box --touch 1 --shot "$OUT/box-touch-$mech.png"
    check 120 --url "${base}web-test/box_console/" --wasm "$mech" --check box --kind line --name box_console
    check 120 --url "${base}web-test/box_console/" --wasm "$mech" --check box --kind line --name box_console --touch 1
    # _INPUTBOX$ and _COLORCHOOSERDIALOG, a box with a field (docs/adr/1904-*.md)
    check 120 --url "${base}web-test/answers_desktop/" --wasm "$mech" --check field --kind desktop --name answers_desktop
    check 180 --url "${base}web-test/box_field/" --wasm "$mech" --check field --kind page --name box_field --shot "$OUT/field-$mech.png"
    check 120 --url "${base}web-test/box_field/" --wasm "$mech" --check field --kind page --name box_field --touch 1 --shot "$OUT/field-touch-$mech.png"
    # much console text, and programs that print for ever, on a computer and a phone (docs/adr/1842-*.md)
    while read -r kind args; do
        check 120 --url "${base}web-test/long_text/?args=$args" --wasm "$mech" --check text --kind "$kind" --name "long_text $kind"
    done <<EOF
rows rows+94000
cut rows+109000
line line+40000
wide wide+17000
near near+105+0
near near+70+50
near near+50+43
near near+40+79
EOF
    # a phone keeps fewer lines
    check 120 --url "${base}web-test/long_text/?args=rows+21500" --wasm "$mech" --check text --kind cut --name "long_text cut" --touch 1
    for kind in endless endline; do
        check 120 --url "${base}web-test/long_text/" --wasm "$mech" --check text --kind "$kind" --name "long_text $kind"
        check 120 --url "${base}web-test/long_text/" --wasm "$mech" --check text --kind "$kind" --name "long_text $kind" --touch 1
    done
    # 600 taps before the program reads keys all wait in the page's queue (docs/adr/1670-*.md)
    check 120 --url "${base}web-test/early_keys/?scale=1" --wasm "$mech" --check earlykeys \
        --name early_keys --expected runtime/tests/browser/early_keys.txt
    # _TITLE sets the page's title (docs/adr/1337-*.md)
    check 120 --url "${base}web-test/title/?scale=1" --wasm "$mech" --check title \
        --name title --expected runtime/tests/browser/title.txt
    # _ICON sets the page's favicon (docs/adr/1691-*.md)
    check 120 --url "${base}web-test/icon/?scale=1" --wasm "$mech" --check icon \
        --name icon --expected runtime/tests/browser/icon.txt
    # SHELL (docs/adr/1711-*.md)
    for name in shell shell_none; do
        check 120 --url "${base}web-test/$name/" --wasm "$mech" --check run --name "$name" --compare "runtime/tests/browser/$name.txt"
    done
    # _CLIPBOARD$ and the system clipboard (docs/adr/1709-*.md)
    check 120 --url "${base}web-test/clipboard/?scale=1" --wasm "$mech" --check clipboard
    # the voices of SOUND and PLAY (docs/adr/1622-*.md)
    for kind in own still; do
        check 180 --url "${base}web-test/sound_voices/" --wasm "$mech" --check sound --kind "$kind"
    done
    check 120 --url "${base}web-test/qbasic_sound/" --wasm "$mech" --check qbasicsound
    for kind in visibility pagehide; do
        check 120 --url "${base}web-test/page_hidden/?scale=1" --wasm "$mech" --check hidden --kind "$kind" \
            --name "page_hidden $kind" --expected runtime/tests/browser/page_hidden.txt
    done
    check 120 --url "${base}web-test/auto_frames/?scale=1" --wasm "$mech" --check autoframes
    if [ "$SSS" = 1 ]; then
        check 300 --url "${base}web/?args=--no-telem" --wasm "$mech" --check sss --touch 1 --shot "$OUT/sss-touch-$mech.png"
    fi
    if timeout 180 node scripts/web-test.mjs --chrome "$CHROME" --url "${base}web-test/files_persist/" --wasm "$mech" \
        --check persist --name files_persist --expected conformance/expected/files_persist.txt \
        --other "${base}web-test/files_persist/pr-1/" </dev/null; then
        passed=$((passed + 1))
    else
        failed=$((failed + 1))
    fi
    # files saved in the start directory (docs/adr/1067-*.md)
    for name in start_dir start_dir_option; do
        check 180 --url "${base}web-test/$name/" --wasm "$mech" --check persist --name "$name" \
            --expected runtime/tests/browser/start_dir.txt
    done
    # files saved beside the program, moved with NAME and emptied (docs/adr/1067-*.md)
    for part in bare name empty; do
        check 180 --url "${base}web-test/keep_files/?args=$part" --wasm "$mech" --check persist --name "keep_files $part" \
            --expected "runtime/tests/browser/keep_files_$part.txt"
    done
    check 180 --url "${base}web-test/keep_files_mounts/?args=mounts+/home/web_user/moved" --wasm "$mech" --check persist \
        --name "keep_files mounts" --expected runtime/tests/browser/keep_files_mounts.txt
    for kind in same idle fill refused closed import; do
        check 180 --url "${base}web-test/keep_store/?args=make" --wasm "$mech" --check keep --kind "$kind" \
            --name "keep_store $kind" --expected runtime/tests/browser/keep_store.txt
    done
    # two tabs that move the files of an earlier version at once
    check 300 --url "${base}web-test/keep_ops/?args=x" --wasm "$mech" --check keep --kind tabs --name "keep_ops tabs"
    for kind in sequences random; do
        check 180 --url "${base}web-test/keep_ops/" --wasm "$mech" --check ops --kind "$kind" --name "keep_ops $kind"
    done
    if [ "$SSS" = 1 ]; then
        if timeout 300 node scripts/web-test.mjs --chrome "$CHROME" --url "${base}web/?args=--no-telem" --wasm "$mech" --check sss \
            --shot "$OUT/sss-$mech.png" </dev/null; then
            passed=$((passed + 1))
        else
            failed=$((failed + 1))
        fi
        # no arguments, an unreachable telemetry server: the game plays on (docs/adr/1067-*.md)
        check 300 --url "${base}web-net/" --wasm "$mech" --check sssnet
        # the probe's header lines are the browser's view of the headers, not
        # libcurl's (docs/adr/1067-*.md); every other line must be qb64pe's
        if timeout 180 node scripts/web-test.mjs --chrome "$CHROME" --wasm "$mech" --check run --name curl_qb64_probe \
            --url "${base}web-test/curl_qb64_probe/?args=${base}mock+$((PORT + 1))" \
            --compare "$HOUT/probe/qb64pe.out" --ignore '^hdrs ' </dev/null; then
            passed=$((passed + 1))
        else
            failed=$((failed + 1))
        fi
        if timeout 180 node scripts/web-test.mjs --chrome "$CHROME" --wasm "$mech" --check run --name http_queue_test \
            --url "${base}web-test/http_queue_test/?args=${base}mock" </dev/null; then
            passed=$((passed + 1))
        else
            failed=$((failed + 1))
        fi
        # a POST of a small body is sent with keepalive, one over 64 KiB without (docs/adr/1067-*.md)
        check 180 --url "${base}web-test/http_keepalive/?args=${base}mock" --wasm "$mech" --check keepalive
    fi
    times="$times, $mech $((SECONDS - built))s" built=$SECONDS
done
with_asyncify() { [[ " ${MECHS[*]} " = *" asyncify "* ]]; }
# each file of a page that does not come, in each way (docs/adr/1066-*.md); the IDE's page has a shell too, and
# scripts/web-ide-site-test.sh does the same with the JSPI build there
if with_asyncify && [ -d "$OUT/start_dir" ]; then
    if timeout 600 node scripts/web-load-test.mjs --chrome "$CHROME" --url "$base" --path web-test/start_dir/ --query '?wasm=asyncify' \
        --name start_dir --want 6 --old 1 </dev/null; then
        passed=$((passed + 1))
    else
        failed=$((failed + 1))
    fi
fi
# A browser with WebAssembly.Suspending but not WebAssembly.promising gets the
# Asyncify build with no ?wasm= (docs/adr/1066-*.md)
if with_asyncify && [ -d "$OUT/console_end" ]; then
    check 180 --url "${base}web-test/console_end/" --wasm asyncify --check nopromising --name nopromising \
        --case runtime/tests/browser/console_end.bas --expected runtime/tests/browser/console_end.txt
fi
echo "web-test: $passed passed, $failed failed ($times)"
[ "$failed" -eq 0 ]
