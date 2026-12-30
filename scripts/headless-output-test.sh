#!/usr/bin/env bash
# Frame and audio output of the headless backend (docs/adr/1047-*.md).
#
# Builds conformance/win_display_frames.bas, win_pal_display.bas and conformance/snd_raw_file.bas
# with qbooster and runs them with QBRT_FRAME_DIR, QBRT_FRAME_EVERY and
# QBRT_AUDIO_WAV set and unset, as conformance.sh lays a case out (the
# executable in run/bin/, started from run/). Checks that:
#   - stdout is the blessed output whatever the options;
#   - every presented frame (or every Nth) is written, and each frame file is
#     byte for byte the PNG _SAVEIMAGE wrote of _DISPLAY right after it;
#   - the WAV holds exactly the _SNDRAW samples (as the case PUT them) behind
#     a 44-byte float stereo 48000 Hz header;
#     (the audio runs set QBRT_AUDIO_DRAIN=never, the headless default, so
#     that a BACKEND=sdl2 build opens no device: with one, the rate is the
#     device's, 44100 Hz under SDL3's dummy driver; docs/adr/1304-*.md);
#   - nothing is written when the options are unset, and a bad
#     QBRT_FRAME_EVERY or QBRT_AUDIO_DRAIN is refused;
#   - a SCREEN 10 page is presented with its blink in both phases of the
#     clock (runtime/tests/gfx/mode10_blink.c, a self-checking driver whose
#     expectations come from libqb's source, docs/adr/1580-*.md);
#   - X and = of PLAY and DRAW give their errors where qb64pe reads whatever memory holds, and X
#     reads no more than a string that was made shorter now holds
#     (runtime/tests/play_varptr.bas; docs/adr/1339-*.md);
#   - with qbooster --qbasic-sound, PLAY and SOUND after MB keep the pace measured with a DOS build and
#     make the same samples; without it they return at once (runtime/tests/qbasic_sound.bas; docs/adr/1914-*.md);
#   - 65536 VARPTR$ names fit at once, those of variables that are gone are used again, and
#     freeing strings costs the same with a full table (runtime/tests/varptr_many.bas).
#
# The compiler is make's (make --no-print-directory -s print-cc). Under make TARGET=wasm the
# programs are built with emcc and run with node (docs/adr/1064-*.md).
#
# Environment: QBOOSTER_RUN_TIMEOUT (seconds, default 10; 30 under TARGET=wasm).
set -uo pipefail

ROOT=$(cd "$(dirname "$0")/.." && pwd -P)
RUN_TIMEOUT=${QBOOSTER_RUN_TIMEOUT:-10}
T=$(mktemp -d)
trap 'rm -rf "$T"' EXIT
cd "$ROOT" || exit 2
timeout 300 make --no-print-directory -s all >"$T/make.log" 2>&1 || { tail -n 30 "$T/make.log"; echo "headless-output-test: build failed"; exit 2; }
CFLAGS=$(make --no-print-directory -s print-cflags)
LIBS=$(make --no-print-directory -s print-libs)
CC=$(make --no-print-directory -s print-cc)
target=$(make --no-print-directory -s print-target)
RUN=()
if [ "$target" != native ]; then
    RUN=(node)
    RUN_TIMEOUT=${QBOOSTER_RUN_TIMEOUT:-30}
fi

fail=0
check() { # NAME CONDITION-EXIT-STATUS
    if [ "$2" -eq 0 ]; then echo "ok   $1"; else echo "FAIL $1"; fail=$((fail + 1)); fi
}

build() { # NAME [SOURCE [FLAG]]
    local list=() link=()
    if [ "$target" = wasm-asyncify ]; then
        list=(--asyncify-list "$T/$1.only")
        link=(scripts/asyncify-link.sh "$T/$1.only")
    fi
    timeout 30 build/qbooster ${3:+"$3"} ${list[@]+"${list[@]}"} "${2:-conformance/$1.bas}" -o "$T/$1.c" &&
        timeout 120 ${link[@]+"${link[@]}"} "$CC" $CFLAGS -Iruntime/core -o "$T/$1" "$T/$1.c" $LIBS
}

# run NAME DIR [VAR=VALUE...]: a fresh DIR with the executable in DIR/bin,
# started from DIR; stdout to DIR/out.txt, the exit status to DIR/status.
run() {
    local name=$1 dir=$2
    shift 2
    mkdir -p "$dir/bin"
    cp "$T/$name" "$dir/bin/$name"
    [ ! -f "$T/$name.wasm" ] || cp "$T/$name.wasm" "$dir/bin/$name.wasm"
    (cd "$dir" && env -u QBRT_FRAME_DIR -u QBRT_FRAME_EVERY -u QBRT_AUDIO_WAV "$@" \
        timeout "$RUN_TIMEOUT" ${RUN[@]+"${RUN[@]}"} "bin/$name" </dev/null 2>"$dir/err.txt" | head -c 65536 >"$dir/out.txt"
        echo "${PIPESTATUS[0]}" >"$dir/status")
}

