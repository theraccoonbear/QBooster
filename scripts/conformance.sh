#!/usr/bin/env bash
# Conformance suite: qbooster output must match qb64pe output byte for byte.
#
# usage: scripts/conformance.sh [-j N] [--host-driven] [--watchdog] [--split] [NAME...]
#
# --host-driven runs every program host-driven (QBRT_EXEC=host: on a program
# thread, stepped by the desktop host loop; docs/adr/1062-*.md); the expected
# output is the same. QBRT_POLL_BUDGET_NS from the environment reaches the
# programs (0: yield at every poll point). --watchdog translates with
# qbooster --watchdog (a budget check on every loop back-edge). --split
# translates with qbooster --split-size 1, so that every program with a SUB or
# FUNCTION is split, each procedure a part of its own, and compiles the parts
# separately and links them (scripts/cc-program.sh; ADR-1309); a program
# without one is still one file, the plain run's, and is counted as "not
# split" instead of run again.
#
# For each conformance/NAME.bas (or only the NAMEs given as arguments):
# translate with qbooster, compile the C with the project CFLAGS into a fresh
# directory (build/conformance/run/NAME/bin/NAME), launch it from
# build/conformance/run/NAME (it then makes bin/ current) with
# stdin from /dev/null (or the bytes of its "'< " and "'<x " lines, scripts/case-stdin.sh)
# under a time limit, and diff its stdout against
# conformance/expected/NAME.txt (made by scripts/bless.sh).
#
# A case can set environment variables for its run (not for qb64pe) with
# "' env: NAME=VALUE" lines among its first comment lines, e.g.
# "' env: QBRT_AUDIO_DRAIN=realtime" (docs/adr/0005-headless-audio-queue.md).
# Every case runs with QBRT_AUDIO_DRAIN=never unless it sets it, so the audio
# queue accumulates on every backend, the sdl2 one included (ADR-1057).
#
# A window case ("' window" among its first five lines; see scripts/bless.sh
# and docs/adr/1041-*.md) was blessed under xvfb-run but runs here like any
# other case, on the headless backend, with DISPLAY removed from its
# environment: it needs no X server. QBOOSTER_WINDOW_DISPLAY=keep leaves
# DISPLAY set, so a build with BACKEND=sdl2 run under xvfb-run opens real X11
# windows (docs/adr/1054-*.md). An input case (lines starting "'> ";
# docs/adr/1055-*.md) gets those lines, without the prefix, as the backend's
# input script: its run has QBRT_INPUT set to a copy of them; with DISPLAY
# kept it runs in an X server of its own (xvfb-run), so that the focus changes
# of other cases' windows on a shared display cannot reach it. With
# QBOOSTER_INPUT_INJECT set to a built scripts/xinject.c, the case runs under
# it instead, in an X server of its own (xvfb-run), which types the script
# into the program's X11 window (DISPLAY is then always kept): the sdl2 CI
# job uses it to test the SDL2 key and mouse mapping against the same expected
# output. QBOOSTER_INPUT_FILTER=CMD passes each input script through CMD
# (stdin to stdout) first: scripts/browser-keys-test.sh uses it to send
# the keys through the browser backend's keyboard (docs/adr/1066-*.md).
#
# A clipboard case ("' clipboard" among its first five lines; docs/adr/1709-*.md)
# never reaches the clipboard of the desktop the suite is run on: it runs with
# DISPLAY and WAYLAND_DISPLAY removed and SDL's dummy video driver, whose
# clipboard is the program's own, or, a window case with the display kept, in an
# X server of its own (xvfb-run).
#
# A dialog case ("' dialog" among its first five lines; docs/adr/1710-*.md) never
# opens a dialog on the desktop the suite is run on: it runs with DISPLAY and
# WAYLAND_DISPLAY removed and SDL's dummy video driver, where every dialog is
# answered as cancelled. scripts/dialog-test.sh runs the ones that are answered.
#
# An input case whose header (first five lines) has "' realtime-input" needs its
# keys to arrive while the program does not read them, as a window's do, or closes
# the window: the headless backend hands a script's steps out as the program polls
# and has no window, so the case runs only where a real source delivers them
# (QBOOSTER_INPUT_INJECT, and scripts/web-test.sh in a browser) and elsewhere prints
# "skip NAME (needs keys that arrive in real time)" (docs/adr/1670-*.md).
#
# A case that fails after running (exit status, output, timeout) is followed by the first 20 lines
# of its stderr. A case that hits the time limit is also followed by what scripts/run-limited.sh
# saw of its processes and clocks at that moment (about 40 lines; saved in NAME.hang).
#
# The exit status must be the one scripts/bless.sh recorded from qb64pe in
# conformance/expected/NAME.status, or 0 where there is no such file (ADR-1557).
#
# A case whose second line is "' fatal: MESSAGE" must also exit with status 1
# and end its stderr with MESSAGE (see scripts/bless.sh).
#
# Then, for each conformance/errors/NAME.bas, check that qbooster rejects it with
# the "file:line: error: ..." message given on its first line after
# "' expect: ".
#
# And for each conformance/failfast/NAME.bas, a program qbooster accepts but the
# runtime does not implement (ADR-0016): it must exit with status 1 and write
# the message after "' expect: " as the first line of stderr. It runs in its
# own empty directory, build/conformance/run/ff_NAME.
# A failfast case whose second line is "' not-backend: NAME", or a case with that line among
# its first five, is skipped when the runtime is built with that backend (make
# print-backend): end_no_console is the headless backend's stop, since a window can
# always take a key (ADR-1655).
# An ordinary case may not name the headless backend: on x86-64 Linux, where every case must
# run, that is a failure, as an unmet "' requires:" is.
#
# A case whose header (first five lines) has "' requires: NAME..." runs only
# where scripts/probe-platform.c reports every NAME; elsewhere it prints
# "skip NAME (requires ...)". On a Linux x86-64 host, the reference, a case that
# would be skipped fails instead: there every case must run (docs/adr/1036-*.md).
# Windows x86-64 (MinGW-w64) lacks glibc-libm, fine-sleep, posix-paths, shell and posix-files
# and skips those cases (docs/adr/1344-*.md).
#
# A case of conformance/pending/ runs only when it is named, against its own expected
# output: one that needs a real window, which the headless backend does not have, can pass
# where there is one (win_resize_fullscreen*, in the sdl2 CI job; docs/adr/1701-*.md).
#
# Cases of every kind run N at a time (-j N; default QBOOSTER_JOBS, else the
# number of CPUs). Each case writes only its own files, and its lines are
# printed when it and every case before it have finished, so the output, the
# summary and the exit status are the same for any N.
#
# Under make TARGET=wasm (make TARGET=wasm test, #64) every program, the probe
# included, is built with emcc as NAME (JavaScript, with NAME.wasm beside it;
# no .js suffix, so COMMAND$(0) ends in the name as natively) and run with node, in
# build/conformance-wasm-<mode>/; there no host is x86-64, so a "requires" case
# is skipped where wasm lacks the property.
#
# Under make TARGET=switch-linux (docs/adr/1414-*.md) every program, the probe
# included, is built with devkitA64, the Switch's flags and newlib as a static
# aarch64 Linux executable and run as it is (natively on aarch64, elsewhere by
# qemu-aarch64 through binfmt_misc), in build/conformance-switch-linux/; of the
# probe's properties newlib has only posix-paths and posix-files: SHELL gives -1 there.
#
# Under make TARGET=vita-linux (docs/adr/1430-*.md) every program, the probe
# included, is built with vitasdk's GCC, the Vita's flags and its newlib as a
# static 32-bit ARM Linux executable and run by build/qemu/qemu-arm
# (scripts/fetch-qemu.sh), or as it is when there is none, in
# build/conformance-vita-linux/.
#
# Under make TARGET=wiiu-linux (docs/adr/1431-*.md) every program, the probe
# included, is built with devkitPPC, the Wii U's flags and its newlib as a
# static 32-bit big-endian PowerPC Linux executable and run by
# build/qemu/qemu-ppc (scripts/fetch-qemu.sh tools/wiiu/qemu-ppc.ref), or as it
# is when there is none, in build/conformance-wiiu-linux/.
#
# Environment: CC (default cc), QBOOSTER_RUN_TIMEOUT (seconds, default 10; 30 under TARGET=wasm, switch-linux, vita-linux
# and wiiu-linux),
# QBOOSTER_JOBS (cases run at once when -j is not given).
set -uo pipefail

