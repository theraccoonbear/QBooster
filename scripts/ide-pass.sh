#!/usr/bin/env bash
# The measurement of #790, not for main: how long the QB64-PE IDE needs for its own pass over its own source, from
# F5 to the make command, and where the time goes.
#
# usage: scripts/ide-pass.sh native-build            the IDE built by qbooster with the headless backend, -O2 and -O0;
#                                                    the sdl2 one shows no window while a program computes (#721)
#        scripts/ide-pass.sh native NAME [profile]   qb64pe in an X server of its own, O2 or O0
#        scripts/ide-pass.sh page-build              the IDE's page with names in the module; needs
#                                                    scripts/ide-in-page.sh prepare
#        scripts/ide-pass.sh page [profile]          the page as scripts/ide-in-page.sh prepare or use left it
#
# Prints times, sizes and names of functions, never a line of the source or of the C (#708).
set -uo pipefail

ROOT=$(cd "$(dirname "$0")/.." && pwd -P)
OUT=$ROOT/build/ide-pass SITE=$ROOT/build/ide-in-page/site QB=/opt/qb64pe
CHROME=${QBOOSTER_CHROME:-/opt/emsdk/chrome/chrome-headless-shell}
die() { echo "ide-pass: $*" >&2; exit 2; }
cd "$ROOT" || exit 2
[ $# -ge 1 ] || die "usage: see the head of $0"
step=$1
shift
mkdir -p "$OUT" || exit 2
now() { echo $((${EPOCHREALTIME/./} / 1000)); }

case $step in
native-build)
    make -s BACKEND=headless all >"$OUT/make.log" 2>&1 </dev/null || die "make failed"
    timeout 300 cc -std=c99 -Wall -Wextra -o "$OUT/xinject" scripts/xinject.c -lX11 -l:libXtst.so.6 </dev/null || die "no xinject"
    timeout 300 cc -std=c99 -Wall -Wextra -O2 -shared -fPIC -o "$OUT/sampler.so" scripts/ide-pass-sampler.c </dev/null || die "no sampler"
    # as scripts/web-ide.sh makes them for the page
    rm -rf "$OUT/tree" && mkdir -p "$OUT/tree/internal" && node scripts/web-ide-source.mjs "$QB/source" "$OUT/tree/source" && cp -r "$QB/internal/support" "$OUT/tree/internal/" || die "no copy of the source"
    sed -e 's/^UseGuiDialogs=True/UseGuiDialogs=False/' -e 's/^\(ExeToSourceFolder\|WhiteListQB64\)FirstTimeMsg=False/\1FirstTimeMsg=True/' "$QB/settings/config.ini" >"$OUT/config.ini" || exit 2
    rm -rf "$OUT/c" && mkdir -p "$OUT/c" && (cd "$OUT/tree/source" && timeout 900 "$ROOT/build/qbooster" qb64pe.bas -o "$OUT/c/qb64pe.c") </dev/null >"$OUT/qbooster.log" 2>&1 || die "qbooster failed"
    for o in "${1:-O2}"; do
        start=$(now)
        # shellcheck disable=SC2046
        mkdir -p "$OUT/obj-$o"
        timeout 1800 scripts/cc-program.sh --objdir "$OUT/obj-$o" "$OUT/$o" "$OUT/c/qb64pe.c" cc $(make --no-print-directory -s BACKEND=headless print-cflags) -O2 -Iruntime/core \
            -- $(make --no-print-directory -s BACKEND=headless print-libs) </dev/null >"$OUT/cc-$o.log" 2>&1
        [ -x "$OUT/$o" ] || die "the C did not compile at -$o"
        echo "native $o, $(cat "$OUT"/c/*.c | grep -oE 'qbrt_(str|arr)_pin[(]' | wc -l) places that pin an element: $(stat -c %s "$OUT/$o") bytes, $(($(now) - start)) ms to compile"
    done
    ;;
