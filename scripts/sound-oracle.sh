#!/usr/bin/env bash
# Audio oracle for SOUND and PLAY (#339, docs/adr/1339-*.md): the float frames
# a program hands to the audio device when built with qbooster must be, frame
# for frame, those of the qb64pe build.
#
# usage: scripts/sound-oracle.sh [NAME...]           qbooster builds; compare with the recorded sums
#        scripts/sound-oracle.sh --bless             qb64pe builds; (re)write the recorded sums
#        scripts/sound-oracle.sh --check [NAME...]   qb64pe builds; compare with the recorded sums,
#                                                    writing nothing
#        scripts/sound-oracle.sh --device [NAME...]  qbooster builds with BACKEND=sdl2; compare what the
#                                                    device plays with the recorded sums
#
# --device runs them under SDL's disk driver, which writes what the audio callback mixes to a file
# in real time (docs/adr/1622-*.md): the voices must start on the same frame and be summed there as
# qb64pe's engine sums them.
#
# The programs are conformance/sound/NAME.bas. Each wraps its sounds in
# SOUND WAIT ... SOUND RESUME (or is one PLAY with several strings, which
# pauses and resumes the voices itself), so that qb64pe hands them to its
# device as one block (a device that runs dry between two statements would
# insert silence at a moment that depends on timing), and ends by waiting for
# the four voices to run dry (PLAY(0) + PLAY(1) + PLAY(2) + PLAY(3) = 0): the
# device is paced like a real one (below), so a program that ended with sound
# still queued would have it cut off.
#
# A program whose first lines read "' dc: 0.25" and "' ref: NAME2" mixes sounds
# with the default raw queue, which it fills with 0.25 (_SNDRAW). NAME2 is the
# same program without the raw samples. Neither a frame count nor a sum of
# such a capture is stable under qb64pe (the raw stream and the voices start
# and run dry at moments of their own), so the check is that the frames of
# NAME2 are in the capture, each as they are or summed with the DC, at least
# 32 of them summed (scripts/sound-mixcheck.c); the line recorded for the
# program is NAME2's. A qb64pe run may crash at its end, so a run that exits
# non-zero is run again (up to three times); --bless takes the sum two of
# three captures agree on. --check takes one capture per case: the device is
# paced (below), so a capture that differs is a failure, not a reason to
# capture again.
#
# qb64pe's console build plays through miniaudio's ALSA backend. Here ALSA's
# default PCM is a `file` plugin over a `null` slave (ALSA_CONFIG_PATH names a
# generated configuration), so the device writes every frame it is given, as
# 32-bit float stereo, to a FIFO that scripts/sound-pace.c drains into a file
# at the rate of a real device (the `null` slave never makes the device thread
# wait, and a device thread that runs ahead of real time starts the voices of
# one PLAY a period apart in one capture in several:
# ADR-1644, #644); no sound card is needed. The qbooster build
# writes the frames it queues with QBRT_AUDIO_WAV. scripts/sound-trim.c drops
# the all-zero frames before the first and after the last non-zero frame (the
# device writes silence while it is idle) and the script records the frame
# count and the SHA-256 of what is left, per case, in
# conformance/sound/expected.txt.
#
# expected.txt is only ever written by --bless from the qb64pe builds; its
# header names the qb64pe version. Run --bless and --check in the dev
# container (scripts/dev.sh scripts/sound-oracle.sh --bless), the oracle of
# record (ADR-1331). The frames come from the host's libm (sin in the sine
# generator, pow and cosf/sinf), so the sums are those of x86-64 Linux
# (ADR-1036, ADR-1053) and the check runs there only.
#
# Outputs go under build/sound-oracle/<qbooster|qb64pe>/.
# Environment: CC, QB64PE, QBOOSTER_COMPILE_TIMEOUT (seconds per qb64pe
# compile, default 300), QBOOSTER_RUN_TIMEOUT (seconds per run, default 60).
set -uo pipefail

