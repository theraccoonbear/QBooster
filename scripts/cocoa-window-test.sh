#!/usr/bin/env bash
# The window cases with real Cocoa windows (macOS, BACKEND=sdl2; docs/adr/1304-*.md).
#
# usage: scripts/cocoa-window-test.sh [CONFORMANCE-OPTION...]
#
# Runs scripts/conformance.sh, with the options given (for example -j 3 or
# --host-driven), on every window case ("' window" among its first five
# lines) that has no input script, with BACKEND=sdl2, SDL's default video
# driver (Cocoa on macOS), the dummy audio driver, a window and an audio
# device required and the window display kept. AppKit makes window and event
# calls only on the process's main thread, so a window opened elsewhere fails
# with status 1 instead of passing. The input cases ("'> " lines) are left
# out: conformance.sh runs them under xvfb-run when the display is kept, which
# macOS does not have, and on a shared desktop other windows' focus changes
# could reach them; they run under SDL's dummy drivers in make test. So do the clipboard
# cases ("' clipboard"), which would change the clipboard of the desktop.
set -euo pipefail

ROOT=$(cd "$(dirname "$0")/.." && pwd -P)
cd "$ROOT"
cases=()
for f in conformance/*.bas; do
    head -n 5 "$f" | tr -d '\r' | grep -qx "' window" || continue
    grep -q "^'> " "$f" && continue
    head -n 5 "$f" | tr -d '\r' | grep -qx "' clipboard" && continue
    cases+=("$(basename "$f" .bas)")
done
[ ${#cases[@]} -gt 0 ] || { echo "cocoa-window-test: no window cases" >&2; exit 2; }
exec env -u SDL_VIDEODRIVER BACKEND=sdl2 SDL_AUDIODRIVER=dummy QBRT_WINDOW_REQUIRED=1 QBRT_AUDIO_REQUIRED=1 \
    QBOOSTER_WINDOW_DISPLAY=keep scripts/conformance.sh "$@" "${cases[@]}"
