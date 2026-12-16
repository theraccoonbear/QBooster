#!/usr/bin/env bash
# The "All checks pass" gate of .github/workflows/ci.yml: every needed job must
# have succeeded. Same rule as Super-Spaceguy-Shooter's .github/scripts/ci_gate.sh;
# QBooster has no change filter, so every job is always wanted.
#
# Usage: scripts/ci-gate.sh <job>=<result> ...
#   <result>  the job's needs.<job>.result (success, failure, cancelled, skipped)
# Example: scripts/ci-gate.sh build-test=success portability=failure
# Prints one line per job and exits 1 unless every result is success.
set -euo pipefail

[ $# -gt 0 ] || { echo "usage: scripts/ci-gate.sh <job>=<result> ..." >&2; exit 2; }
fail=0
for arg in "$@"; do
    job=${arg%%=*}
    result=${arg#*=}
    if [ "$result" = success ]; then
        printf 'ok   %-22s %s\n' "$job" "$result"
    else
        printf 'FAIL %-22s %s\n' "$job" "$result"
        fail=1
    fi
done
[ "$fail" -eq 0 ] || exit 1
echo "All checks passed."
