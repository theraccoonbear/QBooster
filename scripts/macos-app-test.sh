#!/usr/bin/env bash
# Unpack the zip scripts/macos-app.sh wrote, as a person's download would be, and
# launch the app in it (docs/adr/1462-*.md). macOS only.
#
# usage: scripts/macos-app-test.sh ZIP
#
# The zip is unpacked (ditto -x -k) into a new directory outside the repository
# (mktemp -d), so no SSS checkout or build tree is reachable from the app or from
# the directory it runs in, which starts empty. There:
#   1. the zip holds only SSS.app's program, its SDL2, its Info.plist and the
#      signature, and the signature verifies (codesign --verify --deep --strict);
#   2. Contents/MacOS/sss --version prints what the build in sss-game/ printed
#      (sss-game.sh checked that against the qb64pe build), exit 0;
#   3. Contents/MacOS/sss --frames 300 under SDL's dummy drivers, with a window and
#      an audio device required, exits 0, and every library dyld loaded
#      (DYLD_PRINT_LIBRARIES) is the bundle's SDL2 or under /usr/lib/ or
#      /System/Library/;
#   4. the app started by Launch Services (open -n -W), as Finder starts it: with
#      --version, what it writes to its standard output (open --stdout) is the
#      same as in 2; with --frames 300 (a real window), it exits by itself;
#   5. the run directory is still empty (--no-telem: nothing is written there).
# Every run has a time limit and stdin from /dev/null; a launch that outlives its
# limit is stopped by its process ID and fails the test. The directory is removed
# when the test passes.
set -uo pipefail

die() { echo "macos-app-test: $*" >&2; exit 2; }
[ $# -eq 1 ] || die "usage: $0 ZIP"
[ "$(uname -s)" = Darwin ] || die "needs macOS"
ROOT=$(cd "$(dirname "$0")/.." && pwd -P)
ZIP=$(cd "$(dirname "$1")" && pwd -P)/$(basename "$1")
[ -f "$ZIP" ] || die "no $ZIP"
TOP=$(dirname "$ZIP")
BUILT=$TOP/sss-game/sss
[ -x "$BUILT" ] || die "no $BUILT"

WORK=$(mktemp -d "${TMPDIR:-/tmp}/sss-app.XXXXXX") || die "mktemp failed"
WORK=$(cd "$WORK" && pwd -P)
case $WORK in "$ROOT"/*) die "$WORK is inside the repository" ;; esac
mkdir -p "$WORK/app" "$WORK/run" "$WORK/log"
RUN=$WORK/run
LOG=$WORK/log
ditto -x -k "$ZIP" "$WORK/app" </dev/null || die "cannot unpack $ZIP"
APP=$WORK/app/SSS.app
BIN=$APP/Contents/MacOS/sss
[ -x "$BIN" ] || die "$ZIP has no SSS.app/Contents/MacOS/sss"

fail=0
check() { echo "macos-app-test: FAIL $*" >&2; fail=1; }

# 1
files=$(cd "$WORK/app" && find SSS.app -type f | sort)
want_files=$(printf '%s\n' SSS.app/Contents/Frameworks/libSDL2-2.0.0.dylib SSS.app/Contents/Info.plist \
    SSS.app/Contents/MacOS/sss SSS.app/Contents/_CodeSignature/CodeResources)
[ "$files" = "$want_files" ] || check "the zip holds: $(tr '\n' ' ' <<<"$files")"
timeout 120 codesign --verify --deep --strict "$APP" </dev/null || check "codesign --verify"

# 2
want=$(cd "$RUN" && timeout 30 "$BUILT" --version </dev/null 2>/dev/null)
got=$(cd "$RUN" && timeout 30 "$BIN" --version </dev/null 2>"$LOG/version.err")
status=$?
[ "$status" = 0 ] || check "sss --version exited $status: $(head -n 5 "$LOG/version.err")"
[ -n "$want" ] && [ "$got" = "$want" ] || check "sss --version printed '$got', the build printed '$want'"

# 3
(cd "$RUN" && env DYLD_PRINT_LIBRARIES=1 SDL_VIDEODRIVER=dummy SDL_AUDIODRIVER=dummy QBRT_WINDOW_REQUIRED=1 \
    QBRT_AUDIO_REQUIRED=1 timeout 120 "$BIN" --no-telem --frames 300 </dev/null >"$LOG/frames.out" 2>"$LOG/frames.err")
status=$?
[ "$status" = 0 ] || check "sss --frames 300 exited $status: $(grep -v '^dyld' "$LOG/frames.err" | head -n 5)"
loaded=$(sed -n 's/^dyld\[[0-9]*\]: <[^>]*> //p' "$LOG/frames.err")
[ -n "$loaded" ] || check "DYLD_PRINT_LIBRARIES listed nothing: $(head -n 3 "$LOG/frames.err")"
grep -qx "$APP/Contents/Frameworks/libSDL2-2.0.0.dylib" <<<"$loaded" || check "the bundle's SDL2 was not loaded"
outside=$(grep -v -F -x "$BIN" <<<"$loaded" | grep -v -F "$APP/Contents/" | grep -v -e '^/usr/lib/' -e '^/System/Library/')
[ -z "$outside" ] || check "loaded from outside the bundle and the system: $(head -n 5 <<<"$outside")"
echo "macos-app-test: $(wc -l <<<"$loaded" | tr -d ' ') images loaded, $(grep -c -F "$APP/" <<<"$loaded") from the bundle"

# 4: Launch Services; open -W waits for the app to exit
launch() { # NAME LIMIT ARGS...
    local name=$1 limit=$2 pid status
    shift 2
    : >"$LOG/$name.out"
    : >"$LOG/$name.err"
    timeout "$limit" open -n -W -g --stdout "$LOG/$name.out" --stderr "$LOG/$name.err" "$APP" --args "$@" </dev/null
    status=$?
    if [ "$status" != 0 ]; then
        for pid in $(pgrep -f "^$BIN"); do kill "$pid"; done
        check "open SSS.app --args $* did not end within $limit s (status $status): $(head -n 5 "$LOG/$name.err")"
    fi
}
launch open-version 60 --version
[ "$(cat "$LOG/open-version.out")" = "$want" ] ||
    check "open SSS.app --args --version wrote '$(head -c 300 "$LOG/open-version.out")'"
launch open-frames 120 --no-telem --frames 300

# 5
left=$(ls -A "$RUN")
[ -z "$left" ] || check "the run directory holds: $left"

if [ "$fail" = 0 ]; then
    rm -rf "$WORK"
    echo "macos-app-test: $ZIP: SSS.app is self-contained and launches"
else
    echo "macos-app-test: logs in $LOG" >&2
fi
exit "$fail"
