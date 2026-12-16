#!/usr/bin/env bash
# CI: make the dev image available, reusing a saved copy when there is one.
#
# usage: scripts/ci-image.sh ARCHIVE
#
# If ARCHIVE exists (restored by actions/cache, keyed on scripts/dev.sh --tag),
# load it; then let scripts/dev.sh build the image if it is still missing, and
# save it to ARCHIVE for the cache. Nothing is pushed to a registry.
set -euo pipefail

ROOT=$(cd "$(dirname "$0")/.." && pwd -P)
ARCHIVE=${1:?usage: ci-image.sh ARCHIVE}
ENGINE=${QBOOSTER_ENGINE:-docker}
IMAGE=$("$ROOT/scripts/dev.sh" --tag)

if [ -f "$ARCHIVE" ]; then
    "$ENGINE" load -i "$ARCHIVE"
fi
start=$(date +%s)
QBOOSTER_ENGINE=$ENGINE "$ROOT/scripts/dev.sh" --build
if [ ! -f "$ARCHIVE" ]; then
    echo "ci-image: built $IMAGE in $(($(date +%s) - start))s"
    mkdir -p "$(dirname "$ARCHIVE")"
    "$ENGINE" save -o "$ARCHIVE" "$IMAGE"
fi
"$ENGINE" image ls "$IMAGE"