ROOT=$(cd "$(dirname "$0")/.." && pwd -P)
RUN_TIMEOUT=${QBOOSTER_RUN_TIMEOUT:-10}
MAX_OUTPUT=1048576
cd "$ROOT" || exit 2
# make TARGET=wasm (#64): programs are built with emcc and run with node, in
# build/conformance-wasm-<mode>; the platform probe is built and run the same
# way, so it reports wasm's properties, not the build host's
target=$(make --no-print-directory -s print-target) || exit 2
backend=$(make --no-print-directory -s print-backend) || exit 2
OUT="$ROOT/build/conformance"
RUN=()
if [ "$target" = switch-linux ]; then
    # static aarch64 Linux executables, run as they are: natively on aarch64,
    # elsewhere by qemu-aarch64 through binfmt_misc (docs/adr/1414-*.md)
    OUT="$ROOT/build/conformance-$target"
    RUN_TIMEOUT=${QBOOSTER_RUN_TIMEOUT:-30}
elif [ "$target" = vita-linux ]; then
    # static 32-bit ARM Linux executables (docs/adr/1430-*.md): run by the
    # qemu-arm scripts/fetch-qemu.sh puts in build/qemu, else as they are
    OUT="$ROOT/build/conformance-$target"
    [ -x "$ROOT/build/qemu/qemu-arm" ] && RUN=("$ROOT/build/qemu/qemu-arm")
    RUN_TIMEOUT=${QBOOSTER_RUN_TIMEOUT:-30}
