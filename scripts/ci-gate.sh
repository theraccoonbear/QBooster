#!/usr/bin/env bash
# The "All checks pass" gate of .github/workflows/ci.yml: every needed job must
# have succeeded. Same rule as Super-Spaceguy-Shooter's .github/scripts/ci_gate.sh,
# with one exception: a job named in --filtered may be skipped when its change
# filter said it need not run (the ios job, scripts/ci-ios-paths.sh,
# docs/adr/1307-*.md addendum).
#
# Usage: scripts/ci-gate.sh [--filtered <job>=<run>] ... <job>=<result> ...
#   <result>  the job's needs.<job>.result (success, failure, cancelled, skipped)
#   <run>     the filter's decision for <job>: true (it must run) or false (it
#             need not); anything else, an empty value included, is an error
# A job passes when its result is success, or when it is skipped and its filter
# said false. Every other result fails, skipped included.
# Example: scripts/ci-gate.sh --filtered ios=false changes=success ios=skipped
# Prints one line per job and exits 1 unless every job passes, 2 on bad usage.
set -euo pipefail

usage() { echo "usage: scripts/ci-gate.sh [--filtered <job>=true|false] ... <job>=<result> ..." >&2; exit 2; }

declare -A filtered=()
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
    else
        printf 'FAIL %-22s %s\n' "$job" "$result"
        fail=1
    fi
done
for job in "${!filtered[@]}"; do
    case $seen in *" $job "*) ;; *) echo "ci-gate: --filtered names $job, which has no result" >&2; exit 2 ;; esac
done
[ "$fail" -eq 0 ] || exit 1
echo "All checks passed."
