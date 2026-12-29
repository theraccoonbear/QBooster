#!/usr/bin/env bash
# END in a program without $CONSOLE waits for a key (docs/adr/1628-*.md). The
# conformance cases (win_end_key*, win_end_code, ...) pin what qb64pe does
# that a program can see: the status, the output before END, that a key ends
# it. What they cannot show, this script checks on the headless backend:
#   - the prompt END leaves on the display page, against the cells and pixels
#     of the hand-made cases win_end_prompt_text and win_end_prompt_gfx, which
#     qb64pe blessed (END's text goes where nothing can read it back, so the
#     program is the hand-made case up to libqb's steps, with END in their
#     place, and runtime/tests/end_wait/dump.c reads the page at exit);
#   - END waits while the input script has steps left (a step that never
#     comes holds it until the run limit), and ends on the key that comes;
#   - with no key to come (no script, or only steps that are not keys) it
#     stops with the message and status 1;
#   - a key already buffered when END begins does not end it (END drops it);
#   - INPUT on the screen waits, takes the script's keys, and stops the same way
#     when none can come (docs/adr/1599-*.md); so does INPUT$, which in a $CONSOLE:ONLY program
#     never gets a key;
#   - the music of PLAY reaches the device while a console program waits for a line, at INPUT, LINE INPUT
#     and END's prompt, straight through and host-driven (docs/adr/1339-*.md). qb64pe plays it then.
# With BACKEND=sdl2 the programs' text page is shown in a window (ADR-1655), which can always take a
# key, so the checks of the stop with no key to come expect END to wait instead.
#
# The compiler is make's (make --no-print-directory -s print-cc).
# Environment: QBOOSTER_RUN_TIMEOUT (seconds, default 10).
set -uo pipefail

ROOT=$(cd "$(dirname "$0")/.." && pwd -P)
RUN_TIMEOUT=${QBOOSTER_RUN_TIMEOUT:-10}
T=$(mktemp -d "$ROOT/build/end-wait-XXXXXX" 2>/dev/null || mktemp -d)
trap 'rm -rf "$T"' EXIT
cd "$ROOT" || exit 2
mkdir -p "$ROOT/build"
timeout 300 make --no-print-directory -s all >"$T/make.log" 2>&1 || { tail -n 30 "$T/make.log"; echo "end-wait-test: build failed"; exit 2; }
CFLAGS=$(make --no-print-directory -s print-cflags)
LIBS=$(make --no-print-directory -s print-libs)
CC=$(make --no-print-directory -s print-cc)
target=$(make --no-print-directory -s print-target)
if [ "$target" != native ]; then
    echo "end-wait-test: native only"
    exit 0
fi
# A window backend (BACKEND=sdl2) shows the text page of these programs (ADR-1655), so its window can
# always take a key, as qb64pe's: END waits where the headless backend stops with no key to come. The
# checks of that stop expect the wait (status 124 at the limit) there.
WINDOW=0
[ "${BACKEND:-}" = sdl2 ] && WINDOW=1

fail=0
check() { # NAME CONDITION-EXIT-STATUS
    if [ "$2" -eq 0 ]; then echo "ok   $1"; else echo "FAIL $1"; fail=$((fail + 1)); fi
}

# build SOURCE.bas NAME [EXTRA.c]: $T/NAME
build() {
    mkdir -p "$T/$2"
    timeout 30 build/qbooster "$1" -o "$T/$2/$2.c" &&
        timeout 120 "$CC" $CFLAGS -Iruntime/core -Iruntime/gfx -o "$T/$2/$2" "$T/$2/$2.c" ${3:+"$3"} $LIBS
}

# run NAME LIMIT SCRIPT [VAR=VALUE...]: stdout to $T/NAME/out, stderr to
# $T/NAME/err, the status to $T/NAME/status; SCRIPT is the input script's text
run() {
    local name=$1 limit=$2 script=$3
    shift 3
    rm -f "$T/$name"/ready "$T/$name"/r1 "$T/$name"/r2 "$T/$name"/out "$T/$name"/err
    printf '%s' "$script" >"$T/$name/script.txt"
    (cd "$T/$name" && env -u QBRT_INPUT QBRT_INPUT="$T/$name/script.txt" "$@" timeout "$limit" "./$name" </dev/null 2>"$T/$name/err" |
        head -c 65536 >"$T/$name/out"
        echo "${PIPESTATUS[0]}" >"$T/$name/status")
}

status() { cat "$T/$1/status"; }