same_output() { # DIR NAME
    [ "$(cat "$1/status")" = 0 ] && cmp -s "$1/out.txt" "conformance/expected/$2.txt"
}

u32() { od -An -tu4 -j "$2" -N 4 "$1" | tr -d ' '; }
u16() { od -An -tu2 -j "$2" -N 2 "$1" | tr -d ' '; }
str4() { dd if="$1" bs=1 skip="$2" count=4 2>/dev/null; }

build win_display_frames; check "win_display_frames builds" $?
build snd_raw_file; check "snd_raw_file builds" $?
build win_pal_display; check "win_pal_display builds" $?

# Every frame, into a relative directory taken from the start directory.
d=$T/all
run win_display_frames "$d" QBRT_FRAME_DIR=frames
same_output "$d" win_display_frames; check "frames: output unchanged" $?
[ "$(ls "$d/frames" 2>/dev/null | wc -l | tr -d ' ')" = 5 ]; check "frames: 5 files" $?
ok=0
for i in 0 1 2 3 4; do
    cmp -s "$d/frames/frame-00000$i.png" "$d/bin/dframe$i.png" || ok=1
done
check "frames: each equals _SAVEIMAGE of _DISPLAY" $ok

# A palette display page is presented through its palette (ADR-1580).
d=$T/pal
run win_pal_display "$d" QBRT_FRAME_DIR=frames
same_output "$d" win_pal_display; check "palette frames: output unchanged" $?
[ "$(ls "$d/frames" 2>/dev/null | wc -l | tr -d ' ')" = 3 ]; check "palette frames: 3 files" $?
ok=0
for i in 0 1 2; do
    cmp -s "$d/frames/frame-00000$i.png" "$d/bin/pframe$i.png" || ok=1
done
check "palette frames: each equals _SAVEIMAGE of _DISPLAY" $ok

# The SCREEN 10 blink in both phases of the clock, from libqb's formula
# (runtime/tests/gfx/mode10_blink.c: qb64pe's own frames depend on wall time).
out=$(timeout 120 "$CC" $CFLAGS -Iruntime/core -Iruntime/gfx -o "$T/mode10_blink" runtime/tests/gfx/mode10_blink.c $LIBS 2>&1)
[ -f "$T/mode10_blink" ] && [ -z "$out" ]; check "mode10_blink builds without warnings" $?
[ -n "$out" ] && printf '%s\n' "$out" | head -n 20
timeout "$RUN_TIMEOUT" ${RUN[@]+"${RUN[@]}"} "$T/mode10_blink" </dev/null 2>"$T/blink.err" | head -c 65536 >"$T/blink.txt"
[ "${PIPESTATUS[0]}" = 0 ] && grep -qx 'mode10_blink: all passed (324 pixels)' "$T/blink.txt"; check "mode 10 blink: entries 0-3 from 4-7 in both clock phases" $?
grep -v '^mode10_blink' "$T/blink.txt" | head -n 10

# Every second frame, into an absolute directory.
d=$T/every
run win_display_frames "$d" QBRT_FRAME_DIR="$d/out" QBRT_FRAME_EVERY=2
same_output "$d" win_display_frames; check "every 2: output unchanged" $?
[ "$(ls "$d/out" | tr '\n' ' ')" = "frame-000000.png frame-000002.png frame-000004.png " ]; check "every 2: frames 0, 2, 4" $?
ok=0
for i in 0 2 4; do
    cmp -s "$d/out/frame-00000$i.png" "$d/bin/dframe$i.png" || ok=1
done
check "every 2: each equals _SAVEIMAGE of _DISPLAY" $ok

# Unset: nothing written.
d=$T/off
run win_display_frames "$d"
same_output "$d" win_display_frames; check "unset: output unchanged" $?
[ "$(ls "$d" | tr '\n' ' ')" = "bin err.txt out.txt status " ]; check "unset: no output files" $?

d=$T/bad
run win_display_frames "$d" QBRT_FRAME_DIR=frames QBRT_FRAME_EVERY=0
[ "$(cat "$d/status")" = 2 ] && grep -q QBRT_FRAME_EVERY "$d/err.txt"; check "QBRT_FRAME_EVERY=0 is refused" $?

