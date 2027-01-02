#!/usr/bin/env bash
# The libretro backend (docs/adr/1069-*.md): cores run in the test frontend
# runtime/tests/libretro/frontend.c, against the same programs on the headless
# backend.
#
# usage: scripts/libretro-test.sh [--sss [SCENE ...]]
#
#   (default)  runtime/tests/libretro/probe.bas: built as an executable on the
#              headless backend and run with QBRT_FRAME_DIR and QBRT_AUDIO_WAV,
#              then built as a core (scripts/libretro-core.sh) and run in the
#              frontend with the input script probe.input. Every frame the core
#              shows must equal the headless frame of the same number, byte for
#              byte, the audio it plays must be the WAV capture's samples
#              converted to 16 bits, each frame must have the size of the
#              geometry the core announced, the core must ask to shut down at
#              SYSTEM, and the program's console output (the input it saw) must
#              equal runtime/tests/libretro/probe.txt. Then end.bas, whose END
#              prompt must end at once in a core whose frontend's stdin is a
#              pipe that never ends (--open-stdin), with the headless build's
#              output.
#              Then stretch.bas with stretch.input: under $RESIZE:STRETCH the
#              pointer must be the screen's pixel (stretch.txt; docs/adr/1701-*.md).
#   --sss      also SSS's render scenes (default: every scene in
#              conformance/sss-render-passing.txt), with the game built by
#              scripts/sss-game.sh: each scene runs on the headless build with
#              QBRT_FRAME_DIR (every QBRT_LIBRETRO_FRAME_EVERY-th frame, default
#              10) and as a core in the frontend with the same arguments
#              (the scene's own and its input script) and the settings file
#              the scene starts with, if it names one; the core's frames must
#              equal the headless frames and its screenshots (shot-N.png) the
#              headless build's, byte for byte. Each scene runs with no
#              controller on either side (no-pad.input), then the *_pad scenes
#              and about again with one: the RetroPad in the core and the same
#              controller from xpad.pads (QBRT_PADS) on the headless side, and
#              those screenshots must also match SSS's goldens with the
#              scene's masks (tools/imgdiff.bas, tolerance 0). SSS draws its
#              prompts for a controller attached at startup.
#
# Results under build/libretro-test/. Every program runs with stdin from
# /dev/null under a wall-clock limit (QBOOSTER_RUN_TIMEOUT seconds, default 120
# for the probe, QBOOSTER_RENDER_TIMEOUT, default 300, for a scene).
#
# Environment: CC, SSS_DIR, QBOOSTER_RUN_TIMEOUT, QBOOSTER_RENDER_TIMEOUT,
# QBRT_LIBRETRO_FRAME_EVERY.
set -uo pipefail

ROOT=$(cd "$(dirname "$0")/.." && pwd -P)
CC=${CC:-cc}
RUN_TIMEOUT=${QBOOSTER_RUN_TIMEOUT:-120}
SCENE_TIMEOUT=${QBOOSTER_RENDER_TIMEOUT:-300}
EVERY=${QBRT_LIBRETRO_FRAME_EVERY:-10}
OUT=$ROOT/build/libretro-test
TESTS=$ROOT/runtime/tests/libretro

die() { echo "libretro-test: $*" >&2; exit 2; }

SSS_MODE=0
if [ "${1:-}" = --sss ]; then
    SSS_MODE=1
    shift
fi
case ${1:-} in -*) die "usage: $0 [--sss [SCENE ...]]" ;; esac

cd "$ROOT" || exit 2
rm -rf "$OUT"
mkdir -p "$OUT"
timeout 900 make --no-print-directory -s all >"$OUT/make.log" 2>&1 || { tail -n 30 "$OUT/make.log"; die "make failed"; }
CFLAGS=$(make --no-print-directory -s print-cflags)
LIBS=$(make --no-print-directory -s print-libs)

# The frontend: the project's warning flags, and nothing printed.
FRONTEND=$OUT/retro-frontend
DL=-ldl
case $("$CC" -dumpmachine 2>/dev/null) in *-w64-*) DL= ;; esac # Windows: LoadLibrary, in kernel32
# shellcheck disable=SC2086 # CFLAGS and LIBS are word lists
timeout 300 "$CC" $CFLAGS -o "$FRONTEND" "$TESTS/frontend.c" $DL -lm </dev/null >"$OUT/frontend.log" 2>&1 ||
    { cat "$OUT/frontend.log"; die "the frontend does not build"; }
