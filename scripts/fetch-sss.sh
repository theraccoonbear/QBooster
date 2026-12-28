#!/usr/bin/env bash
# Clone Super-Spaceguy-Shooter (the read-only oracle for milestone M2) into
# build/sss at the commit pinned in sss.ref. Idempotent.
#
# Environment:
#   SSS_DIR   use this existing checkout instead (warns if it is not at the
#             pinned commit or has local changes; never modified)
#   SSS_COMMIT  this commit instead of the pinned one: the published page only
#             (scripts/sss-publish.sh, docs/adr/1773-*.md); no test uses it
#   SSS_URL   repository URL (default https://github.com/theraccoonbear/Super-Spaceguy-Shooter)
#   SSS_TOKEN optional GitHub token for the fetch (CI passes the job's token,
#             .github/actions/sss); sent as an http.extraheader for
#             github.com through GIT_CONFIG_* variables, never in a URL or
#             on a command line. Unset: an anonymous fetch.
#
# A fetch that fails with HTTP 403, 429 or 5xx, a network error or a timeout
# is retried after 10, 30 and 60 s; any other failure stops at once.
#
# Prints the checkout directory on its last stdout line.
set -euo pipefail

ROOT=$(cd "$(dirname "$0")/.." && pwd -P)
SSS_URL=${SSS_URL:-https://github.com/theraccoonbear/Super-Spaceguy-Shooter}
SHA=${SSS_COMMIT:-$(grep -v '^#' "$ROOT/sss.ref" | tr -d '[:space:]')}
case "$SHA" in
    [0-9a-f]*) [ "${#SHA}" -eq 40 ] || { echo "fetch-sss: ${SSS_COMMIT:+SSS_COMMIT or }sss.ref must hold a 40-digit commit SHA" >&2; exit 2; } ;;
    *) echo "fetch-sss: ${SSS_COMMIT:+SSS_COMMIT or }sss.ref must hold a 40-digit commit SHA" >&2; exit 2 ;;
esac

if [ -n "${SSS_DIR:-}" ]; then
    head=$(git -C "$SSS_DIR" rev-parse HEAD 2>/dev/null || echo unknown)
    [ "$head" = "$SHA" ] || echo "fetch-sss: warning: $SSS_DIR is at $head, pinned is $SHA" >&2
    if [ -n "$(git -C "$SSS_DIR" status --porcelain 2>/dev/null)" ]; then
        echo "fetch-sss: warning: $SSS_DIR has local changes" >&2
    fi
    echo "$SSS_DIR"
    exit 0
fi

DIR="$ROOT/build/sss"
if [ ! -d "$DIR/.git" ]; then
    mkdir -p "$DIR"
    git -C "$DIR" init -q
    git -C "$DIR" remote add origin "$SSS_URL"
fi
fetch_once() (
    if [ -n "${SSS_TOKEN:-}" ]; then
        export GIT_CONFIG_COUNT=1 GIT_CONFIG_KEY_0=http.https://github.com/.extraheader
        GIT_CONFIG_VALUE_0="AUTHORIZATION: basic $(printf 'x-access-token:%s' "$SSS_TOKEN" | base64 | tr -d '\n')"
        export GIT_CONFIG_VALUE_0
    fi
    timeout 300 git -C "$DIR" fetch -q --depth 1 origin "$SHA" </dev/null
)

if [ "$(git -C "$DIR" rev-parse HEAD 2>/dev/null || true)" != "$SHA" ]; then
    err=$(mktemp)
    trap 'rm -f "$err"' EXIT
    for delay in 10 30 60 none; do
        status=0
        fetch_once 2>"$err" || status=$?
        [ "$status" -eq 0 ] && break
        cat "$err" >&2
        if [ "$delay" = none ] || { [ "$status" -ne 124 ] &&
            ! grep -qE 'returned error: (403|429|5[0-9][0-9])|Could not resolve host|Failed to connect|timed out|RPC failed|early EOF|Connection reset' "$err"; }; then
            exit "$status"
        fi
        echo "fetch-sss: fetch failed (exit $status); retrying in ${delay}s" >&2
        sleep "$delay"
    done
    git -C "$DIR" checkout -q --force --detach "$SHA"
fi
[ "$(git -C "$DIR" rev-parse HEAD)" = "$SHA" ] || { echo "fetch-sss: checkout is not at $SHA" >&2; exit 1; }
echo "$DIR"