# the prompt on the display page: the hand-made case up to libqb's steps, END after
for kind in text gfx; do
    sed '/^_DEST _DISPLAY/,$d' "conformance/win_end_prompt_$kind.bas" >"$T/prompt_$kind.bas"
    printf 'END\n' >>"$T/prompt_$kind.bas"
    build "$T/prompt_$kind.bas" "prompt_$kind" runtime/tests/end_wait/dump.c; check "prompt_$kind builds" $?
    run "prompt_$kind" "$RUN_TIMEOUT" $'tap Escape\ntap Escape\n' END_DUMP=$kind
    [ "$(status "prompt_$kind")" = 0 ]; check "$kind: END ends on a key" $?
    # the cases print through /dev/stdout (CRLF); the dump writes the same bytes
    cmp -s "$T/prompt_$kind/out" "conformance/expected/win_end_prompt_$kind.txt"
    check "$kind: END leaves the cells of the hand-made case" $?
done

# a window program: win_end_key.bas, which writes ready, then ENDs
build conformance/win_end_key.bas key; check "win_end_key builds" $?
run key 3 $'wait never-created\ntap Escape\n'
[ "$(status key)" = 124 ]; rc=$?; check "a step that never comes holds END (status $(status key), want 124)" $rc
run key "$RUN_TIMEOUT" $'wait ready\ntap Escape\ntap Escape\n'
[ "$(status key)" = 0 ] && cmp -s "$T/key/out" conformance/expected/win_end_key.txt
check "a key from the script ends END with status 0 and the output before it" $?
if [ "$WINDOW" -eq 0 ]; then
    run key "$RUN_TIMEOUT" ''
    [ "$(status key)" = 1 ] && [ "$(head -n 1 "$T/key/err")" = 'qbrt: END in a program without $CONSOLE: no key can arrive to end its wait' ]
    check "an empty script: the message and status 1" $?
    run key "$RUN_TIMEOUT" $'move 1 1\n'
    [ "$(status key)" = 1 ] && grep -q 'no key can arrive' "$T/key/err"
    check "a script of no key presses: the message and status 1" $?
else
    run key 3 $'move 1 1\n'
    [ "$(status key)" = 124 ] && ! grep -q 'no key can arrive' "$T/key/err"
    check "a window and a script of no key presses: END waits for a key (status 124)" $?
fi
run key "$RUN_TIMEOUT" $'wait ready\ntap a\ntap a\n'
[ "$(status key)" = 0 ]; check "any key ends END" $?
if [ "$WINDOW" -eq 0 ]; then
    run key "$RUN_TIMEOUT" $'tap Escape\n'
    [ "$(status key)" = 1 ]; check "the only key, arriving before END begins, is dropped (status 1)" $?
else
    run key 3 $'tap Escape\n'
    [ "$(status key)" = 124 ]; check "the only key, arriving before END begins, is dropped and the window's END waits (status 124)" $?
fi

# the exit code after the key
build conformance/win_end_code.bas code; check "win_end_code builds" $?
run code "$RUN_TIMEOUT" $'wait ready\ntap Escape\ntap Escape\n'
[ "$(status code)" = 7 ]; rc=$?; check "END 7 ends with status 7 after the key (status $(status code))" $rc

# a key buffered before END is dropped: _KEYHIT reads it, INKEY$ still holds it
build conformance/win_end_key_drop.bas drop; check "win_end_key_drop builds" $?
if [ "$WINDOW" -eq 0 ]; then
    run drop "$RUN_TIMEOUT" $'wait r1\ntap a\nwait r2\n'
    [ "$(status drop)" = 1 ] && grep -q 'no key can arrive' "$T/drop/err" && cmp -s "$T/drop/out" conformance/expected/win_end_key_drop.txt
    check "the key buffered before END does not end it (END drops it)" $?
else
    run drop 3 $'wait r1\ntap a\nwait r2\n'
    [ "$(status drop)" = 124 ] && cmp -s "$T/drop/out" conformance/expected/win_end_key_drop.txt
    check "the key buffered before END does not end it (END drops it, and the window's END waits)" $?
fi
run drop "$RUN_TIMEOUT" $'wait r1\ntap a\nwait r2\ntap Escape\ntap Escape\n'
[ "$(status drop)" = 0 ]; check "a key after END began ends it" $?

# the screen hidden: no prompt, no wait, with no script at all
build conformance/win_end_hidden.bas hidden; check "win_end_hidden builds" $?
run hidden "$RUN_TIMEOUT" ''
[ "$(status hidden)" = 0 ] && cmp -s "$T/hidden/out" conformance/expected/win_end_hidden.txt
check "\$SCREENHIDE: END ends at once, status 0" $?

