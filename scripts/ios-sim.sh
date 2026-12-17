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
set -euo pipefail

die() { echo "ios-sim: $*" >&2; exit 2; }
[ "$(uname -s)" = Darwin ] || die "needs macOS with Xcode"
command -v jq >/dev/null || die "needs jq"

case ${1:-} in
boot)
    name=${2:-qbooster-ios}
    json=$(timeout 120 xcrun simctl list -j runtimes available </dev/null)
    runtime=$(jq -r '[.runtimes[] | select(.platform == "iOS" and .isAvailable)] | sort_by(.version | split(".") | map(tonumber)) | last | .identifier // empty' <<<"$json")
    [ -n "$runtime" ] || die "no available iOS simulator runtime (xcrun simctl list runtimes)"
    rtname=$(jq -r --arg r "$runtime" '.runtimes[] | select(.identifier == $r) | .name + " (" + .buildversion + ")"' <<<"$json")
    dtype=$(jq -r --arg r "$runtime" '.runtimes[] | select(.identifier == $r) | [.supportedDeviceTypes[] | select(.productFamily == "iPhone")] | last | .identifier // empty' <<<"$json")
    [ -n "$dtype" ] || die "the runtime $runtime supports no iPhone device type"
    dname=$(jq -r --arg r "$runtime" --arg d "$dtype" '.runtimes[] | select(.identifier == $r) | .supportedDeviceTypes[] | select(.identifier == $d) | .name' <<<"$json")
    devs=$(timeout 120 xcrun simctl list -j devices </dev/null)
    for old in $(jq -r --arg n "$name" '.devices[][] | select(.name == $n) | .udid' <<<"$devs"); do
        timeout 120 xcrun simctl shutdown "$old" </dev/null >/dev/null 2>&1 || true
        timeout 120 xcrun simctl delete "$old" </dev/null
    done
    udid=$(timeout 120 xcrun simctl create "$name" "$dtype" "$runtime" </dev/null)
    timeout 300 xcrun simctl boot "$udid" </dev/null
    timeout 600 xcrun simctl bootstatus "$udid" -b </dev/null >/dev/null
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
delete)
    [ -n "${2:-}" ] || die "usage: $0 delete UDID"
    timeout 120 xcrun simctl shutdown "$2" </dev/null >/dev/null 2>&1 || true
    timeout 120 xcrun simctl delete "$2" </dev/null
    ;;
*) die "usage: $0 boot [NAME] | delete UDID" ;;
esac
