#!/usr/bin/env bash
# Diagnostic run for #73 on a GitHub macOS runner (branch diag/ios-73 only):
# the iOS job's steps with #303 (train/34) merged and the app host-driven by default.
set -uxo pipefail
ROOT=$(cd "$(dirname "$0")/.." && pwd -P)
cd "$ROOT"
timeout 900 make -s WERROR=1 </dev/null || exit 1
QBOOSTER_IOS_DEVICE=$(scripts/ios-sim.sh boot | tail -n 1) || exit 1
export QBOOSTER_IOS_DEVICE
fail=0
scripts/ios-sim-test.sh || fail=1
scripts/ios-sim-test.sh --host-driven || fail=1
SSS_TOKEN=${GITHUB_TOKEN:-} scripts/fetch-sss.sh | tail -n 1
scripts/sss-playthrough.sh --ios || fail=1
timeout 60 xcrun simctl spawn "$QBOOSTER_IOS_DEVICE" log show --last 60m --style compact \
    --predicate 'eventMessage CONTAINS[c] "threading violation" OR eventMessage CONTAINS[c] "Main Thread Checker"' </dev/null | tail -20
scripts/ios-sim.sh delete "$QBOOSTER_IOS_DEVICE"
exit "$fail"
