#!/usr/bin/env bash
# Run programs built by scripts/android-build.sh in the Android emulator
# (docs/adr/1072-*.md): x86_64 APKs on the AOSP android-34 system image,
# hardware-accelerated with KVM. Run it in the dev image's android-emu stage:
#   QBOOSTER_DEV_TARGET=android-emu QBOOSTER_DEV_KVM=1 scripts/dev.sh scripts/android-emu-test.sh
#
# usage: scripts/android-emu-test.sh [--sss] [--https] [--no-cases] [--touch] [CASE ...]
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
#   --https    also the HTTPS probe of docs/adr/1465-*.md as an APK (docs/adr/1520-*.md):
#              the app's output must equal qb64pe's build of the probe, both against
#              tools/sss-http/tls_relay.c on the host, with the test CA given by
#              SSL_CERT_FILE and again by SSL_CERT_DIR in Android's store layout; with
#              neither, the system store of the image must load (every HTTPS result 60,
#              none 77). Needs the dev image's test CA, openssl and qb64pe
#   --no-cases run no conformance case and no touch probe
#   --touch    run the touch probe and no conformance case
#
# With the default cases, also the touch probe runtime/tests/android/touch.bas:
# taps on A, B, X, Y and Back, the stick dragged a radius right and then two
# radii up from where it was touched and let go, a tap in the middle of the
# screen, a tap on Start, all with `adb shell input` at the places the
# backend logs (touch.c); its output must be runtime/tests/android/touch.txt,
# written for this test as runtime/tests/pads/touch.txt is for the browser's
# controls (no controller can be attached where qb64pe runs, docs/adr/1071-*.md).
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

sss=0 https=0 cases=1 touch_only=0
while [ $# -gt 0 ]; do
    case $1 in
    --sss) sss=1 ;;
    --https) https=1 ;;
    --no-cases) cases=0 ;;
    --touch) touch_only=1 ;;
    -*) die "usage: $0 [--sss] [--https] [--no-cases] [--touch] [CASE ...]" ;;
    *) break ;;
    esac
    shift