[ ! -s "$OUT/frontend.log" ] || { cat "$OUT/frontend.log"; die "the frontend's compile printed diagnostics"; }

failed=0
fail() { echo "FAIL $*"; failed=1; }

# ---- the probe ----------------------------------------------------------------
P=$OUT/probe
mkdir -p "$P/headless" "$P/core"
if ! timeout 120 build/qbooster "$TESTS/probe.bas" -o "$P/probe.c" </dev/null >"$P/qbooster.log" 2>&1; then
    cat "$P/qbooster.log"
    die "qbooster rejected probe.bas"
fi
# shellcheck disable=SC2086
timeout 300 "$CC" $CFLAGS -Iruntime/core -o "$P/probe" "$P/probe.c" $LIBS </dev/null >"$P/cc.log" 2>&1 ||
    { cat "$P/cc.log"; die "probe.c does not build"; }
[ ! -s "$P/cc.log" ] || { cat "$P/cc.log"; die "the compile of probe.c printed diagnostics"; }
scripts/libretro-core.sh -o "$P/probe_libretro.so" "$TESTS/probe.bas" >"$P/core.log" 2>&1 ||
    { cat "$P/core.log"; die "the probe core does not build"; }

(cd "$P/headless" && QBRT_FRAME_DIR=frames QBRT_AUDIO_WAV=audio.wav QBRT_AUDIO_DRAIN=never \
    timeout "$RUN_TIMEOUT" ../probe </dev/null >out.txt 2>err.txt) ||
    fail "probe: the headless build exited $? (see $P/headless/err.txt)"
(cd "$P/core" && timeout "$RUN_TIMEOUT" "$FRONTEND" --shutdown --runs 600 --save-dir . \
    --input "$TESTS/probe.input" --ref-frames "$P/headless/frames" --ref-wav "$P/headless/audio.wav" \
    "$P/probe_libretro.so" </dev/null >out.txt 2>err.txt) ||
    fail "probe: the core in the frontend exited $?: $(grep -v '^core: ' "$P/core/err.txt" | head -n 20)"
grep '^retro-frontend: probe:' "$P/core/err.txt"
head -c 65536 "$P/core/out.txt" | diff -u "$TESTS/probe.txt" - >"$P/out.diff" ||
    { head -n 40 "$P/out.diff"; fail "probe: the program's output differs from probe.txt"; }
[ "$failed" = 1 ] || echo "probe: ok"

# ---- END's prompt: a core never reads descriptor 0 (docs/adr/1223-*.md) -------------
# The frontend's stdin is a pipe that never ends (--open-stdin); the core's output must
# equal the headless build's with stdin at its end.
E=$OUT/end
mkdir -p "$E/headless" "$E/core"
efail=0
timeout 120 build/qbooster "$TESTS/end.bas" -o "$E/end.c" </dev/null >"$E/qbooster.log" 2>&1 ||
    { cat "$E/qbooster.log"; die "qbooster rejected end.bas"; }
# shellcheck disable=SC2086
timeout 300 "$CC" $CFLAGS -Iruntime/core -o "$E/end" "$E/end.c" $LIBS </dev/null >"$E/cc.log" 2>&1 ||
    { cat "$E/cc.log"; die "end.c does not build"; }
scripts/libretro-core.sh -o "$E/end_libretro.so" "$TESTS/end.bas" >"$E/core.log" 2>&1 ||
    { cat "$E/core.log"; die "the end core does not build"; }
(cd "$E/headless" && timeout "$RUN_TIMEOUT" ../end </dev/null >out.txt 2>err.txt) ||
    { fail "end: the headless build exited $? (see $E/headless/err.txt)"; efail=1; }
(cd "$E/core" && timeout 60 "$FRONTEND" --open-stdin --shutdown --runs 100 --save-dir . \
    "$E/end_libretro.so" </dev/null >out.txt 2>err.txt) ||
    { fail "end: the core in the frontend exited $?: $(grep -v '^core: ' "$E/core/err.txt" | head -n 20)"; efail=1; }
head -c 65536 "$E/core/out.txt" | diff -u "$E/headless/out.txt" - >"$E/out.diff" ||
    { head -n 40 "$E/out.diff"; fail "end: the core's output differs from the headless build's"; efail=1; }
