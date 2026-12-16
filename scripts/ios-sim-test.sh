#!/usr/bin/env bash
# The iOS launch probe (docs/adr/1073-*.md): runtime/tests/ios/probe.bas built
# by scripts/ios-build.sh with probe.txt in its bundle, installed on a booted
# simulator device and run by scripts/ios-run.sh, straight through and, with
# --host-driven, host-driven. It must print runtime/tests/ios/probe.expected
# (its arguments, environment, start directory, a host file named by absolute
# path, the bundle's data file, 120 frames presented in its window), leave
# probe.out in its start directory and exit with status 3. probe.expected is
# written for this test, not blessed: it checks the app's surroundings, which
# qb64pe does not have.
#
# usage: QBOOSTER_IOS_DEVICE=UDID scripts/ios-sim-test.sh [--host-driven]
set -uo pipefail

ROOT=$(cd "$(dirname "$0")/.." && pwd -P)
die() { echo "ios-sim-test: $*" >&2; exit 2; }
[ -n "${QBOOSTER_IOS_DEVICE:-}" ] || die "QBOOSTER_IOS_DEVICE must name a booted simulator device"
mode=straight
case ${1:-} in
'') ;;
--host-driven) mode=host ;;
*) die "usage: $0 [--host-driven]" ;;
esac
cd "$ROOT" || exit 2
T=runtime/tests/ios
OUT=$ROOT/build/ios/probe-$mode
rm -rf "$OUT"
mkdir -p "$OUT"
app=$(scripts/ios-build.sh -o "$OUT/probe.app" "$T/probe.bas" "$T/probe.txt" | tail -n 1) || die "scripts/ios-build.sh failed"
timeout 300 xcrun simctl install "$QBOOSTER_IOS_DEVICE" "$app" </dev/null || die "simctl install failed"

cd "$OUT" || exit 2
QBOOSTER_IOS_BUNDLE_ID=org.qbooster.probe QBRT_PROBE=ios QBRT_EXEC=$mode QBOOSTER_IOS_TIMEOUT=600 \
    "$ROOT/scripts/ios-run.sh" "$ROOT/$T/probe.txt" >probe.log 2>"probe.err"
status=$?
grep -v -E '^[0-9]{4}-[0-9]{2}-[0-9]{2} [0-9:.]+ probe\[' probe.log >probe.got
fail=0
if diff "$ROOT/$T/probe.expected" probe.got; then
    echo "ios-sim-test ($mode): output as expected"
else
    echo "ios-sim-test ($mode): output differs (< expected, > got)"
    fail=1
fi
[ "$status" = 3 ] || { echo "ios-sim-test ($mode): exit status $status, expected 3"; cat probe.err; fail=1; }
# PRINT # ends a line with CR LF, as qb64pe's does
[ "$(cat probe.out 2>/dev/null)" = $'written by the probe\r' ] || { echo "ios-sim-test ($mode): no probe.out from the start directory"; fail=1; }
[ "$fail" = 1 ] || echo "ios-sim-test ($mode): PASSED (exit status 3, probe.out copied back)"
exit "$fail"
