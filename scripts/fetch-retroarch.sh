#!/usr/bin/env bash
# Fetch RetroArch into build/retroarch at the commit pinned in
# tools/switch/retroarch.ref (docs/adr/1382-*.md). Idempotent: a checkout
# already at the commit is left as it is.
#
# Environment:
#   RETROARCH_URL  repository URL (default https://github.com/libretro/RetroArch)
#
# A fetch that fails with HTTP 403, 429 or 5xx, a network error or a timeout
# is retried after 10, 30 and 60 s; any other failure stops at once.
#
# Prints the checkout directory on its last stdout line.
set -euo pipefail

ROOT=$(cd "$(dirname "$0")/.." && pwd -P)
URL=${RETROARCH_URL:-https://github.com/libretro/RetroArch}
SHA=$(grep -v '^#' "$ROOT/tools/switch/retroarch.ref" | tr -d '[:space:]')
case "$SHA" in
    [0-9a-f]*) [ "${#SHA}" -eq 40 ] || { echo "fetch-retroarch: retroarch.ref must hold a 40-digit commit SHA" >&2; exit 2; } ;;
    *) echo "fetch-retroarch: retroarch.ref must hold a 40-digit commit SHA" >&2; exit 2 ;;
esac

DIR="$ROOT/build/retroarch"
if [ ! -d "$DIR/.git" ]; then
    mkdir -p "$DIR"
    git -C "$DIR" init -q
    git -C "$DIR" remote add origin "$URL"
fi

if [ "$(git -C "$DIR" rev-parse HEAD 2>/dev/null || true)" != "$SHA" ]; then
    err=$(mktemp)
    trap 'rm -f "$err"' EXIT
    for delay in 10 30 60 none; do
        status=0
        timeout 600 git -C "$DIR" fetch -q --depth 1 origin "$SHA" </dev/null 2>"$err" || status=$?
        [ "$status" -eq 0 ] && break
        cat "$err" >&2
        if [ "$delay" = none ] || { [ "$status" -ne 124 ] &&
            ! grep -qE 'returned error: (403|429|5[0-9][0-9])|Could not resolve host|Failed to connect|timed out|RPC failed|early EOF|Connection reset' "$err"; }; then
            exit "$status"
        fi
        echo "fetch-retroarch: fetch failed (exit $status); retrying in ${delay}s" >&2
        sleep "$delay"
    done
    git -C "$DIR" checkout -q --force --detach "$SHA"
fi
[ "$(git -C "$DIR" rev-parse HEAD)" = "$SHA" ] || { echo "fetch-retroarch: checkout is not at $SHA" >&2; exit 1; }
echo "$DIR"
