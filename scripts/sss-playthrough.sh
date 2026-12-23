#!/usr/bin/env bash
# Milestone M4 playthrough (#52): SSS's scripted runs, by SSS's own runners, with
# the game built by scripts/sss-game.sh.
#
# usage: scripts/sss-playthrough.sh [--qb64pe | --libretro | --ios | --steamdeck] [--suspend] [--no-build] [CASE ...]
#
#   CASE       playthrough  tests/playthrough/run.sh (the whole game, seeded, 13100 frames)
#              tutorial     tests/tutorial/run.sh            (default case: full)
#              waiver       tests/tutorial/run.sh waiver
#              gated        tests/tutorial/run.sh gated
#              default: all four, run at the same time
#   --qb64pe   the qb64pe build, under the real xvfb-run (dev container only:
#              scripts/dev.sh scripts/sss-playthrough.sh --qb64pe); reports, no
#              comparison. scripts/sss-game-oracle.sh uses it to record the logs.
#   --libretro the qbooster build as a libretro core (docs/adr/1069-*.md), built
#              by scripts/libretro-core.sh from build/sss-game/sss.c, in the test
#              frontend runtime/tests/libretro/frontend.c: SSS_BIN is
#              scripts/libretro-sss.sh, which passes the runner's arguments to
#              the core as content and runs one process per case (a core runs
#              its program once per process); compared as the qbooster build is
#   --ios      the qbooster build as an iOS app (docs/adr/1073-*.md), built by
#              scripts/ios-build.sh from build/sss-game/sss.c and installed on
#              the booted simulator device QBOOSTER_IOS_DEVICE (macOS only):
#              SSS_BIN is scripts/ios-run.sh, which launches the app with the
#              runner's arguments and environment and copies the files it left
#              in its start directory into the launch folder; one app runs at a
#              time, so the cases run one after another; compared as the
#              qbooster build is
#   --steamdeck the Linux and Steam Deck download's program (docs/adr/1380-*.md,
#              docs/adr/1462-*.md), build/steamdeck/dist/sss as
#              scripts/steamdeck-pack.sh left it, SDL2 linked in; nothing is
#              built; compared as the qbooster build is
#   --suspend  5 s into the runs stop every process of the program with
#              SIGSTOP for 10 s, then continue it (a suspend and resume: the
#              clock jumps while nothing of the program runs); fails when no
#              process was running then. On the CI runner the
#              playthrough (13100 frames) took 15 s; the waiver and gated runs
#              (1800 and 1500 frames) may be over by 5 s.
#   --no-build use the build scripts/sss-game.sh already made (the core and the
#              frontend, or the app, are built again)
#
# Each runner runs unchanged from the SSS checkout with SSS_BIN set to the build
# and its launch folder (PLAYTHROUGH_OUT, TUTORIAL_OUT) at
# build/sss-playthrough/<builder>/CASE, which keeps milestones.log, game.out and
# sss_telemetry.csv; the runner's own output is CASE.log next to it. The runners
# have their own wall-clock limits (900 s and 300 s); each also runs under
# timeout with stdin from /dev/null.
#
# The runners need an X display: with DISPLAY unset they start the game under
# xvfb-run. The headless backend opens no window, so for the qbooster build
# DISPLAY is unset and scripts/sss-shims/ is first on PATH, whose xvfb-run runs
# the game directly; the result does not depend on the host having Xvfb. The
# libretro core opens no window either.
#
# A case passes when its runner passes (its expected milestones, telemetry and
# frame limits) and, for the qbooster, libretro and iOS builds, its milestones.log (frame numbers
# and NARR lines included) is byte-identical to the qb64pe build's, recorded in
# conformance/sss-game/milestones/CASE.log by scripts/sss-game-oracle.sh --bless.
#
# tests/playthrough/determinism.sh (flat out against --realtime, which takes the
# playthrough's length in real time, about 4 minutes) is not run here: frame
# pacing is #58.
#
# Environment: SSS_DIR (default: scripts/fetch-sss.sh), CC, QB64PE.
set -uo pipefail

ROOT=$(cd "$(dirname "$0")/.." && pwd -P)
LOGS="$ROOT/conformance/sss-game/milestones"

die() { echo "sss-playthrough: $*" >&2; exit 2; }

BUILDER=qbooster
BUILD=1
SUSPEND=0
while [ $# -gt 0 ]; do
    case $1 in
    --qb64pe) BUILDER=qb64pe ;;
    --libretro) BUILDER=libretro ;;
    --ios) BUILDER=ios ;;
    --steamdeck) BUILDER=steamdeck BUILD=0 ;;
    --suspend) SUSPEND=1 ;;
    --no-build) BUILD=0 ;;
    -*) die "usage: $0 [--qb64pe | --libretro | --ios | --steamdeck] [--suspend] [--no-build] [CASE ...]" ;;
    *) break ;;
    esac
    shift
