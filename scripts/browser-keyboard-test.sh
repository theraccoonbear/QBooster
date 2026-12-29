#!/usr/bin/env bash
# The browser backend's phone keyboard without a browser (docs/adr/1779-*.md):
# what the edits and key events of a phone's keyboard, as recorded on real ones,
# give the program, the bar's modifiers, the layout, and which controls a page
# gets (scripts/browser-keyboard-test.mjs).
#
# usage: scripts/browser-keyboard-test.sh
#
# Needs node; run by make TARGET=wasm test.
set -uo pipefail

ROOT=$(cd "$(dirname "$0")/.." && pwd -P)
cd "$ROOT" || exit 2
command -v node >/dev/null 2>&1 || { echo "browser-keyboard-test: node not found" >&2; exit 2; }
exec timeout 60 node scripts/browser-keyboard-test.mjs </dev/null