# INPUT on the screen waits for keys in the same way (docs/adr/1599-*.md)
printf 'INPUT "Name"; a$\nOPEN "/dev/stdout" FOR APPEND AS #1\nPRINT #1, "got "; a$\nSYSTEM\n' >"$T/input.bas"
build "$T/input.bas" input; check "a program with INPUT builds" $?
run input "$RUN_TIMEOUT" $'tap a\ntap Return\n'
[ "$(status input)" = 0 ] && grep -q '^got a' "$T/input/out"; check "INPUT takes the script's keys" $?
run input 3 $'tap a\nwait never-created\n'
[ "$(status input)" = 124 ]; check "a step that never comes holds INPUT" $?
if [ "$WINDOW" -eq 0 ]; then
    for script in '' $'tap a\ntap Left\n'; do
        run input "$RUN_TIMEOUT" "$script"
        [ "$(status input)" = 1 ] && [ "$(cat "$T/input/err")" = 'qbrt: INPUT on the screen: no key can arrive' ] && [ ! -s "$T/input/out" ]
        check "INPUT with no key to come ($(printf %s "$script" | wc -l) steps): the message and status 1" $?
    done
else
    run input 3 ''
    [ "$(status input)" = 124 ] && [ ! -s "$T/input/err" ]; check "a window and no script: INPUT waits for a key (status 124)" $?
fi

# INPUT$ from the keyboard, too; its keys never come from stdin
printf 'a$ = INPUT$(2)\nOPEN "/dev/stdout" FOR APPEND AS #1\nPRINT #1, "got "; a$\nSYSTEM\n' >"$T/keys.bas"
build "$T/keys.bas" keys; check "a program with INPUT\$ builds" $?
run keys "$RUN_TIMEOUT" $'tap a\ntap b\n'
[ "$(status keys)" = 0 ] && grep -q '^got ab' "$T/keys/out"; check "INPUT\$ takes the script's keys" $?
run keys 3 $'tap a\nwait never-created\n'
[ "$(status keys)" = 124 ]; check "a step that never comes holds INPUT\$" $?
no_key='qbrt: INPUT$ from the keyboard: no key can arrive'
if [ "$WINDOW" -eq 0 ]; then
    run keys "$RUN_TIMEOUT" $'tap a\n'
    [ "$(status keys)" = 1 ] && [ "$(cat "$T/keys/err")" = "$no_key" ] && [ ! -s "$T/keys/out" ]
    check "INPUT\$ with too few keys to come: the message and status 1" $?
else
    run keys 3 $'tap a\n'
    [ "$(status keys)" = 124 ] && [ ! -s "$T/keys/err" ]; check "a window and too few keys: INPUT\$ waits (status 124)" $?
fi
printf '$CONSOLE:ONLY\nPRINT "start"\na$ = INPUT$(1)\nPRINT "got "; a$\nSYSTEM\n' >"$T/keys_console.bas"
build "$T/keys_console.bas" keys_console; check "a console program with INPUT\$ builds" $?
run keys_console "$RUN_TIMEOUT" ''
[ "$(status keys_console)" = 1 ] && [ "$(cat "$T/keys_console/err")" = "$no_key" ] && [ "$(cat "$T/keys_console/out")" = start ]
check "INPUT\$ in a console program, which no key reaches: the message and status 1" $?

# Music while a console program waits for a line. The line comes from here once the tune, a second long, has
# reached the device, or after 5 seconds without it.
heard() { # WAV FRAMES
    local i
    for ((i = 0; i < 100; i++)); do
        [ -f "$1" ] && [ $(($(wc -c <"$1") - 44)) -ge $(($2 * 8)) ] && { echo music; return; }
        sleep 0.05
    done
    echo silence
}
music='PLAY "MBT240L4CDEF"' frames=40000
for wait in 'INPUT a$' 'LINE INPUT a$' END; do
    name=music_${wait%% *}
    printf '$CONSOLE:ONLY\n%s\n%s\nPRINT "got "; a$\nSYSTEM\n' "$music" "$wait" >"$T/$name.bas"
    build "$T/$name.bas" "$name"; check "a program with music and $wait builds" $?
    for mode in straight host; do
        exec_mode=(-u QBRT_EXEC)
        [ $mode = straight ] || exec_mode=(QBRT_EXEC=host)
        rm -f "$T/$name/tune.wav"
        heard "$T/$name/tune.wav" $frames | tee "$T/$name/line" |
            env "${exec_mode[@]}" QBRT_AUDIO_WAV="$T/$name/tune.wav" timeout "$RUN_TIMEOUT" "$T/$name/$name" >"$T/$name/out" 2>"$T/$name/err"
        [ "${PIPESTATUS[2]}" = 0 ] && [ "$(cat "$T/$name/line")" = music ] && { [ "$wait" = END ] || grep -q 'got music$' "$T/$name/out"; }
        check "music is heard while $wait waits, $mode" $?
    done
done

if [ "$fail" -ne 0 ]; then
    echo "end-wait-test: $fail failed"
    exit 1
fi
echo "end-wait-test: passed"
