#!/usr/bin/env bash
# Run programs built by scripts/android-build.sh in the Android emulator
# (docs/adr/1072-*.md): x86_64 APKs on the AOSP android-34 system image,
# hardware-accelerated with KVM. Run it in the dev image's android-emu stage:
#   QBOOSTER_DEV_TARGET=android-emu QBOOSTER_DEV_KVM=1 scripts/dev.sh scripts/android-emu-test.sh
#
# usage: scripts/android-emu-test.sh [--sss] [--no-cases] [CASE ...]
#
#   CASE       conformance cases (default: the list in CASES below): each built
#              as an APK, installed, started, and its stdout (the app's
#              stdout.txt) compared with conformance/expected/CASE.txt, and its
#              exit status (SDL_main's, from the log) with 0
#   --sss      also SSS's playthrough (tests/playthrough/playthrough.txt,
#              packed as an asset; SSS_MILESTONE_LOG set through the intent):
#              build/sss-game/sss.c (make sss-game) built as an APK, run to its
#              --frames limit, and its milestones.log compared byte for byte
#              with the qb64pe build's, conformance/sss-game/milestones/playthrough.log
#              without its '#' header, as scripts/sss-playthrough.sh compares.
#              60 s into the run the app goes to the background (Home) for
#              10 s and is brought back by the launcher's intent; the
#              scripted run counts frames, so the log must not change
#   --no-cases run no conformance case
#
# The emulator runs without a window, sound or network, with the guest's own
# software GL (-gpu guest), from a fresh AVD under build/android/emu/ with no
# snapshot; each run has a wall-clock limit. The program's window is a real
# SDL window on Android's surface; what it shows is not checked.
# Results and logs: build/android/emu/.
#
# Environment: ANDROID_HOME, SSS_DIR (default: scripts/fetch-sss.sh),
# QBOOSTER_EMU_RUN_TIMEOUT (seconds per case, default 120),
# QBOOSTER_EMU_SSS_TIMEOUT (seconds for the playthrough, default 2400).
set -uo pipefail

ROOT=$(cd "$(dirname "$0")/.." && pwd -P)
CASES="prog_adventure prog_intmath prog_ledger prog_life prog_mandelbrot prog_numfmt prog_recursion
    prog_sieve prog_sortbench prog_sorts prog_stackqueue prog_strings math_funcs str_double str_single
    str_val gfx_circle gfx_line gfx_putimage win_display_frames win_autodisplay win_display_saveimage"
RUN_TIMEOUT=${QBOOSTER_EMU_RUN_TIMEOUT:-120}
SSS_TIMEOUT=${QBOOSTER_EMU_SSS_TIMEOUT:-2400}
OUT=$ROOT/build/android/emu
PAUSE_SECONDS=10
pause_at=-1 # seconds into a run at which run() sends the app to the background

die() { echo "android-emu-test: $*" >&2; exit 2; }

sss=0 cases=1
while [ $# -gt 0 ]; do
    case $1 in
    --sss) sss=1 ;;
    --no-cases) cases=0 ;;
    -*) die "usage: $0 [--sss] [--no-cases] [CASE ...]" ;;
    *) break ;;
    esac
    shift