# Audio.
d=$T/wav
run snd_raw_file "$d" QBRT_AUDIO_WAV=out.wav QBRT_AUDIO_DRAIN=never
w=$d/out.wav
same_output "$d" snd_raw_file; check "wav: output unchanged" $?
[ "$(wc -c <"$w" | tr -d ' ')" = 132 ]; check "wav: 44-byte header and 88 bytes of samples" $?
[ "$(str4 "$w" 0)$(str4 "$w" 8)$(str4 "$w" 12)$(str4 "$w" 36)" = "RIFFWAVEfmt data" ]; check "wav: chunk ids" $?
[ "$(u32 "$w" 4) $(u32 "$w" 16) $(u16 "$w" 20) $(u16 "$w" 22) $(u32 "$w" 24) $(u32 "$w" 28) $(u16 "$w" 32) $(u16 "$w" 34) $(u32 "$w" 40)" = \
    "124 16 3 2 48000 384000 8 32 88" ]; check "wav: header fields" $?
tail -c +45 "$w" | cmp -s - "$d/bin/sndraw.bin"; check "wav: samples equal the _SNDRAW values" $?

d=$T/nowav
run snd_raw_file "$d" QBRT_AUDIO_DRAIN=never
same_output "$d" snd_raw_file; check "no wav: output unchanged" $?
[ ! -e "$d/out.wav" ]; check "no wav: no file" $?

d=$T/baddrain
run snd_raw_file "$d" QBRT_AUDIO_DRAIN=sometimes
[ "$(cat "$d/status")" = 2 ] && grep -q QBRT_AUDIO_DRAIN "$d/err.txt"; check "QBRT_AUDIO_DRAIN=sometimes is refused" $?

# PLAY's X and = where qbooster differs from qb64pe on purpose (ADR-1339).
build play_varptr runtime/tests/play_varptr.bas; check "play_varptr builds" $?
d=$T/play
# A string of notes that names itself must not fill the memory before its error.
(
    [ "$target" != native ] || ulimit -S -v 786432 2>/dev/null
    run play_varptr "$d" QBRT_AUDIO_DRAIN=never
)
cat >"$d/want.txt" <<'EOF'
X, a name of nothing: 5 
=, a name of nothing: 5 
X of a number: 5 
a string that names itself: 6 
a string of a note that names itself: 6 
nothing to hear:-1 
the PLAY after it: 0 
one short note to hear:-1 
two strings that name each other: 6 
an error in the string: 5 
the PLAY after it: 0 
an emptied string: 0 
nothing to hear:-1 
X, a number named as a string: 5 
=, an INTEGER named as a LONG: 5 
=, a string named as an INTEGER: 5 
in the SUB: 0 
X of a string of a SUB that has returned: 5 
= of a number of a SUB that has returned: 5 
X of a fixed-length string of a SUB that has returned: 5 
X of an element: 0 
X of an element after ERASE: 5 
_BITs set one after another: 0 
they keep their values: 5  4  3  200 
the last of them: 5 
DRAW X, a number named as a string: 5 
DRAW =, an INTEGER named as a LONG: 5 
DRAW X of a string of a SUB that has returned: 5 
DRAW X of S50, then of S1 in the same string: 0 
R8 at scale 1, where qb64pe reads S10 and moves by 20: 2 
EOF
[ "$(cat "$d/status")" = 0 ] && cmp -s "$d/out.txt" "$d/want.txt"; ok=$?
check "PLAY and DRAW: X and = of what VARPTR$ does not name, strings that name themselves, an error in a string, _BITs, a string made shorter" $ok
[ "$ok" = 0 ] || diff "$d/want.txt" "$d/out.txt" | head -n 20

# Many VARPTR$ names (#876).
build varptr_many runtime/tests/varptr_many.bas; check "varptr_many builds" $?
d=$T/many
run varptr_many "$d" QBRT_AUDIO_DRAIN=never
cat >"$d/want.txt" <<'EOF'
names of variables that are gone are used again
names at once: 65536 then error 7 
full table: calls are quick
table of names that are gone: calls are quick
100 new names: 0 
the name just gone: 5 
EOF
[ "$(cat "$d/status")" = 0 ] && cmp -s "$d/out.txt" "$d/want.txt"; ok=$?
check "VARPTR$: entries are used again, and freeing strings does not search the table" $ok
[ "$ok" = 0 ] || diff "$d/want.txt" "$d/out.txt" | head -n 20

