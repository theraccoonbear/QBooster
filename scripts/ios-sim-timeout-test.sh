#!/usr/bin/env bash
# Tests of the time limits in scripts/ios-sim.sh with a stub xcrun on PATH that
# sleeps past a one-second limit: a timed-out simctl call names the command on
# stderr and fails with status 124, boot-env fails with it and leaves
# $GITHUB_ENV unwritten, and a stub that answers lets boot-env write the device.
# Runs on any host; no Xcode and no network are used.
set -uo pipefail

ROOT=$(cd "$(dirname "$0")/.." && pwd -P)
SIM=$ROOT/scripts/ios-sim.sh
T=$(mktemp -d)
trap 'rm -rf "$T"' EXIT
fail=0
if ! command -v jq >/dev/null; then
    echo "skip ios-sim timeout tests: jq is not installed"
    exit 0
fi
check() { # NAME CONDITION-EXIT-STATUS
    if [ "$2" -eq 0 ]; then echo "ok   $1"; else echo "FAIL $1"; fail=$((fail + 1)); fi
}

mkdir "$T/slow" "$T/fast"
cat >"$T/slow/xcrun" <<'EOF'
#!/bin/sh
exec sleep 30
EOF
cat >"$T/fast/xcrun" <<'EOF'
#!/bin/sh
case $2 in
list)
    case $4 in
    runtimes) echo '{"runtimes":[{"identifier":"rt.iOS-1","platform":"iOS","isAvailable":true,"version":"1.0","name":"iOS 1.0","buildversion":"1A","supportedDeviceTypes":[{"identifier":"dt.iPhone","productFamily":"iPhone","name":"iPhone"}]}]}' ;;
    *) echo '{"devices":{}}' ;;
    esac ;;
create) echo FAKE-UDID ;;
esac
EOF
cat >"$T/fast/xcodebuild" <<'EOF'
#!/bin/sh
echo Xcode stub
EOF
chmod +x "$T/slow/xcrun" "$T/fast/xcrun" "$T/fast/xcodebuild"

export QBOOSTER_IOS_SIM_HOST=Darwin QBOOSTER_SIMCTL_TIMEOUT=1

PATH=$T/slow:$PATH timeout 60 "$SIM" boot </dev/null >"$T/out" 2>"$T/err"
[ $? -eq 124 ]; check "boot: a timed-out call exits with status 124" $?
grep -q "ios-sim: timed out after 1s: xcrun simctl list -j runtimes available" "$T/err"
check "boot: the timed-out command is named on stderr" $?

: >"$T/env"
GITHUB_ENV=$T/env PATH=$T/slow:$PATH timeout 60 "$SIM" boot-env </dev/null >"$T/out" 2>"$T/err"
[ $? -eq 124 ]; check "boot-env: a timed-out boot fails with status 124" $?
grep -q "timed out after 1s" "$T/err"; check "boot-env: the timeout is reported" $?
[ ! -s "$T/env" ]; check "boot-env: a failed boot writes nothing to GITHUB_ENV" $?

GITHUB_ENV=$T/env PATH=$T/fast:$PATH timeout 60 "$SIM" boot-env </dev/null >"$T/out" 2>"$T/err"
[ $? -eq 0 ]; check "boot-env: a working boot succeeds" $?
[ "$(cat "$T/env")" = "QBOOSTER_IOS_DEVICE=FAKE-UDID" ]; check "boot-env: the device goes to GITHUB_ENV" $?

env -u GITHUB_ENV PATH=$T/fast:$PATH timeout 60 "$SIM" boot-env </dev/null >"$T/out" 2>&1
[ $? -eq 2 ]; check "boot-env: without GITHUB_ENV is an error" $?

[ "$fail" -eq 0 ]