done
# the artifact whose lines of assets/.env the build carries (docs/adr/1486-*.md)
case "$BUILDER" in
ios) export QBOOSTER_BUILD_TARGET=${QBOOSTER_BUILD_TARGET:-sss-ios} ;;
libretro) export QBOOSTER_BUILD_TARGET=${QBOOSTER_BUILD_TARGET:-libretro} ;;
esac
[ $# -gt 0 ] || set -- playthrough tutorial waiver gated
for c in "$@"; do
    case $c in playthrough | tutorial | waiver | gated) ;; *) die "unknown case $c (playthrough, tutorial, waiver, gated)" ;; esac
done

cd "$ROOT" || exit 2
SSS=${SSS_DIR:+$(SSS_DIR=$SSS_DIR scripts/fetch-sss.sh | tail -n 1)}
[ -n "$SSS" ] || SSS=$(scripts/fetch-sss.sh | tail -n 1)
[ -x "$SSS/tests/playthrough/run.sh" ] || die "no tests/playthrough/run.sh in $SSS"
SSS=$(cd "$SSS" && pwd -P)

if [ "$BUILDER" = steamdeck ]; then
    BIN="$ROOT/build/steamdeck/dist/sss"
    PATH="$ROOT/scripts/sss-shims:$PATH"
    unset DISPLAY
elif [ "$BUILDER" != qb64pe ]; then
    [ "$BUILD" = 0 ] || scripts/sss-game.sh sss.bas || die "scripts/sss-game.sh failed"
    BIN="$ROOT/build/sss-game/sss"
    PATH="$ROOT/scripts/sss-shims:$PATH"
    unset DISPLAY
else
    [ "$BUILD" = 0 ] || scripts/sss-game.sh --qb64pe sss.bas || die "scripts/sss-game.sh --qb64pe failed"
    BIN="$ROOT/build/sss-game/qb64pe/sss"
    [ -n "${DISPLAY:-}" ] || command -v xvfb-run >/dev/null || die "no DISPLAY and no xvfb-run; run in the dev container (scripts/dev.sh $0 --qb64pe)"
fi
[ -x "$BIN" ] || die "no $BIN (build it with scripts/sss-game.sh)"
export PATH

OUT="$ROOT/build/sss-playthrough/$BUILDER"
rm -rf "$OUT"
mkdir -p "$OUT"

if [ "$BUILDER" = libretro ]; then
    mkdir -p "$OUT/bin"
    scripts/libretro-core.sh -o "$OUT/bin/sss_libretro.so" --name sss "$ROOT/build/sss-game/sss.c" >"$OUT/bin/core.log" 2>&1 ||
        { tail -n 30 "$OUT/bin/core.log"; die "the SSS core does not build"; }
    # shellcheck disable=SC2046 # the flags are a word list
    timeout 300 "${CC:-cc}" $(make --no-print-directory -s print-cflags) -o "$OUT/bin/retro-frontend" runtime/tests/libretro/frontend.c -ldl -lm \
        </dev/null >"$OUT/bin/frontend.log" 2>&1 || { cat "$OUT/bin/frontend.log"; die "the frontend does not build"; }
    [ ! -s "$OUT/bin/frontend.log" ] || { cat "$OUT/bin/frontend.log"; die "the frontend's compile printed diagnostics"; }
    export QBOOSTER_RETRO_FRONTEND="$OUT/bin/retro-frontend" QBOOSTER_RETRO_CORE="$OUT/bin/sss_libretro.so"
    BIN="$ROOT/scripts/libretro-sss.sh"
elif [ "$BUILDER" = ios ]; then
    [ -n "${QBOOSTER_IOS_DEVICE:-}" ] || die "--ios needs QBOOSTER_IOS_DEVICE, a booted simulator device (scripts/ios-sim.sh boot)"
    mkdir -p "$OUT/bin"
    scripts/ios-build.sh -o "$OUT/bin/sss.app" --name sss "$ROOT/build/sss-game/sss.c" >"$OUT/bin/app.log" 2>&1 ||
        { tail -n 30 "$OUT/bin/app.log"; die "the SSS app does not build"; }
    timeout 300 xcrun simctl install "$QBOOSTER_IOS_DEVICE" "$OUT/bin/sss.app" </dev/null || die "simctl install failed"
    export QBOOSTER_IOS_BUNDLE_ID=org.qbooster.sss
    BIN="$ROOT/scripts/ios-run.sh"
fi

# Under make TARGET=wiiu-linux the game runs under qemu-ppc, a few times slower
# than natively (docs/adr/1431-*.md): the tutorial runner's limit is the
# playthrough runner's 900 s instead of its own 300 s.
TUT_LIMIT=${TUTORIAL_TIMEOUT:-300}
[ "$(make --no-print-directory -s print-target)" != wiiu-linux ] || TUT_LIMIT=${TUTORIAL_TIMEOUT:-900}

