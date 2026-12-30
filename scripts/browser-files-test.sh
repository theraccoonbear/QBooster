#!/usr/bin/env bash
# What a page stores of its kept files while other tabs have the same ones (docs/adr/1067-*.md, #900): the
# write-back of runtime/backends/browser/browser.js in single cases, and in random orders of events in one to three
# tabs, whose rules are checked at each change of the store (scripts/browser-files-test.mjs).
#
# usage: scripts/browser-files-test.sh
#
# Needs node; run by make TARGET=wasm test.
set -uo pipefail

ROOT=$(cd "$(dirname "$0")/.." && pwd -P)
cd "$ROOT" || exit 2
command -v node >/dev/null 2>&1 || { echo "browser-files-test: node not found" >&2; exit 2; }
exec timeout 120 node scripts/browser-files-test.mjs </dev/null
