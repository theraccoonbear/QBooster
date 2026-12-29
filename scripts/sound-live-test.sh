#!/usr/bin/env bash
# What SOUND and PLAY start is heard whatever the program does next, and voices started at different
# moments are heard together (docs/adr/1622-*.md). qb64pe does both; the numbers are in #622.
#
# usage: scripts/sound-live-test.sh          the headless backend, playing in real time
#        BACKEND=sdl2 scripts/sound-live-test.sh   the sdl2 backend under SDL's disk driver, which writes
#                                            what the device plays to a file in real time
#
# Checks, straight through and host-driven:
#   - a tune of a second reaches the device while the program waits for a line, waits at END, loops on
#     INKEY$, on TIMER or on _DISPLAY, or only computes;
#   - a sound on another voice, started half a second or so into a tune of four seconds after an
#     answered question, a loop on INKEY$ and a loop that only computes, is heard with the tune, not
#     after it: what is heard lasts as long as the tune. So are the samples of _SNDRAW after an
#     answered question.
#
# Environment: CC (default cc), QBOOSTER_RUN_TIMEOUT (seconds, default 20).
set -uo pipefail

ROOT=$(cd "$(dirname "$0")/.." && pwd -P)
CC=${CC:-cc}
RUN_TIMEOUT=${QBOOSTER_RUN_TIMEOUT:-20}
cd "$ROOT" || exit 2
mkdir -p build
T=$(mktemp -d "$ROOT/build/sound-live-XXXXXX")
trap 'rm -rf "$T"' EXIT
timeout 600 make --no-print-directory -s all >"$T/make.log" 2>&1 || { tail -n 30 "$T/make.log"; echo "sound-live-test: build failed"; exit 2; }
CFLAGS=$(make --no-print-directory -s print-cflags)
LIBS=$(make --no-print-directory -s print-libs)
if [ "$(make --no-print-directory -s print-target)" != native ]; then
    echo "sound-live-test: native only"
    exit 0
fi
"$CC" -std=c99 -Wall -Wextra -O2 -o "$T/trim" scripts/sound-trim.c || exit 2

fail=0
check() { # NAME CONDITION-EXIT-STATUS
    if [ "$2" -eq 0 ]; then echo "ok   $1"; else echo "FAIL $1"; fail=$((fail + 1)); fi
}

if [ "${BACKEND:-}" = sdl2 ]; then
    kind=raw
    device=(-u QBRT_AUDIO_DRAIN -u QBRT_EXEC SDL_VIDEODRIVER=dummy SDL_AUDIODRIVER=disk "SDL_DISKAUDIOFILE=$T/heard" QBRT_AUDIO_REQUIRED=1)
else
    kind=wav
    device=(QBRT_AUDIO_DRAIN=realtime "QBRT_AUDIO_WAV=$T/heard")
fi

# the frames between the first and the last that are not silent
heard() {
    [ -f "$T/heard" ] || { echo 0; return; }
    "$T/trim" $kind "$T/heard" "$T/trimmed" 2>/dev/null || echo 0
}

written() { # the frames of the raw file, silent ones too
    echo $(($(wc -c <"$T/heard") / 8))
}

rate() { # what the program says of the device
    local r=0
    [ ! -f "$T/rate" ] || r=$(tr -cd 0-9 <"$T/rate")
    echo "${r:-0}"
}

build() { # NAME, from $T/NAME.bas
    timeout 30 build/qbooster "$T/$1.bas" -o "$T/$1.c" </dev/null &&
        timeout 120 "$CC" $CFLAGS -Iruntime/core -o "$T/$1" "$T/$1.c" $LIBS
}

# start NAME MODE: the program, with a question's answer to come through file descriptor 9
start() {
    local mode=(QBRT_EXEC=)
    [ "$2" = straight ] || mode=(QBRT_EXEC=host)
    rm -f "$T/heard" "$T/answer" "$T/go" "$T/done" "$T/rate" "$T/over"
    mkfifo "$T/answer" && [ ! -e "$T/heard" ] || { echo "sound-live-test: cannot set up $1"; exit 2; }
    exec 9<>"$T/answer"
    (cd "$T" && exec env "${device[@]}" "${mode[@]}" timeout "$RUN_TIMEOUT" "./$1" <"$T/answer" >"$T/out" 2>"$T/err") &
    pid=$!
}

until_heard() { # FRAMES: 0 once so many are heard, 1 when the program ends or 8 seconds pass before
    local i
    for ((i = 0; i < 80; i++)); do
        [ "$(heard)" -lt "$1" ] || return 0
        kill -0 "$pid" 2>/dev/null || return 1
        sleep 0.1
    done
    return 1
}

