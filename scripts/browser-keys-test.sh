#!/usr/bin/env bash
# The browser backend's keyboard against qb64pe (docs/adr/1066-*.md): every
# conformance case whose input script presses keys, run with each key turned
# into the KeyboardEvent a browser gives for it and through
# runtime/backends/browser/keys.js (scripts/browser-keys-filter.mjs), must
# print its blessed output.
#
# usage: scripts/browser-keys-test.sh [-j N]
#
# Needs node; run by make TARGET=wasm test, where the programs run under node
# too (QBOOSTER_DEV_TARGET=emscripten scripts/dev.sh make TARGET=wasm test).
set -uo pipefail

ROOT=$(cd "$(dirname "$0")/.." && pwd -P)
cd "$ROOT" || exit 2
command -v node >/dev/null 2>&1 || { echo "browser-keys-test: node not found" >&2; exit 2; }
mapfile -t cases < <(grep -l "^'> \(down\|up\|tap\) " conformance/*.bas | sed 's|.*/||; s|\.bas$||')
[ ${#cases[@]} -gt 0 ] || { echo "browser-keys-test: no case presses a key" >&2; exit 2; }
echo "browser-keys-test: ${#cases[@]} cases with keys, through keys.js"
QBOOSTER_INPUT_FILTER="node $ROOT/scripts/browser-keys-filter.mjs" exec scripts/conformance.sh "$@" "${cases[@]}"