run_case() { # CASE
    local c=$1 dir="$OUT/$1"
    case $c in
    playthrough)
        SSS_BIN="$BIN" PLAYTHROUGH_OUT="$dir" timeout 1000 "$SSS/tests/playthrough/run.sh" ;;
    tutorial)
        SSS_BIN="$BIN" TUTORIAL_OUT="$dir" TUTORIAL_TIMEOUT="$TUT_LIMIT" timeout $((TUT_LIMIT + 100)) "$SSS/tests/tutorial/run.sh" ;;
    *)
        SSS_BIN="$BIN" TUTORIAL_OUT="$dir" TUTORIAL_TIMEOUT="$TUT_LIMIT" timeout $((TUT_LIMIT + 100)) "$SSS/tests/tutorial/run.sh" "$c" ;;
    esac
}

# the pids of the running processes of $BIN, from /proc (no procps needed)
program_pids() {
    local p exe
    for p in /proc/[0-9]*; do
        exe=$(readlink "$p/exe" 2>/dev/null) || continue
        [ "$exe" = "$BIN" ] && echo "${p#/proc/}"
    done
}

# --suspend: 5 s in, SIGSTOP every process of the program for 10 s, then SIGCONT
suspend_resume() {
    local pids
    sleep 5
    pids=$(program_pids)
    [ -n "$pids" ] || { echo "no process of $BIN was running at 5 s" >"$OUT/suspend.log"; return; }
    # shellcheck disable=SC2086 # a list of pids
    kill -STOP $pids
    echo "stopped $(wc -w <<<"$pids") process(es) of $BIN at 5 s" >"$OUT/suspend.log"
    sleep 10
    # shellcheck disable=SC2086
    kill -CONT $pids
    echo "continued them at 15 s" >>"$OUT/suspend.log"
}

trap 'kill $(jobs -p) 2>/dev/null; exit 130' INT TERM
start=$SECONDS
runs=()
for c in "$@"; do
    (run_case "$c" </dev/null >"$OUT/$c.log" 2>&1; echo $? >"$OUT/$c.status") &
    runs+=($!)
    [ "$BUILDER" != ios ] || wait
done
spid=
if [ "$SUSPEND" = 1 ]; then
    suspend_resume &
    spid=$!
fi
wait "${runs[@]}"
if [ -n "$spid" ]; then
    wait "$spid"
    cat "$OUT/suspend.log"
fi
secs=$((SECONDS - start))

# The recorded log without its leading # lines, byte for byte: tail, not grep -v
# or sed, which on MSYS2 (Windows) drop the CR of the log's CR LF line ends.
recorded() { tail -n +"$(($(grep -c '^#' "$1") + 1))" "$1"; }

fail=0
if [ -n "$spid" ] && ! grep -q '^continued' "$OUT/suspend.log"; then
    echo "sss-playthrough: --suspend stopped nothing"
    fail=1
fi
for c in "$@"; do
    status=$(cat "$OUT/$c.status" 2>/dev/null || echo none)
    verdict=$(grep -E '^(PLAYTHROUGH|TUTORIAL RUN) (PASSED|FAILED)' "$OUT/$c.log" | tail -n 1)
    [ -n "$verdict" ] || verdict="runner exited $status with no verdict"
    echo "$c: $verdict"
    if [ "$status" != 0 ]; then
        tail -n 5 "$OUT/$c.log" | sed 's/^/    /'
        fail=1
    fi
    [ "$BUILDER" != qb64pe ] || continue
    if [ ! -f "$LOGS/$c.log" ]; then
        echo "    no $LOGS/$c.log; record it with scripts/dev.sh scripts/sss-game-oracle.sh --bless"
        fail=1
    elif cmp -s <(recorded "$LOGS/$c.log") "$OUT/$c/milestones.log"; then
        echo "    milestones.log identical to the qb64pe build's ($(grep -vc '^#' "$LOGS/$c.log") lines)"
    else
        echo "    milestones.log differs from the qb64pe build's (< qb64pe, > $BUILDER):"
        diff <(recorded "$LOGS/$c.log") "$OUT/$c/milestones.log" | head -n 10 | sed 's/^/    /'
        echo "    first line, bytes (qb64pe, then $BUILDER):"
        recorded "$LOGS/$c.log" | head -n 1 | od -c | head -n 3 | sed 's/^/    /'
        head -n 1 "$OUT/$c/milestones.log" | od -c | head -n 3 | sed 's/^/    /'
        fail=1
    fi
done
echo "sss-playthrough: $BUILDER build, $# runs in ${secs}s; launch folders in build/sss-playthrough/$BUILDER/"
exit "$fail"