done
touch=$cases
[ $# -gt 0 ] && CASES="$*" && touch=0
[ "$cases" = 1 ] || CASES=
[ "$touch_only" = 1 ] && touch=1 CASES=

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
relay_pid=
stop_relay() {
    [ -z "$relay_pid" ] || kill "$relay_pid" 2>/dev/null
    [ -z "$relay_pid" ] || wait "$relay_pid" 2>/dev/null
    relay_pid=
}
trap 'stop_relay; stop_emulator' EXIT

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
if [ "$touch" = 1 ]; then
    scripts/android-build.sh --abi x86_64 --name touch runtime/tests/android/touch.bas >"$OUT/touch.build.log" 2>&1 ||
        { tail -n 20 "$OUT/touch.build.log"; die "the touch probe's APK did not build"; }
fi
if [ "$sss" = 1 ]; then
    SSS=${SSS_DIR:+$(SSS_DIR=$SSS_DIR scripts/fetch-sss.sh | tail -n 1)}
    [ -n "$SSS" ] || SSS=$(scripts/fetch-sss.sh | tail -n 1)
    [ -f build/sss-game/sss.c ] || die "no build/sss-game/sss.c (make sss-game)"
    mkdir -p "$OUT/sss-assets"
    cp "$SSS/tests/playthrough/playthrough.txt" "$OUT/sss-assets/" || die "no SSS checkout with tests/playthrough at $SSS"
    scripts/android-build.sh --abi x86_64 --name sss --assets "$OUT/sss-assets" build/sss-game/sss.c \
        >"$OUT/sss.build.log" 2>&1 || { tail -n 20 "$OUT/sss.build.log"; die "the SSS APK did not build"; }
fi

if [ "$https" = 1 ]; then
    # HTTPS (docs/adr/1520-*.md): the probe of docs/adr/1465-*.md as an APK against tools/sss-http/
    # tls_relay.c on the host (its built-in copy of the mock's routes), reached by `adb reverse`, so
    # that the probe's 127.0.0.1 and localhost are the host's. qb64pe's build of the same probe against
    # the same relay is the oracle. The test CA goes to the app as assets in the two forms the backend
    # reads: one PEM file (SSL_CERT_FILE) and a directory laid out as Android's system store is
    # (SSL_CERT_DIR: "HASH.0", the certificate and then its text dump).
    H=$OUT/https
    CADIR=${QBOOSTER_TEST_CA_DIR:-/opt/qbooster-test-ca}
    PORT=${QBOOSTER_HTTP_PORT:-18752}
    P0=$((PORT + 2)) PG=$((PORT + 3)) PU=$((PORT + 4)) PM=$((PORT + 5)) PE=$((PORT + 6)) PC=$((PORT + 1))
    [ -r "$CADIR/ca.key" ] || die "no test CA in $CADIR (it is part of the dev image)"
    QB64PE=${QB64PE:-$(command -v qb64pe || true)}
    [ -n "$QB64PE" ] && [ -x "$QB64PE" ] || die "qb64pe not found; set QB64PE=/path/to/qb64pe"
    SSS=${SSS_DIR:+$(SSS_DIR=$SSS_DIR scripts/fetch-sss.sh | tail -n 1)}
    [ -n "$SSS" ] || SSS=$(scripts/fetch-sss.sh | tail -n 1)
    mkdir -p "$H/assets/cacerts"
    scripts/sss-https-certs.sh "$H/certs" >/dev/null || die "certificate generation failed"
    cp "$CADIR/ca.crt" "$H/assets/ca.crt"
    hash=$(openssl x509 -in "$CADIR/ca.crt" -noout -subject_hash_old)
    { cat "$CADIR/ca.crt"; openssl x509 -in "$CADIR/ca.crt" -noout -text; } >"$H/assets/cacerts/$hash.0"
    timeout 120 "${CC:-cc}" -Wall -Wextra -O1 -o "$H/tls_relay" tools/sss-http/tls_relay.c -lssl -lcrypto \
        </dev/null >"$H/relay-build.log" 2>&1 || { head -n 20 "$H/relay-build.log" >&2; die "cc failed for tls_relay"; }
    [ ! -s "$H/relay-build.log" ] || { head -n 20 "$H/relay-build.log" >&2; die "tls_relay's C compile printed warnings"; }
    cp tools/sss-http/curl_qb64_https_probe.bas "$SSS/src/sys/curl_qb64.h" "$H/"
    scripts/with-qb64pe-lock.sh timeout 300 "$QB64PE" -x -q -m "$H/curl_qb64_https_probe.bas" -o "$H/qb64pe" \
        </dev/null >"$H/qb64pe.log" 2>&1
    [ -x "$H/qb64pe" ] || { tail -n 20 "$H/qb64pe.log" >&2; die "qb64pe failed for the https probe"; }
    scripts/android-build.sh --abi x86_64 --name httpsprobe --assets "$H/assets" \
        tools/sss-http/curl_qb64_https_probe.bas >"$OUT/httpsprobe.build.log" 2>&1 ||
        { tail -n 20 "$OUT/httpsprobe.build.log"; die "the https probe's APK did not build"; }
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

if [ "$touch" = 1 ]; then
    pkg=qbrt.app.touch
    timeout 120 "$ADB" install -r build/android/touch.apk </dev/null >"$OUT/touch.install.log" 2>&1
    timeout 20 "$ADB" logcat -c </dev/null
    timeout 60 "$ADB" shell am start -W -n "$pkg/qbrt.android.QbrtActivity" </dev/null >"$OUT/touch.start.log" 2>&1
    layout=
    for _ in $(seq 1 60); do
        layout=$(timeout 20 "$ADB" logcat -d </dev/null 2>/dev/null | grep -o 'qbrt: touch controls in .*' | tail -n 1)
        [ -n "$layout" ] && break
        sleep 1
    done
    if [ -z "$layout" ]; then
        echo "FAIL touch: the controls were never drawn"
        failed=1
    else
        echo "android-emu-test: $layout"
        # the program ignores touches until it has seen the touch pad as a controller and printed its
        # first line; a tap before that is lost (seen in CI on a loaded emulator, the first tap missing)
        ready=0
        for _ in $(seq 1 60); do
            pull "$pkg" stdout.txt "$OUT/touch.ready"
            grep -q '^\[CONTROLLER\]' "$OUT/touch.ready" 2>/dev/null && { ready=1; break; }
            sleep 1
        done
        [ "$ready" = 1 ] || { echo "FAIL touch: the probe never saw the touch pad as a controller"; failed=1; }
        # "qbrt: touch controls in WxH: stick X Y W H r R a X Y b X Y x X Y y X Y back X Y start X Y game X Y W H"
        read -r -a f <<<"$layout"
        sx=$((f[6] + f[8] / 2)) sy=$((f[7] + f[9] / 2)) r=${f[11]}
        tap() { timeout 20 "$ADB" shell input tap "$1" "$2" </dev/null; sleep 0.5; }
        motion() { timeout 20 "$ADB" shell input motionevent "$1" "$2" "$3" </dev/null; sleep 0.5; }
        tap "${f[13]}" "${f[14]}" # A
        tap "${f[16]}" "${f[17]}" # B
        tap "${f[19]}" "${f[20]}" # X
        tap "${f[22]}" "${f[23]}" # Y
        tap "${f[25]}" "${f[26]}" # Back
        motion DOWN "$sx" "$sy"
        motion MOVE $((sx + r)) "$sy"
        motion MOVE "$sx" $((sy - 2 * r))
        motion UP "$sx" $((sy - 2 * r))
        tap $((f[31] + f[33] / 2)) $((f[32] + f[34] / 2)) # the middle of the screen
        tap "${f[28]}" "${f[29]}" # Start: the probe ends
        for _ in $(seq 1 30); do
            [ -n "$(timeout 10 "$ADB" shell pidof "$pkg" </dev/null | tr -d '\r')" ] || break
            sleep 1
        done
        timeout 20 "$ADB" logcat -d </dev/null >"$OUT/touch.logcat" 2>&1
        pull "$pkg" stdout.txt "$OUT/touch.txt"
        if cmp -s runtime/tests/android/touch.txt "$OUT/touch.txt"; then
            echo "pass touch (the touch controls' pad and the screen's mouse)"
        else
            echo "FAIL touch"
            diff -u runtime/tests/android/touch.txt "$OUT/touch.txt" | head -n 30
            failed=1
        fi
    fi
    timeout 20 "$ADB" shell am force-stop "$pkg" </dev/null
fi

if [ "$https" = 1 ]; then
    timeout 600 "$H/tls_relay" --builtin-mock --good-port "$PG" --max-secs 560 \
        --listen "plain:$P0" \
        --listen "tls:$PG:$H/certs/good.crt:$H/certs/good.key" \
        --listen "tls:$PU:$H/certs/untrusted.crt:$H/certs/untrusted.key" \
        --listen "tls:$PM:$H/certs/mismatch.crt:$H/certs/mismatch.key" \
        --listen "tls:$PE:$H/certs/expired.crt:$H/certs/expired.key" \
        </dev/null >"$H/relay.out" 2>"$H/relay.err" &
    relay_pid=$!
    ready=0
    for _ in $(seq 1 50); do
        grep -q ready "$H/relay.out" 2>/dev/null && { ready=1; break; }
        kill -0 "$relay_pid" 2>/dev/null || break
        sleep 0.1
    done
    [ "$ready" -eq 1 ] || { head -n 5 "$H/relay.out" "$H/relay.err" >&2; die "tls_relay not ready"; }
    for p in $P0 $PG $PU $PM $PE; do
        timeout 20 "$ADB" reverse "tcp:$p" "tcp:$p" </dev/null >/dev/null || die "adb reverse tcp:$p failed"
    done
    (cd "$H" && timeout 120 ./qb64pe "$P0" "$PG" "$PU" "$PM" "$PE" "$PC" </dev/null 2>&1 | head -c 1048576 >"$H/oracle.out"
        exit "${PIPESTATUS[0]}") || { echo "FAIL https: the qb64pe probe exited $?"; failed=1; }
    echo "android-emu-test: https oracle, qb64pe's build of the probe: $(wc -l <"$H/oracle.out") lines"
    pkg=qbrt.app.httpsprobe
    probe_args=$P0,$PG,$PU,$PM,$PE,$PC
    for variant in file dir; do
        case $variant in
        file) envs=SSL_CERT_FILE=ca.crt ;;
        dir) envs=SSL_CERT_DIR=cacerts ;;
        esac
        status=$(run httpsprobe "$pkg" "$RUN_TIMEOUT" --esa args "$probe_args" --esa env "$envs")
        pull "$pkg" stdout.txt "$H/$variant.raw"
        # The CI emulator has no upstream DNS, so a name under .invalid ends in the resolver's timeout
        # (28) and not in "no such host" (6): bionic's resolver, with no answer from the emulator's
        # forwarder (10.0.2.3). That one result of the two unresolved-host cases is read as 6; every
        # other line must be equal.
        awk '/^--- /{u = ($0 ~ /unresolved host/)} u && $0 == "curlcode 28 " {print "curlcode 6 "; next} {print}' \
            "$H/$variant.raw" >"$H/$variant.out"
        if [ "$status" = 0 ] && cmp -s "$H/oracle.out" "$H/$variant.out"; then
            echo "pass https probe, $envs (output identical to qb64pe's, $(wc -l <"$H/oracle.out") lines)"
        else
            echo "FAIL https probe, $envs (exit $status)"
            diff -u "$H/oracle.out" "$H/$variant.out" | head -n 40
            pull "$pkg" stderr.txt "$H/$variant.err"
            head -n 5 "$H/$variant.err"
            failed=1
        fi
    done
    # neither override: the system store of the image is read (/apex/com.android.conscrypt/cacerts or
    # /system/etc/security/cacerts), which does not hold the test CA: 60 where the oracle has a
    # trusted server, never 77 ("no root certificates")
    status=$(run httpsprobe "$pkg" "$RUN_TIMEOUT" --esa args "$probe_args")
    pull "$pkg" stdout.txt "$H/system.out"
    first=$(awk '/^--- /{n++} n==1 && /^curlcode /{print $2; exit}' "$H/system.out")
    if [ "$status" = 0 ] && [ "$first" = 60 ] && ! grep -q '^curlcode 77' "$H/system.out"; then
        echo "pass https probe, system store (a trusted-CA transfer ends with 60, not 77)"
    else
        echo "FAIL https probe, system store (exit $status, first transfer's curlcode '$first')"
        head -n 8 "$H/system.out"
        failed=1
    fi
    timeout 60 "$ADB" uninstall "$pkg" </dev/null >/dev/null 2>&1
    stop_relay
fi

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