# Until the tune is written: 0 then, 1 when the program ends or 15 seconds pass before. PLAY(n) counts by the clock, and
# SDL's disk driver can be slower, so there it is what the device has taken that counts: FROM frames were in the file
# with 20000 of the tune heard, and 4.2 seconds of frames more are past its end, also with a sound after it.
until_played() { # FROM
    local i rate
    for ((i = 0; i < 150; i++)); do
        rate=$(rate)
        if [ $kind = wav ]; then
            [ ! -e "$T/over" ] || return 0
        elif [ "$rate" -gt 0 ] && [ "$(written)" -ge $(($1 + rate * 42 / 10)) ]; then
            return 0
        fi
        kill -0 "$pid" 2>/dev/null || return 1
        sleep 0.1
    done
    return 1
}

i=0
while IFS='|' read -r what header wait; do
    i=$((i + 1))
    printf '%b\nPLAY "MBT240L4CDEF"\n%b\n' "$header" "$wait" >"$T/w$i.bas"
    build "w$i"; check "$what: builds" $?
    for mode in straight host; do
        start "w$i" $mode
        until_heard 40000; check "$what: the tune is heard meanwhile, $mode" $?
        kill "$pid" 2>/dev/null
        wait "$pid" 2>/dev/null
        exec 9>&-
    done
done <<'EOF'
LINE INPUT|$CONSOLE:ONLY|LINE INPUT a$
END|$CONSOLE:ONLY|END
a loop on INKEY$|$CONSOLE:ONLY|DO: LOOP UNTIL INKEY$ = "x"
a loop on TIMER|$CONSOLE:ONLY|t = TIMER: DO: LOOP UNTIL TIMER > t + 100
a loop on _DISPLAY|SCREEN _NEWIMAGE(64, 64, 32)|DO: _DISPLAY: LOOP
a loop that only computes|$CONSOLE:ONLY|DO: x = x + 1: IF x > 100 THEN x = 0\nLOOP
EOF

# The second sound, on another voice or by _SNDRAW, is on the right only, so that it is known to be heard.
voice1='SOUND 880, 9.1, , 1, , , 1'
raw='FOR n = 1 TO 24000: _SNDRAW 0, 0.25: NEXT\nDO: _LIMIT 50: LOOP UNTIL _SNDRAWLEN = 0'
i=0
while IFS='|' read -r what sound wait; do
    i=$((i + 1))
    printf '$CONSOLE:ONLY\nDEFLNG A-Z\nPLAY "MBT60L4CDEF"\nOPEN "rate" FOR OUTPUT AS #1: PRINT #1, _SNDRATE: CLOSE\n%b\n%b\nDO: _LIMIT 50: LOOP UNTIL PLAY(0) + PLAY(1) = 0\nOPEN "over" FOR OUTPUT AS #1: CLOSE\nDO: _LIMIT 50: LOOP UNTIL _FILEEXISTS("done")\nSYSTEM\n' "$wait" "${!sound}" >"$T/v$i.bas"
    build "v$i"; check "$what: builds" $?
    for mode in straight host; do
        start "v$i" $mode
        until_heard 20000
        from=$(written)
        : >"$T/go"
        echo x >&9
        until_played "$from"; played=$?
        : >"$T/done"
        wait "$pid"; status=$?
        exec 9>&-
        n=$(heard)
        right=$(od -An -v -tfF -w8 "$T/trimmed" | awk '{ d = $2 - $1 } d > 0.01 || d < -0.01 { n++ } END { print n + 0 }')
        rate=$(rate)
        # the tune is four seconds with the pause after its last note, 3.87 without
        [ $played -eq 0 ] && [ $status -eq 0 ] && [ "$rate" -gt 0 ] && [ "$n" -ge $((rate * 375 / 100)) ] && [ "$n" -le $((rate * 415 / 100)) ] && [ "$right" -ge 20000 ] && [ "$right" -le 24000 ]
        check "$what is heard with the tune, $mode ($n frames, both in $right)" $?
    done
done <<'EOF'
a second voice after an answered question|voice1|LINE INPUT a$
raw samples after an answered question|raw|LINE INPUT a$
a second voice after a loop on INKEY$|voice1|DO: k$ = INKEY$: LOOP UNTIL _FILEEXISTS("go")
a second voice after a loop that only computes|voice1|FOR i = 1 TO 100000000: x = x + 1: IF x > 100 THEN x = 0\nNEXT
EOF

if [ "$fail" -ne 0 ]; then
    echo "sound-live-test: $fail failed"
    exit 1
fi
echo "sound-live-test: all passed"
