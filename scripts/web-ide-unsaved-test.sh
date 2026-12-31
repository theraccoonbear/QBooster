#!/usr/bin/env bash
# What the page of the browser IDE does with text that is not saved (tools/web-ide/unsaved.mjs,
# docs/adr/1762-*.md), with files of the device (tools/web-ide/files.mjs, docs/adr/1916-*.md), with a page of the help
# (tools/web-ide/help.mjs, docs/adr/1770-*.md) and with the IDE's own source (tools/web-ide/own.mjs, docs/adr/1929-*.md),
# and the box that all of them tell something in (tools/web-ide/panel.mjs), without a browser and without the IDE:
# scripts/web-ide-unsaved-test.mjs, scripts/web-ide-files-test.mjs, scripts/web-ide-help-test.mjs,
# scripts/web-ide-own-test.mjs and scripts/web-ide-panel-test.mjs. No network.
#
# usage: scripts/web-ide-unsaved-test.sh
#
# Without node nothing is tested, and it says so. CI has node in the jobs wasm and web-ide.
set -uo pipefail

ROOT=$(cd "$(dirname "$0")/.." && pwd -P)
cd "$ROOT" || exit 2
command -v node >/dev/null 2>&1 || { echo "web-ide-unsaved-test: skipped, no node here"; exit 0; }
failed=0
timeout 60 node scripts/web-ide-unsaved-test.mjs </dev/null || failed=1
timeout 60 node scripts/web-ide-files-test.mjs </dev/null || failed=1
timeout 60 node scripts/web-ide-help-test.mjs </dev/null || failed=1
timeout 60 node scripts/web-ide-own-test.mjs </dev/null || failed=1
timeout 60 node scripts/web-ide-panel-test.mjs </dev/null || failed=1
exit $failed
