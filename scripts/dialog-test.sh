#!/usr/bin/env bash
# The dialogs of the sdl2 backend, answered (docs/adr/1710-*.md).
#
#   scripts/dialog-test.sh
#
# scripts/dialog-standin.sh stands for the system's dialog tools, so nobody has
# to answer and no dialog opens on a desktop: it is the only tool in the PATH the
# programs get, and they run under an X server of their own (xvfb-run).
#   1. conformance/dialog-tools/answers.bas, built by qb64pe and by the sdl2
#      backend, gets the same answers from zenity and from kdialog: the program's
#      results must be the same. The arguments the tool gets from the sdl2 build
#      must be the ones in runtime/tests/dialogs/TOOL.args, and nothing in the
#      program's strings may have run as a command (a file "pwned").
#   2. The choice of the tool: zenity, or kdialog on KDE; notify-send for a
#      notification; every dialog cancelled with no tool.
#   3. An answer reaches the program as it is (qb64pe's goes through a shell,
#      which joins its spaces and expands a *).
#   4. A program started with SIGCHLD ignored, whose children leave no exit status:
#      the same answers, cancelled ones too, and the program still ignores the
#      signal after a dialog (conformance/dialog-tools/signal.bas).
#   5. conformance/dialog-tools/window.bas opens its window while the dialog is
#      open: the same picture as qb64pe's, read by scripts/xshot.c. Closing the
#      window ends the program and the tool. Both also host-driven.
#   6. conformance/dialog-tools/box.bas: SDL's message box answered with keys and
#      with its close button (scripts/xinject.c), also with SIGCHLD ignored. SDL needs an X11 font for it,
#      which the X server gets from runtime/tests/dialogs/fonts/.
#
# It needs what the dev image holds (qb64pe, xvfb-run, the X11 and SDL2
# headers): scripts/dev.sh scripts/dialog-test.sh. The files of a run are in
# build/dialogs/; result.txt there is qb64pe's, for runtime/tests/dialogs/result.txt
# after a change of answers.bas. Environment: QB64PE (default qb64pe on PATH), CC,
# QBOOSTER_XVFB_RUN.
set -uo pipefail

ROOT=$(cd "$(dirname "$0")/.." && pwd -P)
cd "$ROOT" || exit 2
OUT="$ROOT/build/dialogs"
QB64PE=${QB64PE:-$(command -v qb64pe || true)}
XVFB_RUN=${QBOOSTER_XVFB_RUN:-xvfb-run}
if [ -z "$QB64PE" ] || [ ! -x "$QB64PE" ] || ! command -v "$XVFB_RUN" >/dev/null 2>&1; then
    echo "dialog-test: needs qb64pe and $XVFB_RUN (run it in the dev image: scripts/dev.sh scripts/dialog-test.sh)" >&2
    exit 2
fi
rm -rf "$OUT" && mkdir -p "$OUT"

BUILD=build/sdl2
if ! timeout 900 make --no-print-directory -s BACKEND=sdl2 BUILD="$BUILD" all >"$OUT/make.log" 2>&1; then
    tail -n 30 "$OUT/make.log"
    echo "dialog-test: sdl2 build failed"
    exit 2
fi
CC=${CC:-$(make --no-print-directory -s BACKEND=sdl2 BUILD="$BUILD" print-cc)}
CFLAGS=$(make --no-print-directory -s BACKEND=sdl2 BUILD="$BUILD" print-cflags)
LIBS=$(make --no-print-directory -s BACKEND=sdl2 BUILD="$BUILD" print-libs)
if ! timeout 120 "$CC" -std=c99 -Wall -Wextra -Werror -o "$OUT/xinject" scripts/xinject.c -lX11 -l:libXtst.so.6 </dev/null ||
    ! timeout 120 "$CC" -std=c99 -Wall -Wextra -Werror -o "$OUT/xshot" scripts/xshot.c -lX11 </dev/null; then
    echo "dialog-test: cannot build scripts/xinject.c and scripts/xshot.c"
    exit 2
fi

fail=0
verdict() { # NAME PROBLEM: the problem is empty when all is well
    if [ -n "$2" ]; then
        echo "FAIL $1: $2"
        fail=$((fail + 1))
    else
        echo "ok   $1"
    fi
}

