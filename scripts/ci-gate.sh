#!/usr/bin/env bash
# The "All checks pass" gate of .github/workflows/ci.yml: every needed job must
# have succeeded. Same rule as Super-Spaceguy-Shooter's .github/scripts/ci_gate.sh,
# with two exceptions: a job named in --filtered may be skipped when its change
# filter said it need not run (the ios job, scripts/ci-ios-paths.sh,
# docs/adr/1307-*.md addendum), and one named in --reused, whose success in an
# earlier run with the same files is confirmed (scripts/ci-reuse.sh,
# docs/adr/1802-*.md) or which a short run leaves out (scripts/ci-short.sh).
#
# Usage: scripts/ci-gate.sh [--filtered <job>=<run>] ... [--reused <list>] [--mode <mode>] <job>=<result> ...
#   <result>  the job's needs.<job>.result (success, failure, cancelled, skipped)
#   <run>     the filter's decision for <job>: true (it must run) or false (it
#             need not); anything else, an empty value included, is an error
#   <list>    a JSON list of job names, as in ["build-test","web"] or []; anything
#             else is an error
#   <mode>    of the run (the job changes): full, reuse, site or short; anything else, an empty value
#             included, is an error. short: <list> has the jobs that a short run leaves out
# A job passes when its result is success, or when it is skipped and its filter
# said false or the list has it. Every other result fails, skipped included.
# Example: scripts/ci-gate.sh --filtered ios=false changes=success ios=skipped
# Prints one line per job and exits 1 unless every job passes, 2 on bad usage.
set -euo pipefail

usage() { echo "usage: scripts/ci-gate.sh [--filtered <job>=true|false] ... [--reused <list>] [--mode <mode>] <job>=<result> ..." >&2; exit 2; }

declare -A filtered=()
reused=" "
while [ $# -gt 0 ] && [ "$1" = --filtered ]; do
    [ $# -ge 2 ] || usage
    job=${2%%=*}
    run=${2#*=}
    [ -n "$job" ] && [ "$job" != "$2" ] || usage
    case $run in
    true | false) filtered[$job]=$run ;;
    *) echo "ci-gate: the filter for $job gave '$run', not true or false" >&2; exit 2 ;;
    esac
    shift 2
done
if [ "${1:-}" = --reused ]; then
    [ $# -ge 2 ] || usage
    [[ $2 =~ ^\[(\"[a-z0-9-]+\"(,\"[a-z0-9-]+\")*)?\]$ ]] || { echo "ci-gate: '$2' is no list of reused jobs" >&2; exit 2; }
    reused=" $(tr -d '[]"' <<<"$2" | tr ',' ' ') "
    shift 2
fi
why='passed in an earlier run with the same files' end='All checks passed.'
if [ "${1:-}" = --mode ]; then
    [ $# -ge 2 ] || usage
    case $2 in
    full | reuse | site) ;;
    short) why='left out by the short run' end='The short run passed. It is no pass for a merge.' ;;
    *) echo "ci-gate: '$2' is no mode of a run" >&2; exit 2 ;;
    esac
    shift 2
fi
[ $# -gt 0 ] || usage
fail=0
seen=" "
for arg in "$@"; do
    job=${arg%%=*}
    result=${arg#*=}
    seen="$seen$job "
    if [ "$result" = success ]; then
        printf 'ok   %-22s %s\n' "$job" "$result"
    elif [ "$result" = skipped ] && [ "${filtered[$job]:-}" = false ]; then
        printf 'ok   %-22s %s (no path its filter watches changed)\n' "$job" "$result"
    elif [ "$result" = skipped ] && [[ $reused = *" $job "* ]]; then
        printf 'ok   %-22s %s (%s)\n' "$job" "$result" "$why"
    else
        printf 'FAIL %-22s %s\n' "$job" "$result"
        fail=1
    fi
done
for job in "${!filtered[@]}"; do
    case $seen in *" $job "*) ;; *) echo "ci-gate: --filtered names $job, which has no result" >&2; exit 2 ;; esac
done
[ "$fail" -eq 0 ] || exit 1
echo "$end"