ROOT=$(cd "$(dirname "$0")/.." && pwd -P)
CC=${CC:-cc}
RUN_TIMEOUT=${QBOOSTER_RUN_TIMEOUT:-60}
COMPILE_TIMEOUT=${QBOOSTER_COMPILE_TIMEOUT:-300}
DEVICE_RATE=48000
DATA="$ROOT/conformance/sound"
EXPECTED="$DATA/expected.txt"

die() { echo "sound-oracle: $*" >&2; exit 2; }

MODE=qbooster
case "${1:-}" in
--bless) MODE=bless; shift ;;
--check) MODE=check; shift ;;
--device) MODE=device; shift ;;
-*) die "usage: $0 [--bless | --check | --device] [NAME...]" ;;
esac
BUILDER=$MODE # qbooster, device, or
case $MODE in bless | check) BUILDER=qb64pe ;; esac
[ "$MODE" != bless ] || [ $# -eq 0 ] || die "--bless takes no case names: it rewrites every sum"
OUT="$ROOT/build/sound-oracle/$BUILDER"

if [ $# -gt 0 ]; then
    CASES=("$@")
else
    CASES=()
    for f in "$DATA"/*.bas; do
        [ -e "$f" ] || continue
        b=$(basename "$f" .bas)
        CASES+=("$b")
    done
fi
[ ${#CASES[@]} -gt 0 ] || die "no cases in $DATA"

cd "$ROOT" || exit 2

if [ "$BUILDER" != qb64pe ]; then
    [ "$MODE" != device ] || export BACKEND=sdl2
    timeout 300 make --no-print-directory -s all >/dev/null 2>&1 || die "build failed"
    CFLAGS=$(make --no-print-directory -s print-cflags)
    LIBS=$(make --no-print-directory -s print-libs)
else
    QB64PE=${QB64PE:-$(command -v qb64pe || true)}
    [ -n "$QB64PE" ] && [ -x "$QB64PE" ] || die "qb64pe not found; set QB64PE=/path/to/qb64pe"
    QVER=$(timeout 20 "$QB64PE" -v </dev/null 2>&1 | grep -m1 -i 'qb64' | tr -d '\r')
fi

mkdir -p "$OUT/bin" "$OUT/frames"
TRIM="$OUT/bin/sound-trim"
"$CC" -std=c99 -Wall -Wextra -O2 -o "$TRIM" scripts/sound-trim.c || die "cannot build scripts/sound-trim.c"
PACE="$OUT/bin/sound-pace"
if [ "$BUILDER" = qb64pe ]; then
    "$CC" -std=c99 -Wall -Wextra -O2 -o "$PACE" scripts/sound-pace.c || die "cannot build scripts/sound-pace.c"
fi
MIXCHECK="$OUT/bin/sound-mixcheck"
"$CC" -std=c99 -Wall -Wextra -O2 -o "$MIXCHECK" scripts/sound-mixcheck.c || die "cannot build scripts/sound-mixcheck.c"

# build NAME: the program of the case, ready to run
build_case() {
    local name=$1 src="$DATA/$1.bas" exe="$OUT/bin/$1"
    rm -f "$exe" "$exe.log"
    if [ "$BUILDER" != qb64pe ]; then
        timeout 60 build/qbooster "$src" -o "$exe.c" </dev/null >"$exe.log" 2>&1 || { head -n 5 "$exe.log" >&2; echo "sound-oracle: $name: qbooster rejected it" >&2; return 1; }
        # shellcheck disable=SC2086
        timeout 300 scripts/cc-program.sh "$exe" "$exe.c" "$CC" $CFLAGS -Iruntime/core -- $LIBS </dev/null >>"$exe.log" 2>&1 ||
            { head -n 20 "$exe.log" >&2; echo "sound-oracle: $name: cc failed" >&2; return 1; }
    else
        timeout "$COMPILE_TIMEOUT" "$ROOT/scripts/with-qb64pe-lock.sh" "$QB64PE" -x -q "$src" -o "$exe" </dev/null >"$exe.log" 2>&1
        [ -x "$exe" ] || { tail -n 20 "$exe.log" >&2; echo "sound-oracle: $name: qb64pe compile failed" >&2; return 1; }
    fi
}

# capture NAME: runs the built program once and writes its trimmed frames to build/.../frames/NAME.f32
capture_case() {
    local name=$1 exe="$OUT/bin/$1" trimmed="$OUT/frames/$1.f32" conf="$OUT/frames/$1.conf"
    rm -f "$OUT/frames/$name.raw" "$OUT/frames/$name.wav"
    if [ "$BUILDER" = qbooster ]; then
        (cd "$OUT" && QBRT_AUDIO_WAV="$OUT/frames/$name.wav" timeout "$RUN_TIMEOUT" "$exe" </dev/null 2>"$exe.err" | head -c 65536 >"$exe.out"
            exit "${PIPESTATUS[0]}") || { echo "sound-oracle: $name: run failed" >&2; tail -n 5 "$exe.err" >&2; return 1; }
        "$TRIM" wav "$OUT/frames/$name.wav" "$trimmed" >/dev/null || return 1
        rm -f "$OUT/frames/$name.wav"
    elif [ "$BUILDER" = device ]; then
        (cd "$OUT" && SDL_VIDEODRIVER=dummy SDL_AUDIODRIVER=disk SDL_DISKAUDIOFILE="$OUT/frames/$name.raw" QBRT_AUDIO_REQUIRED=1 \
            timeout "$RUN_TIMEOUT" "$exe" </dev/null 2>"$exe.err" | head -c 65536 >"$exe.out"
            exit "${PIPESTATUS[0]}") || { echo "sound-oracle: $name: run failed" >&2; tail -n 5 "$exe.err" >&2; return 1; }
        "$TRIM" raw "$OUT/frames/$name.raw" "$trimmed" >/dev/null || return 1
        rm -f "$OUT/frames/$name.raw"
    else
        # the file plugin writes to a FIFO that scripts/sound-pace.c drains at the pace of a real device (ADR-1644)
        cat >"$conf" <<EOF
pcm.qbooster_null {
    type null
}
pcm.!default {
    type file
    slave.pcm "qbooster_null"
    file "$OUT/frames/$name.fifo"
    format "raw"
}
EOF
        # a qb64pe run that crashes at its end (its raw stream and the device thread race) is run again
        local run
        for run in 1 2 3; do
            (cd "$OUT" && ALSA_CONFIG_PATH="$conf" timeout "$RUN_TIMEOUT" "$PACE" "$OUT/frames/$name.fifo" "$OUT/frames/$name.raw" "$DEVICE_RATE" -- "$exe" </dev/null 2>"$exe.err" | head -c 65536 >"$exe.out"
                exit "${PIPESTATUS[0]}") && break
            [ "$run" -lt 3 ] || { echo "sound-oracle: $name: run failed" >&2; tail -n 5 "$exe.err" >&2; return 1; }
        done
        [ -f "$OUT/frames/$name.raw" ] || { echo "sound-oracle: $name: the device wrote no capture" >&2; return 1; }
        "$TRIM" raw "$OUT/frames/$name.raw" "$trimmed" >/dev/null || return 1
        rm -f "$OUT/frames/$name.raw"
    fi
}

frames_of() { echo $(( $(wc -c <"$OUT/frames/$1.f32") / 8 )); }
sum_of() { sha256sum "$OUT/frames/$1.f32" | cut -d' ' -f1; }

# --bless takes the sum two of three runs agree on; --check, and the qbooster build, capture once
# (ADR-1644).
ATTEMPTS=1

: >"$OUT/sums.txt"
failed=0
MIX=()
for name in "${CASES[@]}"; do
    src="$DATA/$name.bas"
    [ -f "$src" ] || { echo "sound-oracle: no case $name" >&2; failed=1; continue; }
    if grep -q -m1 "^' ref:" "$src"; then
        MIX+=("$name")
        continue
    fi
    build_case "$name" || { failed=1; continue; }
    if [ "$MODE" = bless ]; then
        declare -A seen=()
        best=""
        for _ in 1 2 3; do
            capture_case "$name" || break
            sum=$(sum_of "$name")
            seen[$sum]=$(( ${seen[$sum]:-0} + 1 ))
            if [ "${seen[$sum]}" -ge 2 ]; then best=$sum; break; fi
        done
        if [ -z "$best" ]; then echo "sound-oracle: $name: no two of three qb64pe captures agree" >&2; failed=1; unset seen; continue; fi
        unset seen
        want_sum=$best
    else
        want=$(grep -v '^#' "$EXPECTED" 2>/dev/null | grep -m1 "^$name ")
        want_sum=${want##* }
    fi
    ok=0
    for ((try = 1; try <= ATTEMPTS; try++)); do
        capture_case "$name" || break
        ok=1
        if [ "$MODE" = bless ]; then [ "$(sum_of "$name")" = "$want_sum" ] && break; ok=0
        else [ "$(sum_of "$name")" = "$want_sum" ] && break; fi
    done
    [ "$MODE" = bless ] || [ "$ok" = 1 ] || { failed=1; continue; }
    printf '%s %s %s\n' "$name" "$(frames_of "$name")" "$(sum_of "$name")" >>"$OUT/sums.txt"
done
# A program with a ref line keeps DC playing on the raw queue under the sounds of the ref program
# (the program of that name, without the raw samples): the sounds must be in its capture, frame for
# frame, each as they are or summed with the DC (qb64pe's raw stream and voices start and run dry at
# moments of their own, so no frame count or sum of the capture itself is stable). The line recorded
# for it is the ref's.
for name in "${MIX[@]}"; do
    src="$DATA/$name.bas"
    ref=$(sed -n "1,4s/^' ref: *\\([A-Za-z0-9_]*\\).*/\\1/p" "$src" | head -n 1)
    dc=$(sed -n "1,4s/^' dc: *\\([-0-9.]*\\).*/\\1/p" "$src" | head -n 1)
    [ -f "$OUT/frames/$ref.f32" ] || { echo "sound-oracle: $name needs its ref $ref in the same run" >&2; failed=1; continue; }
    build_case "$name" || { failed=1; continue; }
    summed=""
    for ((try = 1; try <= ATTEMPTS; try++)); do
        capture_case "$name" || break
        summed=$("$MIXCHECK" "$OUT/frames/$name.f32" "$OUT/frames/$ref.f32" "$dc" 32) && break
        summed=""
    done
    [ -n "$summed" ] || { echo "sound-oracle: $name ($BUILDER): the frames of $ref are not in its capture, each as they are or summed with $dc" >&2; failed=1; continue; }
    echo "sound-oracle: $name: $summed frames summed with the raw samples" >&2
    printf '%s %s %s\n' "$name" "$(frames_of "$ref")" "$(sum_of "$ref")" >>"$OUT/sums.txt"
done
[ "$failed" -eq 0 ] || exit 1
n=$(wc -l <"$OUT/sums.txt" | tr -d ' ')

if [ "$MODE" = bless ]; then
    {
        echo "# Written by scripts/sound-oracle.sh --bless from the qb64pe builds; never edit by hand."
        echo "# qb64pe: $QVER"
        echo "# host: $(uname -s) $(uname -m)"
        echo "# NAME FRAMES SHA256"
        LC_ALL=C sort "$OUT/sums.txt"
    } >"$EXPECTED"
    echo "sound-oracle: blessed $n cases from $QVER"
    exit 0
fi

[ -f "$EXPECTED" ] || die "no $EXPECTED; bless it with scripts/dev.sh $0 --bless"
status=0
while read -r name frames sum; do
    want=$(grep -v '^#' "$EXPECTED" | grep -m1 "^$name ")
    if [ "$want" != "$name $frames $sum" ]; then
        echo "sound-oracle: $name differs from $EXPECTED"
        echo "  expected: ${want:-(none)}"
        echo "  $BUILDER:  $name $frames $sum"
        status=1
    fi
done <"$OUT/sums.txt"
if [ $# -eq 0 ]; then
    # every recorded case must still have a program
    while read -r name _; do
        [ -f "$DATA/$name.bas" ] || { echo "sound-oracle: $EXPECTED lists $name, which has no program"; status=1; }
    done < <(grep -v '^#' "$EXPECTED")
fi
[ "$status" -eq 0 ] || exit 1
echo "sound-oracle: $BUILDER builds match: $n cases"