variant)
    # the -O2 program with another build of runtime/core/qbrt_string.c: NAME FLAG...
    name=$1
    shift
    # shellcheck disable=SC2046
    timeout 300 cc $(make --no-print-directory -s BACKEND=headless print-cflags) "$@" -Iruntime/core -c -o "$OUT/$name.string.o" runtime/core/qbrt_string.c </dev/null || die "qbrt_string.c did not compile"
    # shellcheck disable=SC2046
    timeout 300 cc $(make --no-print-directory -s BACKEND=headless print-cflags) "$@" -Iruntime/core -c -o "$OUT/$name.array.o" runtime/core/qbrt_array.c </dev/null || die "qbrt_array.c did not compile"
    # shellcheck disable=SC2046
    timeout 600 cc -o "$OUT/$name" "$OUT/obj-O2"/*.o "$OUT/$name.string.o" "$OUT/$name.array.o" $(make --no-print-directory -s BACKEND=headless print-libs) </dev/null >"$OUT/link-$name.log" 2>&1 || die "no link of $name"
    ;;
page-variant)
    # the same for the page: NAME FLAG...
    name=$1
    shift
    mkdir -p "$OUT/page-$name" || exit 2
    libs=$(make --no-print-directory -s TARGET=wasm BACKEND=browser WASM=jspi print-libs)
    cflags=$(make --no-print-directory -s TARGET=wasm BACKEND=browser print-cflags)
    # shellcheck disable=SC2086
    timeout 300 emcc $cflags "$@" -Iruntime/core -c -o "$OUT/page-$name/string.o" runtime/core/qbrt_string.c </dev/null || die "qbrt_string.c did not compile"
    # shellcheck disable=SC2086
    timeout 1800 emcc $cflags -o "$OUT/page-$name/qb64pe.js" build/web-ide/new.obj/obj-jspi/*.o "$OUT/page-$name/string.o" $libs --profiling-funcs </dev/null >"$OUT/link.log" 2>&1 || die "the link failed"
    cp "$OUT/page-$name/qb64pe.js" "$OUT/page-$name/qb64pe.wasm" "$SITE/ide/jspi/" || exit 2
    echo "page -O2, $name: $(stat -c %s "$OUT/page-$name/qb64pe.wasm") bytes"
    ;;
runtime)
    # base: REDIM _PRESERVE as in #792, for all builds from now on; fixed: as in the pull request of #795
    git checkout -q runtime/core/qbrt_array.c || exit 2
    [ "$1" = fixed ] || sed -i '1i #define OLD_PRESERVE' runtime/core/qbrt_array.c || exit 2
    echo "runtime $1: $(sha256sum runtime/core/qbrt_array.c | cut -c1-12)"
    ;;
qb64pe-names)
    # the release's own binary has no names: the same source compiled the same way, the names kept
    rm -rf "$OUT/install" && cp -r "$QB" "$OUT/install" || exit 2
    start=$(now)
    (cd "$OUT/install" && timeout 2400 ./qb64pe -x -q -f:StripDebugSymbols=false "$OUT/install/source/qb64pe.bas" -o "$OUT/qb64pe") </dev/null >"$OUT/qb64pe-names.log" 2>&1
    [ -x "$OUT/qb64pe" ] || die "qb64pe did not compile itself"
    echo "qb64pe with names: $(stat -c %s "$OUT/qb64pe") bytes, $(($(now) - start)) ms to compile"
    ;;
native)
    name=$1 dir=$OUT/run-$1
    rm -rf "$dir" && cp -r "$QB" "$dir" || exit 2
    cp "$OUT/config.ini" "$dir/settings/config.ini" && rm -f "$dir/settings/undo.bin" "$dir/internal/temp/tempfoldersearch.bin" || exit 2
    exe=$OUT/$name
    [ -x "$exe" ] || exe=$QB/qb64pe
    cp "$exe" "$dir/qb64pe" || exit 2
    # the first make ends the pass
    mkdir -p "$dir/bin" && printf '#!/bin/sh\necho made >>"%s/made"\nexit 1\n' "$dir" >"$dir/bin/make" && chmod +x "$dir/bin/make" || exit 2
    printf 'wait settings/undo.bin\ntap F5\n' >"$dir/keys.txt"
    env=()
    [ "${2:-}" != profile ] || env=(LD_PRELOAD="$OUT/sampler.so" PASS_PROFILE="$OUT/$name.samples")
    rm -f "$OUT/$name.samples"
    start=$(now)
    if [ "$name" = qb64pe ]; then
    (cd "$dir" && PATH=$dir/bin:$PATH XINJECT_WAIT_SECS=120 timeout -k 5 1200 xvfb-run -a -s "-screen 0 1280x1024x24" "$OUT/xinject" keys.txt -- \
        env ${env[@]+"${env[@]}"} ./qb64pe "$OUT/tree/source/qb64pe.bas") </dev/null >"$OUT/$name.log" 2>&1 &
    else
    (cd "$dir" && PATH=$dir/bin:$PATH QBRT_INPUT=keys.txt exec \
        env ${env[@]+"${env[@]}"} ./qb64pe "$OUT/tree/source/qb64pe.bas") </dev/null >"$OUT/$name.log" 2>&1 &
    fi
    job=$!
    cpu() { awk '{ sub(/.*\) /, ""); print ($12 + $13) * 10 }' "/proc/$pid/stat" 2>/dev/null; }
    until [ -s "$dir/settings/undo.bin" ]; do
        kill -0 $job 2>/dev/null || die "$name ended before it had loaded the source"
        sleep 0.02
    done
    # not a child of its own that is about to run a SHELL command
    pid=$job
    [ "$name" != qb64pe ] || for p in $(grep -lx qb64pe /proc/[0-9]*/comm 2>/dev/null | cut -d/ -f3); do
        [ "$(cat "/proc/$(awk '/^PPid/ { print $2 }' "/proc/$p/status")/comm")" != xinject ] || pid=$p
    done
    [ -n "$pid" ] || die "no process of $name"
    opened=$(now) cpu0=$(cpu)
    [ "${2:-}" != profile ] || kill -USR1 "$pid"
    until [ -s "$dir/made" ]; do
        kill -0 "$pid" 2>/dev/null || {
            wait $job
            echo "status $?; $(($(now) - opened)) ms after the source was loaded; $(wc -c <"$OUT/$name.log") bytes in its log"
            grep -oE '^(xinject|qbrt|Unhandled|Illegal|Segmentation|double free|malloc|free)[A-Za-z0-9 #:.,()_-]{0,80}' "$OUT/$name.log" | head -n 5
            die "$name ended during the pass"
        }
        [ $(($(now) - opened)) -lt 1100000 ] || die "$name: no make in 1100 s"
        sleep 0.02
    done
    end=$(now) cpu1=$(cpu)
    echo "native $name ${2:-}: source loaded after $((opened - start)) ms, make $((end - opened)) ms later, processor time $((cpu1 - cpu0)) ms, peak $(awk '/VmHWM/ { print int($2 / 1024) }' "/proc/$pid/status") MB"
    if [ "${2:-}" = profile ]; then
        kill -USR2 "$pid"
        until [ "$(tail -n 1 "$OUT/$name.samples" 2>/dev/null)" = end ]; do
            kill -0 "$pid" 2>/dev/null || die "$name ended before it wrote its samples"
            sleep 0.1
        done
    fi
    kill -KILL "$pid"
    wait $job 2>/dev/null
    [ "${2:-}" != profile ] || timeout 600 node scripts/ide-pass.mjs native "$OUT/$name.samples" "$exe" </dev/null
    ;;
