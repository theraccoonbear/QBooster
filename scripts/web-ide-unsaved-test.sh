#!/usr/bin/env bash
# What the page of the browser IDE does with text that is not saved (tools/web-ide/unsaved.mjs,
# docs/adr/1762-*.md), without a browser and without the IDE: scripts/web-ide-unsaved-test.mjs.
#
# usage: scripts/web-ide-unsaved-test.sh
#
# Without node nothing is tested, and it says so. CI has node in the jobs wasm and web-ide.
set -uo pipefail

ROOT=$(cd "$(dirname "$0")/.." && pwd -P)
cd "$ROOT" || exit 2
command -v node >/dev/null 2>&1 || { echo "web-ide-unsaved-test: skipped, no node here"; exit 0; }
exec timeout 60 node scripts/web-ide-unsaved-test.mjs </dev/null
