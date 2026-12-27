#!/usr/bin/env bash
# Run a command, print "LABEL: N s" when it ends (pass or fail) and keep its exit status.
#
#   scripts/timed.sh [--total] LABEL COMMAND [ARGS...]
#
# --total marks the outermost call of a suite. Its line lists the phases that
# nested calls (without --total) reported meanwhile, and ends with the 1-minute
# load average and the swap in use, read from /proc (left out where it has none):
#   make test: 178 s (scripts 68 s, cases 68 s, split 43 s), load 3.21, swap 0 MB
# A nested call prints its own "LABEL: N s" line as soon as its phase ends.
# Reports quote these lines for any timing claim about a suite.
set -uo pipefail

total=0
if [ "${1:-}" = "--total" ]; then
    total=1
    shift
fi
if [ $# -lt 2 ]; then
    echo "usage: timed.sh [--total] LABEL COMMAND [ARGS...]" >&2
    exit 2
fi
label=$1
shift

phases=${QBOOSTER_TIMED_PHASES:-}
if [ "$total" -eq 1 ]; then
    phases=$(mktemp)
    trap 'rm -f "$phases"' EXIT
    export QBOOSTER_TIMED_PHASES=$phases
fi

start=$SECONDS
"$@"
status=$?
secs=$((SECONDS - start))

line="$label: $secs s"
if [ "$total" -eq 1 ]; then
    list=$(awk '{ printf "%s%s %s s", (NR > 1 ? ", " : ""), $1, $2 }' "$phases")
    [ -z "$list" ] || line="$line ($list)"
    if [ -r /proc/loadavg ]; then
        read -r load _ </proc/loadavg
        line="$line, load $load"
    fi
    if [ -r /proc/meminfo ]; then
        swap=$(awk '/^SwapTotal:/ { t = $2 } /^SwapFree:/ { f = $2 } END { printf "%d", (t - f) / 1024 }' /proc/meminfo)
        line="$line, swap $swap MB"
    fi
elif [ -n "$phases" ]; then
    echo "$label $secs" >>"$phases"
fi
echo "$line"
exit "$status"
