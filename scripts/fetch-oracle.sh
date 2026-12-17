#!/usr/bin/env bash
# Clone the oracle programs listed in oracle-programs.ref (ADR-1345) into
# build/oracle/NAME, each at its pinned commit. Idempotent.
#
# usage: scripts/fetch-oracle.sh [NAME...]     (default: every listed program)
#
# Environment:
#   ORACLE_TOKEN optional GitHub token for the fetch (CI passes the job's
#                token, .github/actions/oracle-programs); sent as an
#                http.extraheader for github.com through GIT_CONFIG_*
#                variables, never in a URL or on a command line. Unset: an
#                anonymous fetch.
#
# A fetch that fails with HTTP 403, 429 or 5xx, a network error or a timeout
# is retried after 10, 30 and 60 s; any other failure stops at once (the same
# rule as scripts/fetch-sss.sh). A checkout whose HEAD is not the pinned
# commit after the fetch, or that has local changes, is an error: the oracle
# programs are read-only.
#
# Prints "NAME DIR" for each program on stdout.
set -euo pipefail

ROOT=$(cd "$(dirname "$0")/.." && pwd -P)
REF="$ROOT/oracle-programs.ref"

die() { echo "fetch-oracle: $*" >&2; exit 2; }

# NAME SHA URL per line
LIST=$(grep -v -e '^#' -e '^[[:space:]]*$' "$REF")
[ $# -gt 0 ] || set -- $(printf '%s\n' "$LIST" | awk '{ print $1 }')

fetch_once() ( # DIR SHA
    if [ -n "${ORACLE_TOKEN:-}" ]; then
        export GIT_CONFIG_COUNT=1 GIT_CONFIG_KEY_0=http.https://github.com/.extraheader
        GIT_CONFIG_VALUE_0="AUTHORIZATION: basic $(printf 'x-access-token:%s' "$ORACLE_TOKEN" | base64 | tr -d '\n')"
        export GIT_CONFIG_VALUE_0
    fi
    timeout 300 git -C "$1" fetch -q --depth 1 origin "$2" </dev/null
)

for name in "$@"; do
    line=$(printf '%s\n' "$LIST" | awk -v n="$name" '$1 == n')
    [ -n "$line" ] || die "$name is not listed in oracle-programs.ref"
    read -r _ sha url <<<"$line"
    [[ "$sha" =~ ^[0-9a-f]{40}$ ]] || die "$name: the pin must be a 40-digit commit SHA"
    [ -n "$url" ] || die "$name: no URL"
    dir="$ROOT/build/oracle/$name"
    if [ ! -d "$dir/.git" ]; then
        mkdir -p "$dir"
        git -C "$dir" init -q
        git -C "$dir" remote add origin "$url"
    fi
    if [ "$(git -C "$dir" rev-parse HEAD 2>/dev/null || true)" != "$sha" ]; then
        err=$(mktemp)
        for delay in 10 30 60 none; do
            status=0
            fetch_once "$dir" "$sha" 2>"$err" || status=$?
            [ "$status" -eq 0 ] && break
            cat "$err" >&2
            if [ "$delay" = none ] || { [ "$status" -ne 124 ] &&
                ! grep -qE 'returned error: (403|429|5[0-9][0-9])|Could not resolve host|Failed to connect|timed out|RPC failed|early EOF|Connection reset' "$err"; }; then
                rm -f "$err"
                exit "$status"
            fi
            echo "fetch-oracle: $name: fetch failed (exit $status); retrying in ${delay}s" >&2
            sleep "$delay"
        done
        rm -f "$err"
        git -C "$dir" checkout -q --force --detach "$sha"
    fi
    [ "$(git -C "$dir" rev-parse HEAD)" = "$sha" ] || die "$name: checkout is not at $sha"
    [ -z "$(git -C "$dir" status --porcelain --untracked-files=all)" ] || die "$name: $dir has local changes"
    echo "$name $dir"
done