[ "$efail" = 1 ] || echo "end: ok"

# ---- the pointer under $RESIZE:STRETCH (docs/adr/1701-*.md) ------------------------------
S=$OUT/stretch
mkdir -p "$S"
sfail=0
scripts/libretro-core.sh -o "$S/stretch_libretro.so" "$TESTS/stretch.bas" >"$S/core.log" 2>&1 ||
    { cat "$S/core.log"; die "the stretch core does not build"; }
(cd "$S" && timeout 60 "$FRONTEND" --shutdown --runs 600 --save-dir . --input "$TESTS/stretch.input" \
    "$S/stretch_libretro.so" </dev/null >out.txt 2>err.txt) ||
    { fail "stretch: the core in the frontend exited $?: $(grep -v '^core: ' "$S/err.txt" | head -n 20)"; sfail=1; }
head -c 65536 "$S/out.txt" | diff -u "$TESTS/stretch.txt" - >"$S/out.diff" ||
    { head -n 40 "$S/out.diff"; fail "stretch: the program's output differs from stretch.txt"; sfail=1; }
[ "$sfail" = 1 ] || echo "stretch: ok"

# ---- the voices of SOUND and PLAY (docs/adr/1622-*.md) ------------------------------------
# A voice started while another plays is in the audio of the runs that follow, with the other one.
V=$OUT/voices
mkdir -p "$V"
scripts/libretro-core.sh -o "$V/voices_libretro.so" "$TESTS/voices.bas" >"$V/core.log" 2>&1 ||
    { cat "$V/core.log"; die "the voices core does not build"; }
# While the program waits, the frontend calls on without a clock, a million times in a second: the limit is the timeout.
(cd "$V" && timeout 60 "$FRONTEND" --shutdown --runs 1000000000 --save-dir . --audio audio.s16 \
    "$V/voices_libretro.so" </dev/null >out.txt 2>err.txt) ||
    fail "voices: the core in the frontend exited $?: $(grep -v '^core: ' "$V/err.txt" | head -n 20)"