elif [ "$target" = wiiu-linux ]; then
    # static ppc32 Linux executables (docs/adr/1431-*.md): run by the qemu-ppc
    # scripts/fetch-qemu.sh puts in build/qemu, else as they are
    OUT="$ROOT/build/conformance-$target"
    [ -x "$ROOT/build/qemu/qemu-ppc" ] && RUN=("$ROOT/build/qemu/qemu-ppc")
    RUN_TIMEOUT=${QBOOSTER_RUN_TIMEOUT:-30}
elif [ "$target" != native ]; then
    OUT="$ROOT/build/conformance-$target"
    RUN=(node)
    # node's start and compile, and wasm's own speed: gfx_pset takes 0.9 s
    # native and 3.3 s under node, more with every CPU busy
    RUN_TIMEOUT=${QBOOSTER_RUN_TIMEOUT:-30}
fi

JOBS=${QBOOSTER_JOBS:-$(nproc 2>/dev/null || getconf _NPROCESSORS_ONLN 2>/dev/null || echo 1)}
QB_FLAGS=()
MODE=${QBRT_EXEC:-straight}
SPLIT=0
while [ $# -gt 0 ]; do
    case $1 in
    -j) [ $# -ge 2 ] || { echo "conformance: -j needs a number" >&2; exit 2; }; JOBS=$2; shift ;;
    -j*) JOBS=${1#-j} ;;
    --host-driven) MODE=host ;;
    --watchdog) QB_FLAGS+=(--watchdog) ;;
    --split) SPLIT=1; QB_FLAGS+=(--split-size 1) ;;
    *) break ;;
    esac
    shift
done
case $MODE in
straight | host) export QBRT_EXEC=$MODE ;;
*) echo "conformance: QBRT_EXEC must be straight or host, not '$MODE'" >&2; exit 2 ;;
esac
case $JOBS in
'' | *[!0-9]* | 0*) echo "conformance: job count must be a positive integer, not '$JOBS'" >&2; exit 2 ;;
esac
mkdir -p "$OUT"

