#!/usr/bin/env bash
# Diagnostic run for #73 on a GitHub macOS runner (branch diag/ios-73 only).
set -uxo pipefail
ROOT=$(cd "$(dirname "$0")/.." && pwd -P)
cd "$ROOT"
OUTD=$ROOT/build/diag
mkdir -p "$OUTD"

timeout 900 make -s </dev/null || exit 1
printf 'probe data line\n' >build/probe.txt
APP=$(scripts/ios-build.sh runtime/tests/ios/probe.bas build/probe.txt | tail -n 1) || exit 1
UDID=$(scripts/ios-sim.sh boot | tail -n 1) || exit 1
timeout 300 xcrun simctl install "$UDID" "$APP" </dev/null; echo "install status=$?"
C=$(xcrun simctl get_app_container "$UDID" org.qbooster.probe data)
echo "HOST FILE" >"$ROOT/build/hostfile.txt"

for i in 1 2 3; do
    start=$SECONDS
    SIMCTL_CHILD_QBRT_PROBE=run$i timeout 400 xcrun simctl launch --console-pty --terminate-running-process "$UDID" org.qbooster.probe "$ROOT/build/hostfile.txt" </dev/null >"$OUTD/pty$i.out" 2>&1
    echo "launch $i status=$? after $((SECONDS - start)) s"; cat -v "$OUTD/pty$i.out"
    ls -la "$C/Documents"
done
timeout 60 xcrun simctl spawn "$UDID" log show --last 15m --style compact --predicate 'eventMessage CONTAINS[c] "org.qbooster.probe" AND (eventMessage CONTAINS[c] "exit" OR eventMessage CONTAINS[c] "terminat")' </dev/null 2>&1 | tail -40
timeout 60 xcrun simctl spawn "$UDID" log show --last 15m --style compact --predicate 'process == "probe"' </dev/null 2>&1 | grep -v -i "xpc\|KeyWindow\|BackgroundTask\|EventDeferring" | tail -40
start=$SECONDS
timeout 60 xcrun simctl launch "$UDID" org.qbooster.probe shot </dev/null
sleep 1
timeout 60 xcrun simctl io "$UDID" screenshot "$OUTD/probe.png" </dev/null
echo "after $((SECONDS - start)) s"
sleep 5
scripts/ios-sim.sh delete "$UDID"
exit 0
