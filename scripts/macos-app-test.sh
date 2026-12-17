#!/usr/bin/env bash
# Unpack the zip scripts/macos-app.sh wrote, as a person's download would be, and
# launch the app in it (docs/adr/1462-*.md). macOS only.
#
# usage: scripts/macos-app-test.sh ZIP
#
# In a fresh directory beside the zip (ditto -x -k), with the program run from
# there:
#   1. the signature verifies (codesign --verify --deep --strict);
#   2. Contents/MacOS/sss --version prints what the build in sss-game/ printed
#      (sss-game.sh checked that against the qb64pe build), exit 0;
#   3. Contents/MacOS/sss --frames 300 under SDL's dummy drivers, with a window and
#      an audio device required, exits 0, and every library dyld loaded
#      (DYLD_PRINT_LIBRARIES) is the bundle's SDL2 or under /usr/lib/ or
#      /System/Library/;
#   4. the app started by Launch Services (open -n -W), as Finder starts it: with
#      --version, what it writes to its standard output (open --stdout) is the
#      same as in 2; with --frames 300 (a real window), it exits by itself.
# Every run has a time limit and stdin from /dev/null; a launch that outlives its
# limit is stopped by its process ID and fails the test.
set -uo pipefail

die() { echo "macos-app-test: $*" >&2; exit 2; }
[ $# -eq 1 ] || die "usage: $0 ZIP"
[ "$(uname -s)" = Darwin ] || die "needs macOS"
ZIP=$(cd "$(dirname "$1")" && pwd -P)/$(basename "$1")
[ -f "$ZIP" ] || die "no $ZIP"
TOP=$(dirname "$ZIP")
WORK=$TOP/unzipped
rm -rf "$WORK"
mkdir -p "$WORK"
ditto -x -k "$ZIP" "$WORK" </dev/null || die "cannot unpack $ZIP"
APP=$WORK/SSS.app
BIN=$APP/Contents/MacOS/sss
[ -x "$BIN" ] || die "$ZIP has no SSS.app/Contents/MacOS/sss"

fail=0
check() { echo "macos-app-test: FAIL $*" >&2; fail=1; }

# 1
timeout 120 codesign --verify --deep --strict "$APP" </dev/null || check "codesign --verify"

# 2
want=$(cd "$TOP" && timeout 30 "$TOP/sss-game/sss" --version </dev/null 2>/dev/null)
got=$(cd "$WORK" && timeout 30 "$BIN" --version </dev/null 2>"$WORK/version.err")
status=$?
[ "$status" = 0 ] || check "sss --version exited $status: $(head -n 5 "$WORK/version.err")"
[ -n "$want" ] && [ "$got" = "$want" ] || check "sss --version printed '$got', the build printed '$want'"

# 3
(cd "$WORK" && env DYLD_PRINT_LIBRARIES=1 SDL_VIDEODRIVER=dummy SDL_AUDIODRIVER=dummy QBRT_WINDOW_REQUIRED=1 \
    QBRT_AUDIO_REQUIRED=1 timeout 120 "$BIN" --no-telem --frames 300 </dev/null >"$WORK/frames.out" 2>"$WORK/frames.err")
status=$?
[ "$status" = 0 ] || check "sss --frames 300 exited $status: $(grep -v '^dyld' "$WORK/frames.err" | head -n 5)"
loaded=$(sed -n 's/^dyld\[[0-9]*\]: <[^>]*> //p' "$WORK/frames.err")
[ -n "$loaded" ] || check "DYLD_PRINT_LIBRARIES listed nothing: $(head -n 3 "$WORK/frames.err")"
grep -qx "$APP/Contents/Frameworks/libSDL2-2.0.0.dylib" <<<"$loaded" ||
    grep -q "/unzipped/SSS.app/Contents/Frameworks/libSDL2-2.0.0.dylib$" <<<"$loaded" ||
    check "the bundle's SDL2 was not loaded"
outside=$(grep -v -e "^$BIN\$" -e '/unzipped/SSS.app/Contents/' -e '^/usr/lib/' -e '^/System/Library/' <<<"$loaded")
[ -z "$outside" ] || check "loaded from outside the bundle and the system: $(head -n 5 <<<"$outside")"
echo "macos-app-test: $(wc -l <<<"$loaded" | tr -d ' ') images loaded, $(grep -c '/unzipped/SSS.app/' <<<"$loaded") from the bundle"

# 4: Launch Services; open -W waits for the app to exit
launch() { # NAME LIMIT ARGS...
    local name=$1 limit=$2 pid
    shift 2
    rm -f "$WORK/$name.out" "$WORK/$name.err"
    : >"$WORK/$name.out"
    : >"$WORK/$name.err"
    timeout "$limit" open -n -W -g --stdout "$WORK/$name.out" --stderr "$WORK/$name.err" "$APP" --args "$@" </dev/null
    status=$?
    if [ "$status" != 0 ]; then
        for pid in $(pgrep -f "^$BIN"); do kill "$pid"; done
        check "open SSS.app --args $* did not end within $limit s (status $status): $(head -n 5 "$WORK/$name.err")"
    fi
}
launch open-version 60 --version
[ "$(cat "$WORK/open-version.out")" = "$want" ] ||
    check "open SSS.app --args --version wrote '$(head -c 300 "$WORK/open-version.out")'"
launch open-frames 120 --no-telem --frames 300

[ "$fail" = 0 ] && echo "macos-app-test: $ZIP: SSS.app is self-contained and launches"
exit "$fail"