timeout 600 make --no-print-directory -s all >"$OUT/make.log" 2>&1 || { cat "$OUT/make.log" | tail -n 30; echo "conformance: build failed"; exit 2; }
CC=$(make --no-print-directory -s print-cc)
CFLAGS=$(make --no-print-directory -s print-cflags)
LIBS=$(make --no-print-directory -s print-libs)
# the failfast cases are about what a build cannot do, so they link the runtime without HTTP, which
# is the default only where there is no HTTP backend (ADR-1505)
LIBS_NOHTTP=$(make --no-print-directory -s HTTP=none print-libs)

# under switch-linux, vita-linux and wiiu-linux the probe needs the programs' entry and C library too
PROBE_LIBS=-lm
case $target in switch-linux | vita-linux | wiiu-linux) PROBE_LIBS=$LIBS ;; esac
# shellcheck disable=SC2086
if ! timeout 120 "$CC" $CFLAGS -o "$OUT/probe-platform" scripts/probe-platform.c $PROBE_LIBS >"$OUT/probe.log" 2>&1 ||
    [ -s "$OUT/probe.log" ]; then
    cat "$OUT/probe.log" | head -n 20
    echo "conformance: platform probe failed to build"
    exit 2
fi
timeout 30 ${RUN[@]+"${RUN[@]}"} "$OUT/probe-platform" </dev/null 2>"$OUT/probe.err" | head -n 20 >"$OUT/probe.out"
st=${PIPESTATUS[0]}
have=$(tr -d '\r' <"$OUT/probe.out")
if [ "$target" = switch-linux ] && [ "$st" != 0 ]; then
    echo "conformance: the platform probe did not run (exit $st): this host runs no aarch64 Linux executable (qemu-aarch64 through binfmt_misc, or an aarch64 host)"
    exit 2
fi
if [ "$target" = vita-linux ] && [ "$st" != 0 ]; then
    echo "conformance: the platform probe did not run (exit $st): this host runs no 32-bit ARM Linux executable (scripts/fetch-qemu.sh puts qemu-arm in build/qemu)"
    exit 2
fi
if [ "$target" = wiiu-linux ] && [ "$st" != 0 ]; then
    echo "conformance: the platform probe did not run (exit $st): this host runs no 32-bit PowerPC Linux executable (scripts/fetch-qemu.sh tools/wiiu/qemu-ppc.ref puts qemu-ppc in build/qemu)"
    exit 2
fi
arch=$(uname -m)
case $target in
native) ;;
switch-linux) arch=aarch64-newlib ;;
vita-linux) arch=armv7-vita-newlib ;;
wiiu-linux) arch=ppc32be-wiiu-newlib ;;
*) arch=wasm32 ;;
esac
reference=0
[ "$arch" = x86_64 ] && [ "$(uname -s)" = Linux ] && reference=1
echo "conformance: host $arch, platform properties: $(echo $have)"
echo "conformance: execution $MODE${QB_FLAGS[*]:+, qbooster ${QB_FLAGS[*]}}${QBRT_POLL_BUDGET_NS:+, poll budget ${QBRT_POLL_BUDGET_NS} ns}"

# Each case function prints its lines and returns 0 (pass), 1 (fail) or
# 3 (skip).
report_fail() {
    echo "FAIL $1: $2"
    return 1
}

# The first lines of a case's stderr after its FAIL line, so that a failure on a CI runner shows
# what the program said. Prints nothing when stderr is empty.
show_stderr() { # NAME
    [ -s "$OUT/$1.stderr" ] || return 0
    echo "  stderr of $1 (first 20 lines):"
    head -n 20 "$OUT/$1.stderr" | cut -c 1-300 | sed 's/^/    /'
}

