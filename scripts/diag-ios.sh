#!/usr/bin/env bash
# Diagnostic run for #73 on a GitHub macOS runner (branch diag/ios-73 only).
set -uxo pipefail
ROOT=$(cd "$(dirname "$0")/.." && pwd -P)
cd "$ROOT"
OUTD=$ROOT/build/diag
mkdir -p "$OUTD"

sw_vers; uname -m; sysctl -n hw.ncpu hw.memsize
xcodebuild -version </dev/null
xcrun --sdk iphonesimulator --show-sdk-version; xcrun --sdk iphoneos --show-sdk-version
command -v jq cmake pkg-config timeout bash; bash --version | head -1; cmake --version | head -1
timeout 120 xcrun simctl list runtimes </dev/null | head -20

timeout 900 make -s </dev/null || exit 1
P=$(scripts/ios-sdl2.sh | tail -n 1) || { cat build/ios/sdl2/*.log | tail -50; exit 1; }
ls "$P/lib" "$P/bin"; "$P/bin/sdl2-config" --cflags; "$P/bin/sdl2-config" --static-libs; cat "$P/stamp"

printf 'probe data line\n' >build/probe.txt
APP=$(scripts/ios-build.sh runtime/tests/ios/probe.bas build/probe.txt | tail -n 1) || { cat build/ios/iphonesimulator/make.log | tail -40; exit 1; }
ls -la "$APP"; plutil -p "$APP/Info.plist" | head -40
otool -l "$APP/probe" | grep -A5 LC_BUILD_VERSION
codesign -dv "$APP" 2>&1 | head
nm "$APP/probe" | grep -E ' T _(main|SDL_main)$'

# device build, unsigned
scripts/ios-sdl2.sh --sdk iphoneos | tail -n 1
DAPP=$(scripts/ios-build.sh --sdk iphoneos runtime/tests/ios/probe.bas build/probe.txt | tail -n 1)
ls -la "$DAPP"; otool -l "$DAPP/probe" | grep -A5 LC_BUILD_VERSION

UDID=$(scripts/ios-sim.sh boot | tail -n 1) || exit 1
timeout 300 xcrun simctl install "$UDID" "$APP" </dev/null; echo "install status=$?"
C=$(xcrun simctl get_app_container "$UDID" org.qbooster.probe data); echo "data container $C"; ls -la "$C"
echo "HOST FILE" >/tmp/qb-hostfile.txt

start=$SECONDS
SIMCTL_CHILD_QBRT_PROBE=fromenv timeout 120 xcrun simctl launch --console-pty --terminate-running-process "$UDID" org.qbooster.probe /tmp/qb-hostfile.txt </dev/null >"$OUTD/pty.out" 2>&1
echo "launch --console-pty status=$? after $((SECONDS - start)) s"; cat -v "$OUTD/pty.out"
ls -la "$C/Documents"; cat "$C/Documents/probe.out"

start=$SECONDS
SIMCTL_CHILD_QBRT_PROBE=console timeout 120 xcrun simctl launch --console --terminate-running-process "$UDID" org.qbooster.probe a </dev/null >"$OUTD/console.out" 2>&1
echo "launch --console status=$? after $((SECONDS - start)) s"; cat -v "$OUTD/console.out"

timeout 60 xcrun simctl launch "$UDID" org.qbooster.probe shot </dev/null; echo "plain launch status=$?"
sleep 1
timeout 60 xcrun simctl io "$UDID" screenshot "$OUTD/probe.png" </dev/null; echo "screenshot status=$?"
sleep 4

timeout 120 xcrun simctl spawn "$UDID" "$APP/probe" spawned </dev/null >"$OUTD/spawn.out" 2>&1
echo "spawn status=$?"; head -20 "$OUTD/spawn.out"

SIMCTL_CHILD_QBRT_EXEC=host SIMCTL_CHILD_QBRT_PROBE=host timeout 120 xcrun simctl launch --console-pty --terminate-running-process "$UDID" org.qbooster.probe hostmode </dev/null >"$OUTD/host.out" 2>&1
echo "host-driven launch status=$?"; cat -v "$OUTD/host.out" | head -20

timeout 60 xcrun simctl spawn "$UDID" log show --last 5m --style compact --predicate 'process == "probe"' </dev/null 2>&1 | tail -40
ls ~/Library/Logs/DiagnosticReports 2>/dev/null | tail

# SSS
brew list --versions bash coreutils
SSS=$(scripts/fetch-sss.sh | tail -n 1)
start=$SECONDS
scripts/sss-game.sh sss.bas; echo "sss-game status=$? in $((SECONDS - start)) s"
start=$SECONDS
SAPP=$(scripts/ios-build.sh --name sss build/sss-game/sss.c | tail -n 1); echo "ios-build sss in $((SECONDS - start)) s"
ls -la "$SAPP"
timeout 300 xcrun simctl install "$UDID" "$SAPP" </dev/null; echo "install sss status=$?"
SC=$(xcrun simctl get_app_container "$UDID" org.qbooster.sss data); echo "$SC"
timeout 120 xcrun simctl launch --console-pty --terminate-running-process "$UDID" org.qbooster.sss --version </dev/null >"$OUTD/sss-version.out" 2>&1
echo "sss --version status=$?"; cat -v "$OUTD/sss-version.out"
grep -n "frames\|^#!" "$SSS/tests/tutorial/run.sh" | head
ls "$SSS/tests/tutorial" "$SSS/tests/playthrough"
start=$SECONDS
SIMCTL_CHILD_SSS_MILESTONE_LOG=milestones.log timeout 900 xcrun simctl launch --console-pty --terminate-running-process "$UDID" org.qbooster.sss \
    --settings-dir . --input-script "$SSS/tests/playthrough/playthrough.txt" </dev/null >"$OUTD/sss-play.out" 2>&1 &
pid=$!
sleep 20
timeout 60 xcrun simctl io "$UDID" screenshot "$OUTD/sss-20s.png" </dev/null
sleep 40
timeout 60 xcrun simctl io "$UDID" screenshot "$OUTD/sss-60s.png" </dev/null
wait $pid
echo "sss playthrough launch status=$? after $((SECONDS - start)) s"
tail -n 30 "$OUTD/sss-play.out" | cat -v
ls -la "$SC/Documents"
cp -R "$SC/Documents" "$OUTD/sss-docs"
diff <(grep -v '^#' conformance/sss-game/milestones/playthrough.log) "$SC/Documents/milestones.log" && echo "MILESTONES IDENTICAL"
grep -c ',boss_defeated,' "$SC/Documents/sss_telemetry.csv"
scripts/ios-sim.sh delete "$UDID"
exit 0
