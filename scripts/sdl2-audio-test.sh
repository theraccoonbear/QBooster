#!/usr/bin/env bash
# Live audio of the sdl2 backend (docs/adr/1057-*.md).
#
# usage: scripts/sdl2-audio-test.sh   (needs SDL2's development files: run it
#                                      through scripts/dev.sh)
#
# Builds the runtime with BACKEND=sdl2 and runs conformance cases under SDL's
# disk audio driver, which writes what the device plays to a file in real
# time. Checks that:
#   - snd_raw_play and snd_raw_realtime print their blessed output on the device;
#   - what the device played, with the silence it filled underruns with left
#     out, is frame for frame the QBRT_AUDIO_WAV capture of what was pushed
#     (snd_raw_play pushes no all-zero frame), at the rate the WAV header gives;
#   - QBRT_AUDIO_DRAIN=never opens no device and keeps the accumulating queue;
#   - a program without sound opens no device;
#   - the frames that the voices of SOUND and PLAY make on the device are qb64pe's, and they are heard
#     whatever the program does (docs/adr/1622-*.md: sound-oracle.sh --device, sound-live-test.sh);
#   - the thread sanitizer finds no race between the program and the audio thread;
#   - with no usable driver the program says so on stderr and the queue
#     drains in real time (snd_raw_drain), and QBRT_AUDIO_REQUIRED=1 makes
#     that an exit with status 1.
#
# Environment: CC (default cc), QBOOSTER_RUN_TIMEOUT (seconds, default 20).
set -uo pipefail

ROOT=$(cd "$(dirname "$0")/.." && pwd -P)
CC=${CC:-cc}
RUN_TIMEOUT=${QBOOSTER_RUN_TIMEOUT:-20}
T=$(mktemp -d)
trap 'rm -rf "$T"' EXIT
cd "$ROOT" || exit 2
timeout 600 make --no-print-directory -s BACKEND=sdl2 all >"$T/make.log" 2>&1 || { tail -n 30 "$T/make.log"; echo "sdl2-audio-test: build failed"; exit 2; }
CFLAGS=$(make --no-print-directory -s BACKEND=sdl2 print-cflags)
LIBS=$(make --no-print-directory -s BACKEND=sdl2 print-libs)

fail=0
check() { # NAME CONDITION-EXIT-STATUS
    if [ "$2" -eq 0 ]; then echo "ok   $1"; else echo "FAIL $1"; fail=$((fail + 1)); fi
}

build() { # NAME
    timeout 30 build/qbooster "conformance/$1.bas" -o "$T/$1.c" &&
        timeout 120 "$CC" $CFLAGS -Iruntime/core -o "$T/$1" "$T/$1.c" $LIBS
}

# run NAME DIR [VAR=VALUE...]: a fresh DIR with the executable in DIR/bin,
# started from DIR; stdout to DIR/out.txt, stderr to DIR/err.txt, the exit
# status to DIR/status.
run() {
    local name=$1 dir=$2
    shift 2
    mkdir -p "$dir/bin"
    cp "$T/$name" "$dir/bin/$name"
    (cd "$dir" && env -u QBRT_AUDIO_WAV -u QBRT_AUDIO_DRAIN -u QBRT_AUDIO_REQUIRED SDL_VIDEODRIVER=dummy "$@" \
        timeout "$RUN_TIMEOUT" "bin/$name" </dev/null 2>"$dir/err.txt" | head -c 65536 >"$dir/out.txt"
        echo "${PIPESTATUS[0]}" >"$dir/status")
}

same_output() { # DIR NAME
    [ "$(cat "$1/status")" = 0 ] && cmp -s "$1/out.txt" "conformance/expected/$2.txt"
}

# The 8-byte stereo float frames of a file from byte offset SKIP on, one hex
# line each, all-zero frames left out.
frames() { # FILE SKIP
    tail -c +$(($2 + 1)) "$1" | od -An -v -tx8 -w8 | tr -d ' ' | grep -v '^0000000000000000$'
}

u32() { od -An -tu4 -j "$2" -N 4 "$1" | tr -d ' '; }

for c in snd_raw_play snd_raw_realtime snd_raw snd_raw_drain; do
    build "$c"; check "$c builds" $?
done

d=$T/disk
run snd_raw_play "$d" SDL_AUDIODRIVER=disk SDL_DISKAUDIOFILE="$d/disk.raw" QBRT_AUDIO_REQUIRED=1 QBRT_AUDIO_WAV=cap.wav
same_output "$d" snd_raw_play; check "disk: snd_raw_play output" $?
! grep -q '^sdl2:' "$d/err.txt"; check "disk: no message from the backend (SDL's disk driver writes its own)" $?
frames "$d/cap.wav" 44 >"$d/cap.hex"
frames "$d/disk.raw" 0 >"$d/disk.hex"
rate=$(u32 "$d/cap.wav" 24)
[ "$(wc -l <"$d/cap.hex" | tr -d ' ')" = $((rate / 2)) ]; check "disk: the capture holds half a second at $rate Hz" $?
cmp -s "$d/cap.hex" "$d/disk.hex"; check "disk: the device played exactly the captured frames" $?
echo "     capture $(wc -l <"$d/cap.hex" | tr -d ' ') frames; device file $(($(wc -c <"$d/disk.raw") / 8)) frames, $(wc -l <"$d/disk.hex" | tr -d ' ') not silent"

