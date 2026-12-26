#!/usr/bin/env bash
# Audio oracle for SOUND and PLAY (#339, docs/adr/1339-*.md): the float frames
# a program hands to the audio device when built with qbooster must be, frame
# for frame, those of the qb64pe build.
#
# usage: scripts/sound-oracle.sh [NAME...]           qbooster builds; compare with the recorded sums
#        scripts/sound-oracle.sh --bless             qb64pe builds; (re)write the recorded sums
#        scripts/sound-oracle.sh --check [NAME...]   qb64pe builds; compare with the recorded sums,
#                                                    writing nothing
#
# The programs are conformance/sound/NAME.bas. Each wraps its sounds in
# SOUND WAIT ... SOUND RESUME, so that qb64pe hands them to its device as one
# block (a device that runs dry between two statements would insert silence at
# a moment that depends on timing), and ends by waiting for PLAY(0) to reach 0.
#
# qb64pe's console build plays through miniaudio's ALSA backend. Here ALSA's
# default PCM is a `file` plugin over a `null` slave (ALSA_CONFIG_PATH names a
# generated configuration), so the device writes every frame it is given, as
# 32-bit float stereo, to a file; no sound card is needed. The qbooster build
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
DATA="$ROOT/conformance/sound"
EXPECTED="$DATA/expected.txt"

die() { echo "sound-oracle: $*" >&2; exit 2; }

MODE=qbooster
case "${1:-}" in
--bless) MODE=bless; shift ;;
--check) MODE=check; shift ;;
-*) die "usage: $0 [--bless | --check] [NAME...]" ;;
esac
BUILDER=qbooster
[ "$MODE" = qbooster ] || BUILDER=qb64pe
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

if [ "$MODE" = qbooster ]; then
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

: >"$OUT/sums.txt"
failed=0
for name in "${CASES[@]}"; do
    src="$DATA/$name.bas"
    [ -f "$src" ] || { echo "sound-oracle: no case $name" >&2; failed=1; continue; }
    exe="$OUT/bin/$name"
    rm -f "$exe" "$exe.log" "$OUT/frames/$name.raw"
    trimmed="$OUT/frames/$name.f32"
    if [ "$BUILDER" = qbooster ]; then
        timeout 60 build/qbooster "$src" -o "$exe.c" </dev/null >"$exe.log" 2>&1 || { head -n 5 "$exe.log" >&2; echo "sound-oracle: $name: qbooster rejected it" >&2; failed=1; continue; }
        # shellcheck disable=SC2086
        timeout 300 scripts/cc-program.sh "$exe" "$exe.c" "$CC" $CFLAGS -Iruntime/core -- $LIBS </dev/null >>"$exe.log" 2>&1 ||
            { head -n 20 "$exe.log" >&2; echo "sound-oracle: $name: cc failed" >&2; failed=1; continue; }
        (cd "$OUT" && QBRT_AUDIO_WAV="$OUT/frames/$name.wav" timeout "$RUN_TIMEOUT" "$exe" </dev/null 2>"$exe.err" | head -c 65536 >"$exe.out"
            exit "${PIPESTATUS[0]}") || { echo "sound-oracle: $name: run failed" >&2; tail -n 5 "$exe.err" >&2; failed=1; continue; }
        frames=$("$TRIM" wav "$OUT/frames/$name.wav" "$trimmed") || { failed=1; continue; }
        rm -f "$OUT/frames/$name.wav"
    else
        conf="$OUT/frames/$name.conf"
        cat >"$conf" <<EOF
pcm.qbooster_null {
    type null
}
pcm.!default {
    type file
    slave.pcm "qbooster_null"
    file "$OUT/frames/$name.raw"
    format "raw"
}
EOF
        timeout "$COMPILE_TIMEOUT" "$ROOT/scripts/with-qb64pe-lock.sh" "$QB64PE" -x -q "$src" -o "$exe" </dev/null >"$exe.log" 2>&1
        [ -x "$exe" ] || { tail -n 20 "$exe.log" >&2; echo "sound-oracle: $name: qb64pe compile failed" >&2; failed=1; continue; }
        (cd "$OUT" && ALSA_CONFIG_PATH="$conf" timeout "$RUN_TIMEOUT" "$exe" </dev/null 2>"$exe.err" | head -c 65536 >"$exe.out"
            exit "${PIPESTATUS[0]}") || { echo "sound-oracle: $name: run failed" >&2; tail -n 5 "$exe.err" >&2; failed=1; continue; }
        [ -f "$OUT/frames/$name.raw" ] || { echo "sound-oracle: $name: the device wrote no capture" >&2; failed=1; continue; }
        frames=$("$TRIM" raw "$OUT/frames/$name.raw" "$trimmed") || { failed=1; continue; }
        rm -f "$OUT/frames/$name.raw"
    fi
    printf '%s %s %s\n' "$name" "$frames" "$(sha256sum "$trimmed" | cut -d' ' -f1)" >>"$OUT/sums.txt"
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
