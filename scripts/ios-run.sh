#!/usr/bin/env bash
# Run an app installed on a booted iOS Simulator device as if it were a local
# executable (docs/adr/1073-*.md): the arguments go to the app, its console
# output to stdout, the files it leaves in its start directory (the app's
# Documents folder) to the current directory, and its exit status is this
# script's. SSS's runners use it as their game binary (SSS_BIN) through
# scripts/sss-playthrough.sh --ios.
#
# usage: QBOOSTER_IOS_DEVICE=UDID QBOOSTER_IOS_BUNDLE_ID=ID scripts/ios-run.sh [ARG ...]
#
# The Documents folder is emptied before the launch, so a run sees only what
# it brings; afterwards its files are copied into the current directory
# (existing files of the same name are replaced). The variables of this
# environment named QBRT_* and SSS_* go to the app (simctl passes on
# SIMCTL_CHILD_NAME as NAME). A relative path among them or among the
# arguments resolves against the start directory, as on the desktop against
# the launch folder; the app can read the host's files by absolute path, but
# not /tmp, which is the device's own.
#
# The simctl launch's own status is not the app's (0 for an app that exits
# with 3), so the app's status is taken from the simulator's log: the wait
# status RunningBoard records for the process; a signal gives 128 + its
# number, and a run with no such record, or a launch that fails or times
# out, gives 125.
#
# Environment: QBOOSTER_IOS_DEVICE, QBOOSTER_IOS_BUNDLE_ID (required),
# QBOOSTER_IOS_TIMEOUT (seconds, default 1200).
set -uo pipefail

die() { echo "ios-run: $*" >&2; exit 2; }
DEV=${QBOOSTER_IOS_DEVICE:-}
BID=${QBOOSTER_IOS_BUNDLE_ID:-}
[ -n "$DEV" ] && [ -n "$BID" ] || die "QBOOSTER_IOS_DEVICE and QBOOSTER_IOS_BUNDLE_ID must be set"
pidfile=$(mktemp)
errfile=$(mktemp)
trap 'rm -f "$pidfile" "$errfile"' EXIT
# just after an install simctl may not name the container yet
data=
for _ in 1 2 3 4 5 6 7 8 9 10; do
    data=$(timeout 60 xcrun simctl get_app_container "$DEV" "$BID" data </dev/null 2>"$errfile") && break
    data=
    sleep 3
done
[ -n "$data" ] || { cat "$errfile" >&2; die "no data container of $BID on $DEV"; }
docs=$data/Documents
mkdir -p "$docs"
find "$docs" -mindepth 1 -delete

while IFS='=' read -r var _; do
    case $var in QBRT_* | SSS_*) export "SIMCTL_CHILD_$var=${!var}" ;; esac
done < <(env)

# simctl writes "ID: PID" once the app runs; the app's own lines end in CR (a pty)
timeout "${QBOOSTER_IOS_TIMEOUT:-1200}" xcrun simctl launch --console-pty --terminate-running-process "$DEV" "$BID" "$@" </dev/null |
    tr -d '\r' | while IFS= read -r line || [ -n "$line" ]; do
        if [[ $line =~ ^$BID:\ ([0-9]+)$ ]]; then
            echo "${BASH_REMATCH[1]}" >"$pidfile"
        else
            printf '%s\n' "$line"
        fi
    done
launch=${PIPESTATUS[0]}
cp -R "$docs/." . 2>/dev/null || true
[ "$launch" = 0 ] || { echo "ios-run: simctl launch ended with status $launch" >&2; exit 125; }
pid=$(cat "$pidfile")
[ -n "$pid" ] || { echo "ios-run: simctl named no process for $BID" >&2; exit 125; }

# RunningBoard logs "[app<ID(...)>:PID] termination reported by launchd (A, B, W)",
# W the process's wait status; the log can lag the exit by a moment.
for _ in 1 2 3 4 5 6 7 8 9 10; do
    w=$(timeout 60 xcrun simctl spawn "$DEV" log show --last 30m --style compact \
        --predicate "process == \"runningboardd\" AND eventMessage CONTAINS \":$pid] termination reported by launchd\"" \
        </dev/null 2>/dev/null | sed -n 's/.*termination reported by launchd ([0-9-]*, [0-9-]*, \([0-9]*\)).*/\1/p' | tail -n 1)
    [ -z "$w" ] || break
    sleep 1
done
[ -n "$w" ] || { echo "ios-run: no exit of $BID (process $pid) in the simulator's log" >&2; exit 125; }
if [ $((w & 127)) = 0 ]; then
    exit $(((w >> 8) & 255))
fi
echo "ios-run: $BID (process $pid) ended by signal $((w & 127))" >&2
exit $((128 + (w & 127)))
