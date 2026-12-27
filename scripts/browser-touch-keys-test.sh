#!/usr/bin/env bash
# The browser backend's on-screen keys without a browser (docs/adr/1668-*.md):
# the manifest's touch layouts against each game's own key list, the d-pad's
# directions, the key events a touch gives through keys.js, holds and
# repeats, and the layout's bands (scripts/browser-touch-keys-test.mjs).
#
# usage: scripts/browser-touch-keys-test.sh
#
# Needs node; run by make TARGET=wasm test.
set -uo pipefail

ROOT=$(cd "$(dirname "$0")/.." && pwd -P)
cd "$ROOT" || exit 2
command -v node >/dev/null 2>&1 || { echo "browser-touch-keys-test: node not found" >&2; exit 2; }
exec timeout 60 node scripts/browser-touch-keys-test.mjs </dev/null
