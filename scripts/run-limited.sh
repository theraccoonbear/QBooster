#!/usr/bin/env bash
# Runs a command under a wall-clock limit, like timeout(1), and records where it was when the limit
# struck.
#
# usage: scripts/run-limited.sh SECONDS DIAG_FILE -- COMMAND [ARG...]
#
# stdin, stdout and stderr are the command's. When the command is still running after SECONDS, the
# diagnostics go to DIAG_FILE and the command and its descendants are killed; the exit status is 124.
# Otherwise it is the command's status and DIAG_FILE is not written. The diagnostics are:
#   - the wall clock and the monotonic clock (/proc/uptime) at the start and at the kill, and the
#     difference of their elapsed times, so that a clock step on the runner shows (Linux);
#   - for every process of the command's tree and every thread: its name, state, wchan and syscall
#     (/proc, Linux);
#   - the thread stacks, from eu-stack, else gdb, when either is installed (the dev container has
#     eu-stack) and ptrace is allowed; /proc/PID/task/TID/stack is read as well, which needs root;
#   - on a host without /proc, the process list.
# Used by scripts/conformance.sh, which prints the first lines of DIAG_FILE with the failure.
set -u
if [ $# -lt 4 ] || [ "$3" != -- ]; then
    echo "usage: $0 SECONDS DIAG_FILE -- COMMAND [ARG...]" >&2
    exit 2
fi
limit=$1
diag=$2
shift 3

clocks() { # LABEL
    local up=n/a
    [ -r /proc/uptime ] && up=$(cut -d' ' -f1 /proc/uptime)
    echo "clock $1: wall $(date +%s) ($(date -u +%H:%M:%S)), uptime $up s"
}

descendants() { # PID: its descendants, children first
    local c
    for c in $(pgrep -P "$1" 2>/dev/null); do
        descendants "$c"
        echo "$c"
    done
}

dump_process() { # PID
    local p=$1 t
    echo "process $p $(cat "/proc/$p/comm" 2>/dev/null) ($(tr '\0' ' ' <"/proc/$p/cmdline" 2>/dev/null | cut -c 1-120))"
    for t in /proc/"$p"/task/*; do
        [ -d "$t" ] || continue
        echo "  thread ${t##*/} $(cat "$t/comm" 2>/dev/null): state $(sed -n 's/^State:[[:space:]]*//p' "$t/status" 2>/dev/null)," \
            "wchan $(cat "$t/wchan" 2>/dev/null), syscall $(cat "$t/syscall" 2>/dev/null)"
        head -n 12 "$t/stack" 2>/dev/null | sed 's/^/    kernel /'
    done
    local tool=none out
    if command -v eu-stack >/dev/null 2>&1; then
        tool=eu-stack
        out=$(timeout 20 eu-stack -p "$p" 2>&1 </dev/null | head -n 40)
    elif command -v gdb >/dev/null 2>&1; then
        tool=gdb
        out=$(timeout 30 gdb -batch -p "$p" -ex "thread apply all bt" 2>&1 </dev/null | grep -E '^(Thread|#)' | head -n 40)
    fi
    if [ "$tool" = none ]; then
        echo "  (neither eu-stack nor gdb is installed: no user-space stacks)"
    elif [ -z "$out" ]; then
        echo "  ($tool printed no stack, perhaps ptrace is not allowed)"
    else
        echo "$out"
    fi
}

report() { # PID
    local p
    clocks kill
    if [ -d /proc/self ]; then
        for p in $(descendants "$1") "$1"; do
            dump_process "$p"
        done
    else
        ps -ax -o pid,ppid,stat,command 2>&1 | head -n 40
    fi
}

kill_tree() { # PID
    local p
    for p in $(descendants "$1") "$1"; do
        kill -KILL "$p" 2>/dev/null
    done
}

rm -f "$diag"
start_wall=$(date +%s)
start_up=
[ -r /proc/uptime ] && start_up=$(cut -d' ' -f1 /proc/uptime)

"$@" <&0 &
pid=$!

(
    sleep "$limit"
    if kill -0 "$pid" 2>/dev/null; then
        {
            echo "limit ${limit}s reached by pid $pid: $*" | cut -c 1-200
            echo "clock start: wall $start_wall, uptime ${start_up:-n/a} s"
            report "$pid"
            if [ -n "$start_up" ]; then
                end_wall=$(date +%s)
                end_up=$(cut -d' ' -f1 /proc/uptime)
                echo "elapsed: wall $((end_wall - start_wall)) s, uptime $(awk -v a="$start_up" -v b="$end_up" 'BEGIN { printf "%.1f", b - a }') s"
            fi
        } >"$diag" 2>&1
        kill_tree "$pid"
    fi
) >/dev/null 2>&1 </dev/null &
watcher=$!

trap 'kill_tree "$pid"; kill "$watcher" 2>/dev/null; exit 143' TERM INT HUP

{ wait "$pid"; } 2>/dev/null
status=$?
pkill -P "$watcher" 2>/dev/null
kill "$watcher" 2>/dev/null
wait "$watcher" 2>/dev/null
[ -s "$diag" ] && exit 124
exit "$status"
