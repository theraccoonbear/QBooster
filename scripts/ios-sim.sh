#!/usr/bin/env bash
# An iOS Simulator device for the iOS tests (docs/adr/1073-*.md). macOS with
# Xcode only.
#
# usage: scripts/ios-sim.sh boot [NAME]   create a device NAME (default
#                                          qbooster-ios) of the newest installed
#                                          iOS runtime and an iPhone type it
#                                          supports, boot it and wait until it
#                                          has booted; prints its UDID last
#        scripts/ios-sim.sh delete UDID   shut it down and delete it
#
# A device of that name left from an earlier run is deleted first. The
# runtime, device type and Xcode go to stderr (and to the job's step summary
# on GitHub Actions).
#        scripts/ios-sim.sh boot-env [NAME] the same, then appends
#                                          QBOOSTER_IOS_DEVICE=UDID to
#                                          $GITHUB_ENV; fails when boot fails
#
# Every simctl call has a time limit. A call that exceeds it prints the command
# and the limit to stderr and the script exits with status 124.
# QBOOSTER_SIMCTL_TIMEOUT=SECONDS replaces every limit (the script test uses a
# stub xcrun on a non-macOS host; QBOOSTER_IOS_SIM_HOST=Darwin skips the host
# check for it).
set -euo pipefail

die() { echo "ios-sim: $*" >&2; exit 2; }
[ "${QBOOSTER_IOS_SIM_HOST:-$(uname -s)}" = Darwin ] || die "needs macOS with Xcode"
command -v timeout >/dev/null || die "needs timeout (coreutils)"

simctl() { # LIMIT-SECONDS ARGS...: xcrun simctl ARGS under a limit
    local limit=${QBOOSTER_SIMCTL_TIMEOUT:-$1} rc=0
    shift
    timeout "$limit" xcrun simctl "$@" </dev/null || rc=$?
    if [ "$rc" -eq 124 ]; then
        echo "ios-sim: timed out after ${limit}s: xcrun simctl $*" >&2
    fi
    return "$rc"
}
command -v jq >/dev/null || die "needs jq"

case ${1:-} in
boot)
    name=${2:-qbooster-ios}
    json=$(simctl 120 list -j runtimes available </dev/null)
    runtime=$(jq -r '[.runtimes[] | select(.platform == "iOS" and .isAvailable)] | sort_by(.version | split(".") | map(tonumber)) | last | .identifier // empty' <<<"$json")
    [ -n "$runtime" ] || die "no available iOS simulator runtime (xcrun simctl list runtimes)"
    rtname=$(jq -r --arg r "$runtime" '.runtimes[] | select(.identifier == $r) | .name + " (" + .buildversion + ")"' <<<"$json")
    dtype=$(jq -r --arg r "$runtime" '.runtimes[] | select(.identifier == $r) | [.supportedDeviceTypes[] | select(.productFamily == "iPhone")] | last | .identifier // empty' <<<"$json")
    [ -n "$dtype" ] || die "the runtime $runtime supports no iPhone device type"
    dname=$(jq -r --arg r "$runtime" --arg d "$dtype" '.runtimes[] | select(.identifier == $r) | .supportedDeviceTypes[] | select(.identifier == $d) | .name' <<<"$json")
    devs=$(simctl 120 list -j devices </dev/null)
    for old in $(jq -r --arg n "$name" '.devices[][] | select(.name == $n) | .udid' <<<"$devs"); do
        simctl 120 shutdown "$old" </dev/null >/dev/null 2>&1 || true
        simctl 120 delete "$old" </dev/null
    done
    udid=$(simctl 120 create "$name" "$dtype" "$runtime" </dev/null)
    simctl 300 boot "$udid" </dev/null
    simctl 600 bootstatus "$udid" -b </dev/null >/dev/null
    {
        echo "### iOS Simulator"
        echo
        echo '```'
        xcodebuild -version </dev/null
        echo "runtime: $rtname $runtime"
        echo "device: $dname $udid"
        echo '```'
    } | tee -a "${GITHUB_STEP_SUMMARY:-/dev/null}" >&2
    echo "$udid"
    ;;
boot-env)
    [ -n "${GITHUB_ENV:-}" ] || die "boot-env needs GITHUB_ENV"
    udid=$("$0" boot "${2:-qbooster-ios}" | tail -n 1; exit "${PIPESTATUS[0]}")
    [ -n "$udid" ] || die "boot printed no device"
    echo "QBOOSTER_IOS_DEVICE=$udid" >>"$GITHUB_ENV"
    ;;
delete)
    [ -n "${2:-}" ] || die "usage: $0 delete UDID"
    simctl 120 shutdown "$2" </dev/null >/dev/null 2>&1 || true
    simctl 120 delete "$2" </dev/null
    ;;
*) die "usage: $0 boot [NAME] | boot-env [NAME] | delete UDID" ;;
esac
