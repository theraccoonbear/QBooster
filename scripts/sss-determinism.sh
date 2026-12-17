#!/usr/bin/env bash
# Milestone M4 frame pacing (#58): SSS's tests/playthrough/determinism.sh run
# against the game built with qbooster. The scripted playthrough runs flat out
# and with --realtime (_LIMIT 60), and the two runs must reach the same game
# state on the same frames (milestones.log, NARR lines included, and the
# telemetry CSV without its wall-clock columns).
#
# usage: scripts/sss-determinism.sh [ARGS...]
#   ARGS go to determinism.sh: none runs both modes and compares them;
#   "run <uncapped|realtime> DIR" and "compare DIRA DIRB" as SSS documents them.
#
# The game is built from a clone of the SSS checkout at the pinned commit in
# build/sss-determinism/src (the checkout itself is never written): an empty
# assets/.env (no telemetry or leaderboard credentials, as run.sh requires),
# src/sys/version.bas from SSS's tools/make-version.sh, then qbooster -> C ->
# cc with the project flags. The --realtime run takes the playthrough's length
# in real time, about four minutes.
#
# run.sh asks for an X display, which the qb64pe build needs. The qbooster
# build is headless and opens none, so when DISPLAY is unset and xvfb-run is
# not installed, DISPLAY is set to a placeholder for run.sh's check.
#
# Outputs: build/sss-determinism/ (sss.c, the sss binary, build.log, and the
# launch folders playthrough-uncapped/ and playthrough-realtime/).
#
# Environment: SSS_DIR (default: scripts/fetch-sss.sh), CC, PLAYTHROUGH_TIMEOUT
# (seconds per run, run.sh's default 900).
set -uo pipefail

ROOT=$(cd "$(dirname "$0")/.." && pwd -P)
CC=${CC:-cc}
OUT="$ROOT/build/sss-determinism"
STAGE="$OUT/src"

die() { echo "sss-determinism: $*" >&2; exit 2; }

cd "$ROOT" || exit 2
SSS=${SSS_DIR:+$(SSS_DIR=$SSS_DIR scripts/fetch-sss.sh | tail -n 1)}
[ -n "$SSS" ] || SSS=$(scripts/fetch-sss.sh | tail -n 1)
SSS=$(cd "$SSS" && pwd -P) || die "no SSS checkout"
PIN=$(grep -v '^#' sss.ref | tr -d '[:space:]')

timeout 300 make --no-print-directory -s all >/dev/null 2>&1 || die "build failed"
CFLAGS=$(make --no-print-directory -s print-cflags)

rm -rf "$OUT"
mkdir -p "$OUT"
timeout 300 git clone -q --no-checkout "$SSS" "$STAGE" </dev/null || die "cannot clone $SSS"
timeout 300 git -C "$STAGE" checkout -q --detach "$PIN" </dev/null || die "SSS commit $PIN not in $SSS"
: >"$STAGE/assets/.env"
timeout 60 "$STAGE/tools/make-version.sh" </dev/null >"$OUT/build.log" 2>&1 || die "make-version.sh failed (see $OUT/build.log)"

echo "sss-determinism: building sss.bas at $PIN with qbooster"
# from the SSS root: its $EMBED paths are relative to the working directory (ADR-0015)
(cd "$STAGE" && timeout 120 "$ROOT/build/qbooster" sss.bas -o "$OUT/sss.c") \
    </dev/null >>"$OUT/build.log" 2>&1 || { tail -n 5 "$OUT/build.log" >&2; die "qbooster rejected sss.bas"; }
# shellcheck disable=SC2086
timeout 900 scripts/cc-program.sh "$OUT/sss" "$OUT/sss.c" "$CC" $CFLAGS -Iruntime/core -- build/libqbrt.a -lpthread -lm \
    </dev/null >>"$OUT/build.log" 2>&1 || { tail -n 20 "$OUT/build.log" >&2; die "cc failed for sss.c"; }

if [ -z "${DISPLAY:-}" ] && ! command -v xvfb-run >/dev/null; then
    export DISPLAY=:qbooster-headless
fi
export SSS_BIN="$OUT/sss"
export PLAYTHROUGH_OUT="$OUT/playthrough"
"$STAGE/tests/playthrough/determinism.sh" "$@" </dev/null