done
[ $# -gt 0 ] && CASES="$*"
[ "$cases" = 1 ] || CASES=

SDK=${ANDROID_HOME:-}
[ -x "$SDK/emulator/emulator" ] || die "no emulator under ANDROID_HOME; run in the android-emu stage"
[ -r /dev/kvm ] && [ -w /dev/kvm ] || die "no usable /dev/kvm (QBOOSTER_DEV_KVM=1 scripts/dev.sh ...)"
ADB=$SDK/platform-tools/adb
cd "$ROOT" || exit 2
rm -rf "$OUT"
mkdir -p "$OUT/avd/qbrt.avd" "$OUT/home"
export ANDROID_AVD_HOME=$OUT/avd ANDROID_SDK_ROOT=$SDK ANDROID_EMULATOR_HOME=$OUT/home

printf '%s\n' avd.ini.encoding=UTF-8 "path=$OUT/avd/qbrt.avd" target=android-34 >"$OUT/avd/qbrt.ini"
printf '%s\n' avd.ini.encoding=UTF-8 abi.type=x86_64 hw.cpu.arch=x86_64 hw.cpu.ncore=2 hw.ramSize=3072 \
    disk.dataPartition.size=4G image.sysdir.1=system-images/android-34/default/x86_64/ tag.id=default \
    hw.gpu.enabled=yes hw.gpu.mode=guest hw.lcd.width=1280 hw.lcd.height=720 hw.lcd.density=240 \
    hw.keyboard=yes >"$OUT/avd/qbrt.avd/config.ini"

emu_pid=
stop_emulator() {
    [ -n "$emu_pid" ] || return 0
    timeout 20 "$ADB" emu kill </dev/null >/dev/null 2>&1
    for _ in $(seq 1 20); do kill -0 "$emu_pid" 2>/dev/null || break; sleep 1; done
    kill "$emu_pid" 2>/dev/null
    wait "$emu_pid" 2>/dev/null
    timeout 20 "$ADB" kill-server </dev/null >/dev/null 2>&1
    emu_pid=
}
trap stop_emulator EXIT

# Build every APK before the emulator starts, so a build failure costs no boot.
failed=0
apks=()
for c in $CASES; do
    [ -f "conformance/$c.bas" ] && [ -f "conformance/expected/$c.txt" ] || die "no conformance case $c"
    if scripts/android-build.sh --abi x86_64 --name "$c" "conformance/$c.bas" >"$OUT/$c.build.log" 2>&1; then
        apks+=("$c")
    else
        echo "FAIL $c: the APK did not build"
        tail -n 20 "$OUT/$c.build.log"
        failed=1
    fi
done
if [ "$sss" = 1 ]; then
    SSS=${SSS_DIR:+$(SSS_DIR=$SSS_DIR scripts/fetch-sss.sh | tail -n 1)}
    [ -n "$SSS" ] || SSS=$(scripts/fetch-sss.sh | tail -n 1)
    [ -f build/sss-game/sss.c ] || die "no build/sss-game/sss.c (make sss-game)"
    mkdir -p "$OUT/sss-assets"
    cp "$SSS/tests/playthrough/playthrough.txt" "$OUT/sss-assets/"
    scripts/android-build.sh --abi x86_64 --name sss --assets "$OUT/sss-assets" build/sss-game/sss.c \
        >"$OUT/sss.build.log" 2>&1 || { tail -n 20 "$OUT/sss.build.log"; die "the SSS APK did not build"; }
fi

timeout 3600 "$SDK/emulator/emulator" -avd qbrt -no-window -no-audio -no-snapshot -no-boot-anim -no-metrics \
    -gpu guest -accel on </dev/null >"$OUT/emulator.log" 2>&1 &
emu_pid=$!
booted=0
for _ in $(seq 1 150); do
    kill -0 "$emu_pid" 2>/dev/null || break
    if [ "$(timeout 10 "$ADB" shell getprop sys.boot_completed </dev/null 2>/dev/null | tr -d '\r')" = 1 ]; then
        booted=1
        break
    fi
    sleep 2
done
[ "$booted" = 1 ] || { tail -n 20 "$OUT/emulator.log"; die "the emulator did not boot within 300 s"; }
echo "android-emu-test: emulator booted ($(timeout 10 "$ADB" shell getprop ro.build.fingerprint </dev/null | tr -d '\r'))"

# run NAME PACKAGE LIMIT [am start options...]: installs build/android/NAME.apk, starts
# it, waits until its process ends; prints the exit status from the log, or "timeout"
run() {
    local name=$1 pkg=$2 limit=$3 i status
    shift 3
    timeout 120 "$ADB" install -r "build/android/$name.apk" </dev/null >"$OUT/$name.install.log" 2>&1 ||
        { echo install; return; }
    timeout 20 "$ADB" logcat -c </dev/null
    timeout 60 "$ADB" shell am start -W -n "$pkg/qbrt.android.QbrtActivity" "$@" </dev/null >"$OUT/$name.start.log" 2>&1
    for ((i = 0; i < limit; i++)); do
        sleep 1
        [ -n "$(timeout 10 "$ADB" shell pidof "$pkg" </dev/null | tr -d '\r')" ] || break
        if [ "$i" = "$pause_at" ]; then
            # to the background (Home) and back by the launcher's intent, as a person would
            timeout 20 "$ADB" shell input keyevent KEYCODE_HOME </dev/null
            sleep "$PAUSE_SECONDS"
            [ -n "$(timeout 10 "$ADB" shell pidof "$pkg" </dev/null | tr -d '\r')" ] ||
                { echo "paused-and-gone" ; return; }
            timeout 60 "$ADB" shell am start -n "$pkg/qbrt.android.QbrtActivity" </dev/null >>"$OUT/$name.start.log" 2>&1
            echo "paused at ${i}s for ${PAUSE_SECONDS}s, resumed" >>"$OUT/$name.start.log"
        fi
    done
    timeout 20 "$ADB" logcat -d </dev/null >"$OUT/$name.logcat" 2>&1
    if [ "$i" -ge "$limit" ]; then
        timeout 20 "$ADB" shell am force-stop "$pkg" </dev/null
        echo timeout
        return
    fi
    status=$(sed -n "s/.*qbrt: $name ended with status \([0-9]*\).*/\1/p" "$OUT/$name.logcat" | tail -n 1)
    echo "${status:-none}"
}

# pull PACKAGE FILE DEST: a file from the app's internal storage
pull() {
    timeout 60 "$ADB" exec-out run-as "$1" cat "files/$2" </dev/null >"$3" 2>/dev/null
}

passed=0
for c in "${apks[@]}"; do
    pkg=qbrt.app.$c
    status=$(run "$c" "$pkg" "$RUN_TIMEOUT")
    pull "$pkg" stdout.txt "$OUT/$c.txt"
    pull "$pkg" stderr.txt "$OUT/$c.stderr"
    if [ "$status" = 0 ] && cmp -s "conformance/expected/$c.txt" "$OUT/$c.txt"; then
        echo "pass $c"
        passed=$((passed + 1))
    else
        echo "FAIL $c (exit $status)"
        diff -u "conformance/expected/$c.txt" "$OUT/$c.txt" | head -n 20
        head -n 5 "$OUT/$c.stderr"
        failed=1
    fi
    timeout 60 "$ADB" uninstall "$pkg" </dev/null >/dev/null 2>&1
done
[ -z "$CASES" ] || echo "android-emu-test: $passed of $(echo $CASES | wc -w) cases passed"

if [ "$sss" = 1 ]; then
    want=conformance/sss-game/milestones/playthrough.log
    start=$SECONDS
    pause_at=60
    status=$(run sss qbrt.app.sss "$SSS_TIMEOUT" --esa args --settings-dir,.,--input-script,playthrough.txt \
        --esa env SSS_MILESTONE_LOG=milestones.log)
    pause_at=-1
    if grep -q '^paused at' "$OUT/sss.start.log" && grep -q 'onPause()' "$OUT/sss.logcat" &&
        [ "$(grep -c 'onResume()' "$OUT/sss.logcat")" -ge 2 ]; then
        echo "android-emu-test: SSS was paused (onPause) and resumed (onResume) during the run"
    else
        echo "FAIL sss playthrough: no pause and resume seen during the run"
        failed=1
    fi
    pull qbrt.app.sss milestones.log "$OUT/sss-milestones.log"
    pull qbrt.app.sss stdout.txt "$OUT/sss-game.out"
    pull qbrt.app.sss stderr.txt "$OUT/sss-game.err"
    echo "android-emu-test: SSS's playthrough exited with $status after $((SECONDS - start)) s"
    if [ "$status" = 0 ] && cmp -s <(grep -v '^#' "$want") "$OUT/sss-milestones.log"; then
        echo "pass sss playthrough (milestones.log identical to the qb64pe build's, $(grep -vc '^#' "$want") lines)"
    else
        echo "FAIL sss playthrough"
        diff -u <(grep -v '^#' "$want") "$OUT/sss-milestones.log" | head -n 30
        tail -n 5 "$OUT/sss-game.err"
        failed=1
    fi
fi

stop_emulator
[ "$failed" = 0 ] || exit 1
echo "android-emu-test: all passed"