d=$T/realtime
run snd_raw_realtime "$d" SDL_AUDIODRIVER=disk SDL_DISKAUDIOFILE="$d/disk.raw" QBRT_AUDIO_REQUIRED=1
same_output "$d" snd_raw_realtime; check "disk: snd_raw_realtime output" $?

d=$T/never
run snd_raw "$d" SDL_AUDIODRIVER=disk SDL_DISKAUDIOFILE="$d/disk.raw" QBRT_AUDIO_DRAIN=never
same_output "$d" snd_raw; check "never: snd_raw output" $?
[ ! -e "$d/disk.raw" ]; check "never: no device opened" $?

d=$T/nodevice
run snd_raw_drain "$d" SDL_AUDIODRIVER=nosuchdriver
same_output "$d" snd_raw_drain; check "no device: snd_raw_drain output" $?
grep -q 'audio plays to no device' "$d/err.txt"; check "no device: one line on stderr" $?

d=$T/required
run snd_raw_drain "$d" SDL_AUDIODRIVER=nosuchdriver QBRT_AUDIO_REQUIRED=1
[ "$(cat "$d/status")" = 1 ]; check "no device, QBRT_AUDIO_REQUIRED=1: exit status 1" $?

# The whole runtime with the thread sanitizer, in a build directory of its own.
if [ "$(uname -s)" = Linux ]; then
    d=$T/tsan
    mkdir -p "$d"
    tsan=(BUILD=build/tsan BACKEND=sdl2 "CFLAGS=-O1 -g -fsanitize=thread")
    timeout 600 make --no-print-directory -s "${tsan[@]}" all >"$d/make.log" 2>&1 &&
        timeout 30 build/qbooster runtime/tests/audio_stress.bas -o "$T/audio_stress.c" &&
        timeout 200 "$CC" $(make --no-print-directory -s "${tsan[@]}" print-cflags) -Iruntime/core -o "$T/audio_stress" "$T/audio_stress.c" \
            $(make --no-print-directory -s "${tsan[@]}" print-libs)
    check "thread sanitizer: audio_stress builds" $?
    for mode in straight host; do
        run audio_stress "$d/$mode" SDL_AUDIODRIVER=dummy QBRT_AUDIO_REQUIRED=1 QBRT_EXEC=$mode TSAN_OPTIONS=exitcode=66
        [ "$(cat "$d/$mode/status")" = 0 ] && [ "$(cat "$d/$mode/out.txt")" = done ] && ! grep -q 'WARNING: ThreadSanitizer' "$d/$mode/err.txt"
        rc=$?
        check "thread sanitizer: four voices and raw samples, no race, $mode" $rc
        [ $rc -eq 0 ] || head -n 40 "$d/$mode/err.txt"
    done
fi

# What the voices make, on the disk driver. The recorded sums are those of x86-64 Linux (docs/adr/1339-*.md).
if [ "$(uname -sm)" = "Linux x86_64" ]; then
    timeout 600 scripts/sound-oracle.sh --device >"$T/oracle.log" 2>&1; rc=$?
    check "disk: the voices' frames are qb64pe's: $(tail -n 1 "$T/oracle.log")" $rc
fi
timeout 300 env BACKEND=sdl2 scripts/sound-live-test.sh >"$T/live.log" 2>&1; rc=$?
grep -v '^ok' "$T/live.log"
check "disk: sound goes on whatever the program does" $rc

# A program without sound opens no device, whatever it waits for, as qb64pe's opens none.
printf '$CONSOLE:ONLY\nPRINT "start"\n_DELAY 0.05\nLINE INPUT a$\nPRINT "got "; a$\nSYSTEM\n' >"$T/silent.bas"
timeout 30 build/qbooster "$T/silent.bas" -o "$T/silent.c" && timeout 120 "$CC" $CFLAGS -Iruntime/core -o "$T/silent" "$T/silent.c" $LIBS
check "a program without sound builds" $?
for driver in disk nosuchdriver; do
    d=$T/silent_$driver
    mkdir -p "$d"
    printf 'line\n' | (cd "$d" && env -u QBRT_AUDIO_WAV -u QBRT_AUDIO_DRAIN -u QBRT_AUDIO_REQUIRED SDL_VIDEODRIVER=dummy SDL_AUDIODRIVER=$driver \
        SDL_DISKAUDIOFILE="$d/disk.raw" timeout "$RUN_TIMEOUT" "$T/silent" >"$d/out.txt" 2>"$d/err.txt")
    [ $? = 0 ] && grep -q 'got line$' "$d/out.txt" && [ ! -e "$d/disk.raw" ] && [ ! -s "$d/err.txt" ]
    check "a program without sound opens no device at _DELAY, LINE INPUT and its end ($driver driver)" $?
done

if [ "$fail" -ne 0 ]; then
    echo "sdl2-audio-test: $fail failed"
    exit 1
fi
echo "sdl2-audio-test: all passed"