# What scripts/run-limited.sh recorded when a case hit the time limit: the clocks and the state of
# its processes and threads (build/conformance/NAME.hang, uploaded by CI with the stderr files).
show_hang() { # NAME
    [ -s "$OUT/$1.hang" ] || return 0
    echo "  hang diagnostics of $1 (first 40 lines; all in ${OUT#"$ROOT"/}/$1.hang):"
    head -n 40 "$OUT/$1.hang" | cut -c 1-300 | sed 's/^/    /'
}

# Under --split, a program qbooster wrote as one file (it has no SUB or
# FUNCTION) was run as such by the plain run: it is counted as not split.
one_file() { # NAME C
    [ "$SPLIT" = 1 ] && ! grep -q '^#include ".*\.[0-9][0-9]*\.c"$' "$2" && echo "one $1 (not split)"
}

# CCCMD: the command that compiles and links the translated program SRC into EXE
cc_cmd() { # EXE SRC
    local w wrap=()
    # shellcheck disable=SC2206 # CFLAGS and LIBS are word lists
    if [ "$SPLIT" = 1 ]; then
        for w in ${LINK[@]+"${LINK[@]}"}; do
            wrap+=(--wrap-link "$w")
        done
        CCCMD=(scripts/cc-program.sh -j 2 ${wrap[@]+"${wrap[@]}"} "$1" "$2" "$CC" $CFLAGS -Iruntime/core -- $LIBS)
    else
        CCCMD=(${LINK[@]+"${LINK[@]}"} "$CC" $CFLAGS -Iruntime/core -o "$1" "$2" $LIBS)
    fi
}

# Under WASM=asyncify, qbooster writes each program's ASYNCIFY_ONLY list next
# to its C (BASE.only) and scripts/asyncify-link.sh links with it.
asyncify() { # BASE
    LISTARG=()
    LINK=()
    if [ "$target" = wasm-asyncify ]; then
        LISTARG=(--asyncify-list "$1.only")
        LINK=(scripts/asyncify-link.sh "$1.only")
    fi
}