# qbooster --qbasic-sound (ADR-1914)
build qbasic_sound runtime/tests/qbasic_sound.bas --qbasic-sound; check "qbasic_sound builds with --qbasic-sound" $?
build qbasic_none runtime/tests/qbasic_sound.bas; check "qbasic_sound builds without it" $?
d=$T/qbasic
RUN_TIMEOUT=60 run qbasic_sound "$d" QBRT_AUDIO_DRAIN=never
cat >"$d/want.txt" <<'EOF'
39 fit:-1 
one more waits for the first to end:-1 
after an error the queue is empty:-1 
and with SOUND WAIT:-1 
ready
title: steps too early: 0  a second late: 0  most entries that waited: 38 
YOU WON: steps too early: 0  a second late: 0  most entries that waited: 38 
after MF a SOUND waits for the queue:-1 
EOF
[ "$(cat "$d/status")" = 0 ] && cmp -s "$d/out.txt" "$d/want.txt"; ok=$?
check "--qbasic-sound: 39 entries fit, and two loops keep the pace of a DOS build" $ok
[ "$ok" = 0 ] || diff "$d/want.txt" "$d/out.txt" | head -n 20
for name in qbasic_sound qbasic_none; do
    run $name "$T/$name.d" QBASIC_SOUND_TEST=short QBRT_AUDIO_WAV=out.wav QBRT_AUDIO_DRAIN=never
done
[ "$(cat "$T/qbasic_none.d/out.txt")" = "39 fit:-1 
one more waits for the first to end: 0 " ]; check "without --qbasic-sound the queue has no limit" $?
[ -s "$T/qbasic_none.d/out.wav" ] && cmp -s "$T/qbasic_none.d/out.wav" "$T/qbasic_sound.d/out.wav"; check "--qbasic-sound: the same samples" $?
# on Windows the lines of the C end with CR and LF
tr -d '\r' <"$T/qbasic_none.c" >"$T/none.c"
tr -d '\r' <"$T/qbasic_sound.c" | grep -v ' qbrt_qbasic_sound = 1;$' | cmp -s - "$T/none.c"; check "--qbasic-sound: one line of the generated C" $?
timeout 30 build/qbooster --qbasic-sounds runtime/tests/qbasic_sound.bas >/dev/null 2>"$T/usage.txt"
[ $? = 2 ] && grep -q '^usage: .*\[--qbasic-sound\]' "$T/usage.txt"; check "--qbasic-sounds is refused" $?

# The march of REVOLUTION, whose sounds last 714 ms, the second footstep 522 ms after the first (ADR-1899).
tr -d '\r' <apps/revolution/REVOLUTI.BAS | awk -f runtime/tests/revolution_march.awk >"$T/march.bas"
build revolution_march "$T/march.bas" --qbasic-sound; check "revolution_march builds" $?
for way in lost won; do
    RUN_TIMEOUT=60 run revolution_march "$T/march-$way" WAY=$way QBRT_AUDIO_DRAIN=never &
done
wait
# Four marches, the first while the title's sounds wait. A picture may be .1 s before its footstep, and one march of the
# four later than .15 s, by a machine that is held up; the figure moves on between the footsteps.
awk '
    $1 == "answer" { n++; p = 0; wait[n] = $3 }
    $1 == "picture" && n <= 4 { at[n, ++p] = $2; from[n] = $2 + $3 - 714 }
    $1 == "footstep" && n == 5 { right = $2 }
    $1 == "invasion" { scale = $2 < 200 && $3 > 1000 }
    END {
        for (i = 1; i <= 4; i++) {
            a = at[i, 2] - from[i]; b = at[i, 3] - from[i]; c = at[i, 5] - from[i]
            if (a < -100 || b < 150 || c < 422) early++
            if (a > 150 || b > 422 || c > 672) late++
            printf "march %d: held up %d ms, pictures at %d, %d and %d ms\n", i, from[i], a, b, c
        }
        printf "queue at the first answer %d ms, right answer %d ms, scale beside INVASION: %d\n", wait[1], right, scale
        exit !(n == 6 && !early && late <= 1 && wait[1] > 1700 && wait[1] < 2300 && right < 100 && scale)
    }' "$T/march-lost/out.txt" >"$T/march.txt"; ok=$?
check "REVOLUTION: a Redcoat marches in step with his footsteps, soon after the title too" $ok
[ "$ok" = 0 ] || head -n 40 "$T/march.txt" "$T/march-lost/out.txt" "$T/march-lost/err.txt"
awk '$1 == "won" { n++; if (n == 9) early = $2 } $1 == "rank" { exit !(n == 50 && early > 2500 && $2 > 6800 && $2 < 8000) }
    END { if (!n) exit 1 }' "$T/march-won/out.txt"; check "REVOLUTION: YOU WON keeps its pace beside the tune after a march" $?

if [ "$fail" -ne 0 ]; then
    echo "headless-output-test: $fail failed"
    exit 1
fi
echo "headless-output-test: all passed"