oracle() { # NAME
    QB64PE="$QB64PE" scripts/with-qb64pe-lock.sh timeout 300 "$QB64PE" -x -q -m "conformance/dialog-tools/$1.bas" -o "$OUT/$1.oracle" \
        </dev/null >"$OUT/$1.qb64pe.log" 2>&1
    [ -x "$OUT/$1.oracle" ] || { tail -n 5 "$OUT/$1.qb64pe.log"; echo "dialog-test: qb64pe cannot compile $1"; exit 2; }
}
ours() { # NAME
    # shellcheck disable=SC2086
    if ! timeout 60 build/qbooster "conformance/dialog-tools/$1.bas" -o "$OUT/$1.c" </dev/null >"$OUT/$1.log" 2>&1 ||
        ! timeout 300 "$CC" $CFLAGS -Iruntime/core -o "$OUT/$1.prog" "$OUT/$1.c" $LIBS </dev/null >>"$OUT/$1.log" 2>&1; then
        tail -n 8 "$OUT/$1.log"
        echo "dialog-test: qbooster cannot build $1"
        exit 2
    fi
}
for p in answers window; do oracle "$p"; done
for p in answers window box signal; do ours "$p"; done

. scripts/dialog-lib.sh
# run NAME [VAR=VALUE...] [-- COMMAND...]: the program in its directory, under COMMAND if there is one
run() {
    local dir="$OUT/$1" vars=() status xvfb
    shift
    while [ $# -gt 0 ] && [ "$1" != -- ]; do
        vars+=("$1")
        shift
    done
    [ $# -gt 0 ] && shift
    xvfb=$(command -v "$XVFB_RUN")
    (cd "$dir/work" && env -u WAYLAND_DISPLAY -u XDG_CURRENT_DESKTOP -u XDG_SESSION_DESKTOP -u SSH_TTY \
        SDL_VIDEODRIVER=x11 SDL_AUDIODRIVER=dummy QBRT_WINDOW_REQUIRED=1 QBOOSTER_DIALOG_DIR="$dir/calls" ${vars[@]+"${vars[@]}"} \
        timeout 90 "$xvfb" -a -s "-screen 0 1280x1024x24 -fp $ROOT/runtime/tests/dialogs/fonts,built-ins" "$@" "$(command -v env)" PATH="$dir/bin" ./prog) \
        </dev/null >"$dir/stdout.txt" 2>"$dir/stderr.txt"
    status=$?
    [ "$status" -eq 0 ] || echo "exit $status: $(grep -h '^xinject:\|^xshot:\|^sdl2:' "$dir/stderr.txt" "$dir/stdout.txt" | head -n 1)"
}
tool_of() { head -z -n 1 "$OUT/$1/calls/args.$2" 2>/dev/null | tr -d '\0'; }

# 1. the answers of each tool
for tool in zenity kdialog; do
    dialog_setup "$tool-oracle" "$OUT/answers.oracle" "$tool"
    dialog_setup "$tool" "$OUT/answers.prog" "$tool"
    dialog_answers "$tool-oracle" "$tool"
    dialog_answers "$tool" "$tool"
    bad=$(run "$tool-oracle")$(run "$tool")
    if ! grep -q '^end' "$OUT/$tool-oracle/work/result.txt" || ! diff <(dialog_result "$tool-oracle") <(dialog_result "$tool") >"$OUT/$tool/diff.txt"; then
        bad="$bad the results differ (< qb64pe, > qbooster): $(head -n 10 "$OUT/$tool/diff.txt")"
    fi
    verdict "$tool: the program's results are qb64pe's" "$bad"
    dialog_args "$tool" >"$OUT/$tool.args"
    verdict "$tool: its arguments" "$(diff "runtime/tests/dialogs/$tool.args" "$OUT/$tool.args" 2>&1 | head -n 10)"
    verdict "$tool: no file of the program is open in it" "$(dialog_open_files "$tool")"
    verdict "$tool: no string ran as a command" "$(find "$OUT/$tool" -name 'pwned*' | head -n 3)"
done

# scripts/dialog-osascript-test.sh has no qb64pe and compares with this file
dialog_result zenity-oracle >"$OUT/result.txt"
verdict "runtime/tests/dialogs/result.txt is what qb64pe gives" "$(diff runtime/tests/dialogs/result.txt "$OUT/result.txt" 2>&1 | head -n 10)"

# 2. the choice of the tool; call 1 is an input box, call 27 a notification, call 30 a file dialog after the notifications
dialog_setup both "$OUT/answers.prog" zenity kdialog notify-send
verdict "zenity before kdialog, notify-send for a notification only" \
    "$(run both)$([ "$(tool_of both 1) $(tool_of both 27) $(tool_of both 30)" = "zenity notify-send zenity" ] || echo "$(tool_of both 1), $(tool_of both 27) and $(tool_of both 30)")"
dialog_args both | sed -n '/^== 30$/q; /^== 27$/,$p' >"$OUT/notify-send.args"
verdict "notify-send: its arguments" "$(diff runtime/tests/dialogs/notify-send.args "$OUT/notify-send.args" 2>&1 | head -n 10)"
dialog_setup kde "$OUT/answers.prog" zenity kdialog
verdict "kdialog before zenity on KDE" "$(run kde XDG_CURRENT_DESKTOP=KDE)$([ "$(tool_of kde 1) $(tool_of kde 27)" = "kdialog kdialog" ] || echo "$(tool_of kde 1) and $(tool_of kde 27)")"
dialog_setup none "$OUT/answers.prog"
verdict "no tool: every dialog is cancelled" "$(run none)$(dialog_result none | grep -v '\[0\?\]$')$(dialog_result none | grep -q '^end' || echo 'the program did not end')"
dialog_setup nodisplay "$OUT/answers.prog" zenity
(cd "$OUT/nodisplay/work" && env -u DISPLAY -u WAYLAND_DISPLAY SDL_AUDIODRIVER=dummy QBOOSTER_DIALOG_DIR="$OUT/nodisplay/calls" PATH="$OUT/nodisplay/bin" \
    /usr/bin/timeout 60 ./prog </dev/null >/dev/null 2>&1)
verdict "no display: no tool is run" "$(ls "$OUT/nodisplay/calls")$(dialog_result nodisplay | grep -q '^end' || echo 'the program did not end')"

# 3. an answer as it is
dialog_setup exact "$OUT/answers.prog" zenity
dialog_answer exact 1 0 '  two  spaces, a * and a\ttab  \n'
verdict "an answer is not changed" "$(run exact)$(dialog_result exact | head -n 1 | grep -qxF "$(printf 'input [  two  spaces, a * and a\ttab  ]')" || dialog_result exact | head -n 1)"

# 4. SIGCHLD ignored
no_status=(env --ignore-signal=CHLD)
for side in oracle prog; do
    dialog_setup "ignored-$side" "$OUT/answers.$side" zenity
    dialog_answers "ignored-$side" zenity
done
bad=$(run ignored-oracle -- "${no_status[@]}")$(run ignored-prog -- "${no_status[@]}")
verdict "SIGCHLD ignored: the program's results are qb64pe's" "$bad$(diff <(dialog_result ignored-oracle) <(dialog_result ignored-prog) | head -n 10)"
for exec in straight host; do
    n=signal-$exec
    dialog_setup "$n" "$OUT/signal.prog" zenity
    dialog_answer "$n" 1 0 'typed\n'
    bad=$(run "$n" QBRT_EXEC=$exec -- "${no_status[@]}")
    [ "$(dialog_result "$n")" = '[typed]' ] || bad="$bad the program got '$(dialog_result "$n")'"
    before=$(cut -f2 "$OUT/$n/work/before.txt") after=$(cut -f2 "$OUT/$n/work/after.txt")
    [ $((0x${before:-0} >> 16 & 1)) -eq 1 ] || bad="$bad the signal was not ignored before the dialog ($before)"
    [ "$before" = "$after" ] || bad="$bad ignored before: $before, after: $after"
    verdict "SIGCHLD ignored: still so after a dialog ($exec)" "$bad"
done

# 5. the window while a dialog is open
for side in oracle straight host; do
    n=window-$side
    exe=$OUT/window.prog
    [ "$side" = oracle ] && exe=$OUT/window.oracle
    dialog_setup "$n" "$exe" zenity
    echo "$OUT/$n/work/done" >"$OUT/$n/calls/until.1"
    dialog_answer "$n" 1 0 'after\n'
    mkdir "$OUT/$n/pics"
    vars=()
    [ "$side" = host ] && vars=(QBRT_EXEC=host)
    bad=$(run "$n" ${vars[@]+"${vars[@]}"} -- "$OUT/xshot" -n 10 -i 40 -o "$OUT/$n/pics" -l "$OUT/$n/shots.txt" "$OUT/$n/calls/args.1" done --)
    [ "$(dialog_result "$n")" = after ] || bad="$bad the program got '$(dialog_result "$n")'"
    awk '{print $1, $2}' "$OUT/$n/shots.txt" >"$OUT/$n/set.txt"
    [ "$(cut -d' ' -f2 "$OUT/$n/set.txt")" = 200x120 ] || bad="$bad shown: $(tr '\n' ' ' <"$OUT/$n/set.txt")"
    [ "$side" = oracle ] || cmp -s "$OUT/window-oracle/set.txt" "$OUT/$n/set.txt" || bad="$bad the picture is not qb64pe's"
    verdict "the window is drawn while a dialog is open ($side)" "$bad"
    [ "$side" = oracle ] && continue
    n=close-$side
    dialog_setup "$n" "$exe" zenity
    echo "$OUT/$n/work/never" >"$OUT/$n/calls/until.1"
    printf 'wait %s\nclose\n' ../calls/args.1 >"$OUT/$n/work/keys.txt"
    bad=$(run "$n" ${vars[@]+"${vars[@]}"} -- "$OUT/xinject" keys.txt --)
    [ ! -e "$OUT/$n/work/result.txt" ] || bad="$bad the program went on"
    ! kill -0 "$(cat "$OUT/$n/calls/pid.1")" 2>/dev/null || bad="$bad the tool still runs"
    verdict "closing the window ends the program and the tool ($side)" "$bad"
done

# 6. SDL's message box: Return with each default button, Escape, the close button, the statement
box_expect() { # TYPE
    case $1 in
    ok) printf 'default 0  1 \ndefault 1  1 \ndefault 2  1 \nEscape 1 \n' ;;
    okcancel | yesno) printf 'default 0  0 \ndefault 1  1 \ndefault 2  1 \nEscape 0 \n' ;;
    yesnocancel) printf 'default 0  0 \ndefault 1  1 \ndefault 2  2 \nEscape 0 \n' ;;
    esac
    printf 'closed 0 \nstatement\n'
}
for type in ok okcancel yesno yesnocancel ignored; do
    n=box-$type
    under=()
    [ "$type" = ignored ] && under=("${no_status[@]}") && type=yesnocancel
    dialog_setup "$n" "$OUT/box.prog"
    mv "$OUT/$n/work/prog" "$OUT/$n/work/box"
    # the shell gives SIGCHLD its default action, so the command that ignores it comes after it
    printf '#!/bin/sh\nexec %s ./box %s\n' "${under[*]}" "$type" >"$OUT/$n/work/prog"
    chmod +x "$OUT/$n/work/prog"
    for step in 0:Return 1:Return 2:Return 3:Escape 4:close 5:Return; do
        printf 'wait ask%s\nfocus in\n' "${step%:*}" # focus waits for the new window, a key does not
        if [ "${step#*:}" = close ]; then echo close; else echo "tap ${step#*:}"; fi
    done >"$OUT/$n/work/keys.txt"
    bad=$(run "$n" -- "$OUT/xinject" keys.txt --)
    diff <(box_expect "$type") <(dialog_result "$n") >"$OUT/$n/diff.txt" || bad="$bad $(cat "$OUT/$n/diff.txt")"
    verdict "message box, $type${under:+, SIGCHLD ignored}" "$bad"
done

if [ "$fail" -ne 0 ]; then
    echo "dialog-test: $fail failed"
    exit 1
fi
echo "dialog-test: all passed"
