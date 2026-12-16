#!/usr/bin/env bash
# Clone Super-Spaceguy-Shooter (the read-only oracle for milestone M2) into
# build/sss at the commit pinned in sss.ref. Idempotent.
#
# Environment:
#   SSS_DIR   use this existing checkout instead (warns if it is not at the
#             pinned commit or has local changes; never modified)
#   SSS_URL   repository URL (default https://github.com/theraccoonbear/Super-Spaceguy-Shooter)
#
# Prints the checkout directory on its last stdout line.
set -euo pipefail

ROOT=$(cd "$(dirname "$0")/.." && pwd -P)
SSS_URL=${SSS_URL:-https://github.com/theraccoonbear/Super-Spaceguy-Shooter}
SHA=$(grep -v '^#' "$ROOT/sss.ref" | tr -d '[:space:]')
case "$SHA" in
    [0-9a-f]*) [ "${#SHA}" -eq 40 ] || { echo "fetch-sss: sss.ref must hold a 40-digit commit SHA" >&2; exit 2; } ;;
    *) echo "fetch-sss: sss.ref must hold a 40-digit commit SHA" >&2; exit 2 ;;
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
if [ "$(git -C "$DIR" rev-parse HEAD 2>/dev/null || true)" != "$SHA" ]; then
    timeout 300 git -C "$DIR" fetch -q --depth 1 origin "$SHA" </dev/null
    git -C "$DIR" checkout -q --force --detach "$SHA"
fi
[ "$(git -C "$DIR" rev-parse HEAD)" = "$SHA" ] || { echo "fetch-sss: checkout is not at $SHA" >&2; exit 1; }
echo "$DIR"