page-build)
    # the same objects linked again, the names kept
    libs=$(make --no-print-directory -s TARGET=wasm BACKEND=browser WASM=jspi print-libs)
    cflags=$(make --no-print-directory -s TARGET=wasm BACKEND=browser print-cflags)
    # shellcheck disable=SC2086
    timeout 1800 emcc $cflags -o "$OUT/qb64pe.js" build/web-ide/new.obj/obj-jspi/*.o $libs --profiling-funcs </dev/null >"$OUT/link.log" 2>&1 || die "the link failed"
    cp "$OUT/qb64pe.js" "$OUT/qb64pe.wasm" "$SITE/ide/jspi/" || exit 2
    echo "page -O2 with names: $(stat -c %s "$OUT/qb64pe.wasm") bytes; without: $(stat -c %s build/web-ide/page/jspi/qb64pe.wasm) bytes"
    # the page's own builds keep the names too
    for d in "$SITE/run" "$SITE/ide/run"; do
        timeout 60 node scripts/ide-pass.mjs keep-names "$d" </dev/null || die "cannot change the kit of $d"
    done
    ;;
page)
    python3 scripts/web-serve.py --port 0 "$SITE" >"$OUT/server.txt" 2>"$OUT/server.err" </dev/null &
    server=$!
    trap 'kill $server 2>/dev/null' EXIT
    for _ in $(seq 100); do
        [ -s "$OUT/server.txt" ] && break
        sleep 0.1
    done
    base=$(head -n 1 "$OUT/server.txt")
    timeout 1200 node scripts/ide-pass.mjs page "$@" --chrome "$CHROME" --url "${base}ide/" --slow 30 </dev/null
    ;;
*) die "no step $step" ;;
esac