# the frames played, the first and the last in which the right side differs, and how many do
heard=$(od -An -v -td2 -w4 "$V/audio.s16" | awk '{ d = $2 - $1 } $1 || $2 { last = NR } d > 300 || d < -300 { if (!n++) from = NR; to = NR }
    END { print last + 0, from + 0, to + 0, n + 0 }')
read -r last from to n <<<"$heard"
if [ "$last" -ge 90000 ] && [ "$last" -le 97000 ] && [ "$from" -ge 20000 ] && [ "$from" -le 28000 ] && [ $((to - from)) -le 24000 ] && [ "$n" -ge 20000 ]; then
    echo "voices: ok, $last frames, the second voice in frames $from to $to"
else
    fail "voices: $last frames, the second voice in frames $from to $to ($n of them): not a tune of 96000 with the second voice from about frame 24000"
fi

# ---- SSS's render scenes ----------------------------------------------------------
if [ "$SSS_MODE" = 1 ]; then
    SSS=${SSS_DIR:+$(SSS_DIR=$SSS_DIR scripts/fetch-sss.sh | tail -n 1)}
    [ -n "$SSS" ] || SSS=$(scripts/fetch-sss.sh | tail -n 1)
    SSS=$(cd "$SSS" && pwd -P)
    QBOOSTER_BUILD_TARGET=${QBOOSTER_BUILD_TARGET:-libretro} scripts/sss-game.sh sss.bas tools/imgdiff.bas >"$OUT/sss-game.log" 2>&1 ||
        { tail -n 30 "$OUT/sss-game.log"; die "scripts/sss-game.sh failed"; }
    GAME=$ROOT/build/sss-game
    scripts/libretro-core.sh -o "$OUT/sss_libretro.so" --name sss "$GAME/sss.c" >"$OUT/sss-core.log" 2>&1 ||
        { cat "$OUT/sss-core.log"; die "the SSS core does not build"; }
    if [ $# -gt 0 ]; then
        scenes=("$@")
    else
        mapfile -t scenes < <(sed -e 's/#.*//' -e 's/[[:space:]]//g' conformance/sss-render-passing.txt | grep -v '^$')
    fi

    # run_scene SCENE MODE: MODE nopad (no controller on either side) or pad (the
    # RetroPad in the core, the same controller from xpad.pads on the headless side,
    # and the screenshots also against SSS's goldens with the scene's masks).
    run_scene() {
        local scene=$1 mode=$2 sf shots last fr shot ok S settings masks=() extra=() frames=() args=() padenv=() input=()
        sf=$SSS/tests/render/scenes/$scene.txt
        [ -f "$sf" ] || { fail "$scene: no $sf"; return; }
        shots=$(sed -n 's/^#! *shots: *//p' "$sf")
        read -r -a extra <<<"$(sed -n 's/^#! *args: *//p' "$sf")"
        while read -r m; do [ -n "$m" ] && masks+=(--mask "$m"); done <<<"$(sed -n 's/^#! *mask: *//p' "$sf")"
        last=0
        IFS=, read -r -a frames <<<"$shots"
        for fr in "${frames[@]}"; do [ "$fr" -gt "$last" ] && last=$fr; done
        args=("${extra[@]}" --frames "$((last + 1))" --screenshot-at "$shots" --settings-dir . --input-script "$sf")
        if [ "$mode" = pad ]; then
            padenv=(QBRT_PADS="$TESTS/xpad.pads")
        else
            input=(--input "$TESTS/no-pad.input")
        fi
        S=$OUT/sss/$mode/$scene
        mkdir -p "$S/headless" "$S/core/sss"
        # a scene that starts with saved settings: the core's start directory is its save directory's sss/
        settings=$(sed -n 's/^#! *settings: *//p' "$sf")
        if [ -n "$settings" ]; then
            cp "$SSS/tests/render/fixtures/$settings" "$S/headless/sss_settings.ini" &&
                cp "$SSS/tests/render/fixtures/$settings" "$S/core/sss/sss_settings.ini" ||
                { fail "$scene: no settings fixture $settings"; return; }
        fi
        (cd "$S/headless" && env "${padenv[@]}" QBRT_FRAME_DIR=frames QBRT_FRAME_EVERY="$EVERY" QBRT_AUDIO_DRAIN=never \
            timeout "$SCENE_TIMEOUT" "$GAME/sss" "${args[@]}" </dev/null >out.txt 2>err.txt) ||
            { fail "$scene ($mode): the headless build exited $?"; return; }
        printf '%s\n' "${args[@]}" >"$S/core/sss.args"
        (cd "$S/core" && timeout "$SCENE_TIMEOUT" "$FRONTEND" --shutdown --runs 100000 --save-dir . "${input[@]}" \
            --ref-frames "$S/headless/frames" "$OUT/sss_libretro.so" "$S/core/sss.args" </dev/null >out.txt 2>err.txt) ||
            { fail "$scene ($mode): the core in the frontend exited $?: $(grep -v '^core: ' "$S/core/err.txt" | head -n 5)"; return; }
        ok=1
        for fr in "${frames[@]}"; do
            shot=$S/core/sss/shot-$fr.png
            if [ ! -f "$shot" ] || ! cmp -s "$S/headless/shot-$fr.png" "$shot"; then
                fail "$scene ($mode): shot-$fr.png differs from the headless build's or is missing"
                ok=0
            elif [ "$mode" = pad ] && ! (cd "$S" && timeout 60 "$GAME/imgdiff" "$SSS/tests/render/golden/$scene-$fr.png" "$shot" \
                --tol 0 --max-frac 0 "${masks[@]}" </dev/null >"imgdiff-$fr.txt" 2>&1); then
                fail "$scene ($mode): shot-$fr.png does not match SSS's golden: $(tail -n 1 "$S/imgdiff-$fr.txt")"
                ok=0
            fi
        done
        [ "$ok" = 0 ] || echo "$scene ($mode): ok, $(sed -n 's/^retro-frontend: sss: //p' "$S/core/err.txt")"
    }

    for scene in "${scenes[@]}"; do
        run_scene "$scene" nopad
    done
    # SSS draws its prompts for the controller when one is attached at startup
    # (src/3d/input.bas E3D_CtrlInit), so the scenes that use the controller, and
    # about, which shows the title's start prompt, run again with one attached.
    for scene in "${scenes[@]}"; do
        case $scene in *_pad | about) run_scene "$scene" pad ;; esac
    done
fi

if [ "$failed" = 1 ]; then
    echo "libretro-test: FAILED"
    exit 1
fi
echo "libretro-test: passed"