case_main() { # NAME
    local name=$1 src expected missing r status case_env fatal want_status
    src="conformance/$name.bas"
    expected="conformance/expected/$name.txt"
    if [ ! -f "$src" ] && [ -f "conformance/pending/$name.bas" ]; then
        src="conformance/pending/$name.bas"
        expected="conformance/pending/expected/$name.txt"
    fi
    if [ ! -f "$expected" ]; then
        report_fail "$name" "no expected output (run scripts/bless.sh $name)"
        return
    fi
    missing=
    for r in $(sed -n "1,5s/^' requires: //p" "$src"); do
        grep -qx -- "$r" <<<"$have" || missing="$missing $r"
    done
    if [ -n "$missing" ]; then
        if [ "$reference" = 1 ]; then
            report_fail "$name" "requires$missing, which this Linux x86-64 host lacks; every case must run there"
            return
        fi
        echo "skip $name (requires$missing)"
        return 3
    fi
    if grep -qx "' not-backend: $backend" <<<"$(head -n 5 "$src" | tr -d '\r')"; then
        if [ "$reference" = 1 ] && [ "$backend" = headless ]; then
            report_fail "$name" "not-backend: headless, but every case must run on the headless backend of this Linux x86-64 host"
            return
        fi
        echo "skip $name (not on the $backend backend)"
        return 3
    fi
    if [ -z "${QBOOSTER_INPUT_INJECT:-}" ] && grep -qx "' realtime-input" <<<"$(head -n 5 "$src" | tr -d '\r')"; then
        echo "skip $name (needs keys that arrive in real time)"
        return 3
    fi
    asyncify "$OUT/$name"
    if ! timeout 30 build/qbooster ${QB_FLAGS[@]+"${QB_FLAGS[@]}"} ${LISTARG[@]+"${LISTARG[@]}"} "$src" -o "$OUT/$name.c" 2>"$OUT/$name.qbooster.log"; then
        report_fail "$name" "qbooster: $(head -n 3 "$OUT/$name.qbooster.log")"
        return
    fi
    one_file "$name" "$OUT/$name.c" && return 4
    # the program makes its executable's directory current (conformance/startdir_exe.bas):
    # each executable gets a fresh directory, below the one it is launched from
    rm -rf "$OUT/run/$name" && mkdir -p "$OUT/run/$name/bin"
    cc_cmd "$OUT/run/$name/bin/$name" "$OUT/$name.c"
    if ! timeout 120 "${CCCMD[@]}" >"$OUT/$name.cc.log" 2>&1; then
        report_fail "$name" "C compile failed (${OUT#"$ROOT"/}/$name.cc.log)"
        head -n 10 "$OUT/$name.cc.log"
        return 1
    fi
    if [ -s "$OUT/$name.cc.log" ]; then
        report_fail "$name" "C compiler warnings (${OUT#"$ROOT"/}/$name.cc.log)"
        head -n 10 "$OUT/$name.cc.log"
        return 1
    fi
    case_env="QBRT_AUDIO_DRAIN=never $(head -n 10 "$src" | sed -n "s/^' env: //p")"
    inject=()
    stdin_file=/dev/null
    if "$ROOT/scripts/case-stdin.sh" "$src" >"$OUT/run/$name/stdin.txt"; then
        stdin_file=$OUT/run/$name/stdin.txt
    fi
    rundir="$OUT/run/$name"
    if grep -q "^'> " "$src"; then
        sed -n "s/^'> //p" "$src" | tr -d '\r' >"$OUT/run/$name/input.txt"
        if [ -n "${QBOOSTER_INPUT_FILTER:-}" ]; then
            # shellcheck disable=SC2086
            if ! timeout 30 $QBOOSTER_INPUT_FILTER <"$OUT/run/$name/input.txt" >"$OUT/run/$name/input.filtered" \
                2>"$OUT/$name.filter.log"; then
                report_fail "$name" "the input filter failed: $(head -n 1 "$OUT/$name.filter.log")"
                return 1
            fi
            mv -f "$OUT/run/$name/input.filtered" "$OUT/run/$name/input.txt"
        fi
        if [ -n "${QBOOSTER_INPUT_INJECT:-}" ]; then
            # its own X server, since the injected keys change the server's state; and
            # the program moves to its own directory at start, where the script's waits look
            inject=(xvfb-run -a -s "-screen 0 1280x1024x24" "$QBOOSTER_INPUT_INJECT" "$OUT/run/$name/input.txt" --)
            rundir="$OUT/run/$name/bin"
        else
            case_env="$case_env QBRT_INPUT=$OUT/run/$name/input.txt"
            # with DISPLAY kept, the window would share the X server with the windows of
            # cases running at the same time, whose focus changes it would report
            [ "${QBOOSTER_WINDOW_DISPLAY:-}" = keep ] && inject=(xvfb-run -a -s "-screen 0 1280x1024x24")
        fi
    fi
    if [ "${QBOOSTER_WINDOW_DISPLAY:-}" != keep ] && [ ${#inject[@]} -eq 0 ]; then
        grep -qx "' window" <<<"$(head -n 5 "$src" | tr -d '\r')" && case_env="-u DISPLAY $case_env"
    fi
    if [ ${#inject[@]} -eq 0 ] && grep -qx "' clipboard" <<<"$(head -n 5 "$src" | tr -d '\r')"; then
        if [ "${QBOOSTER_WINDOW_DISPLAY:-}" = keep ] && grep -qx "' window" <<<"$(head -n 5 "$src" | tr -d '\r')"; then
            inject=(xvfb-run -a -s "-screen 0 1280x1024x24")
        else
            case_env="-u DISPLAY -u WAYLAND_DISPLAY $case_env SDL_VIDEODRIVER=dummy"
        fi
    fi
    if grep -qx "' dialog" <<<"$(head -n 5 "$src" | tr -d '\r')"; then
        case_env="-u DISPLAY -u WAYLAND_DISPLAY $case_env SDL_VIDEODRIVER=dummy"
    fi
    # shellcheck disable=SC2086
    (cd "$rundir" && "$ROOT/scripts/run-limited.sh" "$RUN_TIMEOUT" "$OUT/$name.hang" -- ${inject[@]+"${inject[@]}"} env $case_env ${RUN[@]+"${RUN[@]}"} "$OUT/run/$name/bin/$name" <"$stdin_file") 2>"$OUT/$name.stderr" | head -c "$MAX_OUTPUT" >"$OUT/$name.txt"
    status=${PIPESTATUS[0]}
    if grep -q '^xinject:' "$OUT/$name.stderr"; then
        report_fail "$name" "input injection failed: $(grep -m1 '^xinject:' "$OUT/$name.stderr")"
        return 1
    fi
    fatal=$(sed -n "2s/^' fatal: //p" "$src")
    if [ -n "$fatal" ]; then
        sed '/^$/,$d' "$OUT/$name.txt" >"$OUT/$name.cut" && mv "$OUT/$name.cut" "$OUT/$name.txt"
        if [ "$status" -ne 1 ] || [ "$(grep -v '^$' "$OUT/$name.stderr" | tail -n 1)" != "$fatal" ]; then
            report_fail "$name" "expected the fatal error '$fatal' (exit 1), got exit $status: $(tail -n 2 "$OUT/$name.stderr" | tr '\n' '|')"
            return 1
        fi
    fi
    if [ "$status" -eq 124 ]; then
        report_fail "$name" "timed out after ${RUN_TIMEOUT}s"
        show_hang "$name"
        show_stderr "$name"
        return 1
    fi
    want_status=0
    [ -n "$fatal" ] && want_status=$status
    [ -f "${expected%.txt}.status" ] && want_status=$(tr -d '\n' <"${expected%.txt}.status")
    if [ "$status" != "$want_status" ]; then
        report_fail "$name" "exit status $status, expected $want_status"
        show_stderr "$name"
        return 1
    fi
    if cmp -s "$expected" "$OUT/$name.txt"; then
        echo "pass $name"
        return 0
    fi
    report_fail "$name" "output differs (exit $status)"
    diff -u "$expected" "$OUT/$name.txt" | head -n 20
    show_stderr "$name"
    return 1
}

case_error() { # SRC
    local src=$1 name want got
    name="errors/$(basename "$src" .bas)"
    want=$(sed -n "1s/^' expect: //p" "$src")
    if [ -z "$want" ]; then
        report_fail "$name" "first line must be ' expect: <message>"
        return
    fi
    got=$(timeout 30 build/qbooster "$src" -o /dev/null 2>&1 >/dev/null | head -n 1)
    if [ "$got" = "$want" ]; then
        echo "pass $name"
        return 0
    fi
    report_fail "$name" "expected '$want', got '$got'"
}

case_failfast() { # SRC
    local src=$1 base name want got status
    base=$(basename "$src" .bas)
    name="failfast/$base"
    want=$(sed -n "1s/^' expect: //p" "$src")
    if [ -z "$want" ]; then
        report_fail "$name" "first line must be ' expect: <message>"
        return
    fi
    if [ "$(sed -n "2s/^' not-backend: //p" "$src")" = "$backend" ]; then
        echo "skip $name (not on the $backend backend)"
        return 3
    fi
    asyncify "$OUT/ff_$base"
    if ! timeout 30 build/qbooster ${QB_FLAGS[@]+"${QB_FLAGS[@]}"} ${LISTARG[@]+"${LISTARG[@]}"} "$src" -o "$OUT/ff_$base.c" 2>"$OUT/ff_$base.qbooster.log"; then
        report_fail "$name" "qbooster: $(head -n 3 "$OUT/ff_$base.qbooster.log")"
        return
    fi
    one_file "$name" "$OUT/ff_$base.c" && return 4
    local LIBS=$LIBS_NOHTTP
    cc_cmd "$OUT/ff_$base" "$OUT/ff_$base.c"
    if ! timeout 120 "${CCCMD[@]}" >"$OUT/ff_$base.cc.log" 2>&1 || [ -s "$OUT/ff_$base.cc.log" ]; then
        report_fail "$name" "C compile failed or warned (${OUT#"$ROOT"/}/ff_$base.cc.log)"
        return
    fi
    rm -rf "$OUT/run/ff_$base" && mkdir -p "$OUT/run/ff_$base"
    (cd "$OUT/run/ff_$base" && timeout "$RUN_TIMEOUT" ${RUN[@]+"${RUN[@]}"} "$OUT/ff_$base" </dev/null) 2>"$OUT/ff_$base.stderr" | head -c "$MAX_OUTPUT" >/dev/null
    status=${PIPESTATUS[0]}
    got=$(head -n 1 "$OUT/ff_$base.stderr")
    if [ "$status" -eq 1 ] && [ "$got" = "$want" ]; then
        echo "pass $name"
        return 0
    fi
    report_fail "$name" "expected exit 1 and '$want', got exit $status and '$got'"
}

# Tasks are "KIND NAME" with KIND main, error or failfast; NAME is what the
# summary lists.
tasks=()
if [ $# -gt 0 ]; then
    for name in "$@"; do tasks+=("main $name"); done
else
    for f in conformance/*.bas; do
        [ -f "$f" ] && tasks+=("main $(basename "$f" .bas)")
    done
    for f in conformance/errors/*.bas; do
        [ -f "$f" ] && tasks+=("error errors/$(basename "$f" .bas)")
    done
    for f in conformance/failfast/*.bas; do
        [ -f "$f" ] && tasks+=("failfast failfast/$(basename "$f" .bas)")
    done
fi

run_task() { # KIND NAME
    case $1 in
    main) case_main "$2" ;;
    error) case_error "conformance/$2.bas" ;;
    failfast) case_failfast "conformance/$2.bas" ;;
    esac
}

RES="$OUT/results"
rm -rf "$RES" && mkdir -p "$RES"
trap 'kill $(jobs -p) 2>/dev/null; exit 130' INT TERM

pass=0
fail=0
skip=0
onefile=0
failed_names=()
skipped_names=()
pids=()

collect() { # INDEX: wait for task INDEX, print its lines and count its result
    local i=$1 st
    wait "${pids[$i]}"
    cat "$RES/$i.out"
    st=$(cat "$RES/$i.st" 2>/dev/null || echo 1)
    case $st in
    0) pass=$((pass + 1)) ;;
    3) skip=$((skip + 1)); skipped_names+=("${tasks[$i]#* }") ;;
    4) onefile=$((onefile + 1)) ;;
    *) fail=$((fail + 1)); failed_names+=("${tasks[$i]#* }") ;;
    esac
}

n=${#tasks[@]}
next=0
i=0
while [ "$i" -lt "$n" ]; do
    # shellcheck disable=SC2086
    (run_task ${tasks[$i]} >"$RES/$i.out" 2>&1; echo $? >"$RES/$i.st") &
    pids[$i]=$!
    i=$((i + 1))
    if [ $((i - next)) -ge "$JOBS" ]; then
        collect "$next"
        next=$((next + 1))
    fi
done
while [ "$next" -lt "$n" ]; do
    collect "$next"
    next=$((next + 1))
done

if [ $# -eq 0 ]; then
    pending=$(find conformance/pending -maxdepth 1 -name '*.bas' 2>/dev/null | wc -l)
    echo "conformance: $pending pending case(s) not run (make rt-test runs those with a runtime driver; ADR-0004)"
fi
notsplit=
[ "$SPLIT" = 0 ] || notsplit=", $onefile not split"
echo "conformance: $pass passed, $fail failed, $skip skipped$notsplit"
[ "$skip" -eq 0 ] || echo "skipped: ${skipped_names[*]}"
if [ "$fail" -gt 0 ]; then
    echo "failed: ${failed_names[*]}"
    exit 1
fi
