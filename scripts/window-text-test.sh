#!/usr/bin/env bash
# A text page is drawn in the window as qb64pe draws it (docs/adr/1655-*.md).
# Each program of conformance/window-text/ is built by qb64pe and by qbooster's
# sdl2 backend; both run under their own Xvfb through scripts/xshot.c, which
# reads the program's window while it waits for a file, and the pictures they
# show must be the same set: the same sizes and the same pixels, the cursor's
# and the flash's two phases included (the clock picks the phase, so a program
# is read 30 times over 1.2 s, which holds both phases, and each side keeps one
# picture of each content).
#
#   scripts/window-text-test.sh [-j N] [NAME...]   every program, or the named ones
#
# Without a NAME, or by their names, it also builds and runs the C programs of
# runtime/tests/window/ under SDL's dummy driver, without qb64pe: sdl_place
# (_SCREENMOVE around a window's frame and in full screen), sdl_resize (the
# window's size and a window manager that insists on another, docs/adr/1701-*.md)
# and late_sleep (INPUT's last picture when a sleep comes back late).
#
# A program writes the file "ready" when its screen is drawn and waits for the
# file "done" (xshot makes it once the pictures are taken) before SYSTEM. Its
# second line may be "' args: A | B | C": the program then runs once for each
# of the words, which it reads as COMMAND$. A line "' xshot: FLAGS" among the
# first four gives xshot flags (-k: the program waits in END and is ended; -b:
# the window gets no backing store, see scripts/xshot.c).
# The window's title, which xshot reads as well (-t), must be the same in both.
# So must its icon property (-I): none in both, since libqb sets an icon only on
# Windows. A program with a line "' icon: yes" among the first four calls _ICON
# and writes its expected icon to the file icon-expected.txt (the width and
# height, then each pixel as 8 hex digits ARGB, one per line); qb64pe's window
# must then still have none, and the sdl2 window exactly that icon.
# A program with a line "' place: yes" among the first four moves its window
# (_SCREENMOVE): the window's place on the root window (-p) must be the same in
# both. Without the line it is not compared: each opens where its library puts it.
# A program with a line "' tolerance: N" among the first four shows one picture, whose
# colour values may differ by at most N of 255: a filtered picture is not rounded alike
# by two programs (resize_smooth).
# So must the number of times it asked to be minimised (-m, _SCREENICON).
# A program with "'> " lines is typed to: scripts/xinject.c, between xshot and the
# program, plays them as in an input case (docs/adr/1055-*.md).
# WINDOW_TEXT_BUILD is qb64pe or qbooster in the program's environment, for one that
# must ask qb64pe for a picture which qbooster has to show by itself (input_after).
# A mismatch prints both lists of pictures (hash, size, reads). N runs
# (a program with one of its words, both builds) go at once; the default is the
# number of CPUs, at most 4.
#
# It needs what the dev image holds (qb64pe, xvfb-run, the X11 and SDL2
# headers): scripts/dev.sh scripts/window-text-test.sh. The pictures are in
# build/window-text/NAME-WORD/{oracle,prog}/pics (binary PPM).
# Environment: QB64PE (default qb64pe on PATH), CC, QBOOSTER_RUN_TIMEOUT
# (seconds per program run, default 60), XSHOT_FLAGS (default -n 30 -i 40).
set -uo pipefail

ROOT=$(cd "$(dirname "$0")/.." && pwd -P)
cd "$ROOT" || exit 2
OUT="$ROOT/build/window-text"
QB64PE=${QB64PE:-$(command -v qb64pe || true)}
XVFB_RUN=${QBOOSTER_XVFB_RUN:-xvfb-run}
SHOT_FLAGS=${XSHOT_FLAGS:--n 30 -i 40}
RUN_LIMIT=${QBOOSTER_RUN_TIMEOUT:-60}
JOBS=$(nproc 2>/dev/null || echo 2)
[ "$JOBS" -gt 4 ] && JOBS=4

if [ "${1:-}" = "-j" ]; then
    JOBS=${2:?usage: window-text-test.sh [-j N] [NAME...]}
    shift 2
fi
if [ -z "$QB64PE" ] || [ ! -x "$QB64PE" ]; then
    echo "window-text-test: qb64pe not found; set QB64PE" >&2
    exit 2
fi
if ! command -v "$XVFB_RUN" >/dev/null 2>&1; then
    echo "window-text-test: $XVFB_RUN not found (run it in the dev image: scripts/dev.sh scripts/window-text-test.sh)" >&2
    exit 2
fi

mkdir -p "$OUT"
BUILD=build/sdl2
timeout 900 make --no-print-directory -s BACKEND=sdl2 BUILD="$BUILD" all >"$OUT/make.log" 2>&1 || {
    tail -n 30 "$OUT/make.log"
    echo "window-text-test: sdl2 build failed"
    exit 2
}
CC=${CC:-$(make --no-print-directory -s BACKEND=sdl2 BUILD="$BUILD" print-cc)}
CFLAGS=$(make --no-print-directory -s BACKEND=sdl2 BUILD="$BUILD" print-cflags)
LIBS=$(make --no-print-directory -s BACKEND=sdl2 BUILD="$BUILD" print-libs)
QBOOSTER="$ROOT/$BUILD/../qbooster"
[ -x "$QBOOSTER" ] || QBOOSTER="$ROOT/build/qbooster"
timeout 120 "$CC" -std=c99 -Wall -Wextra -o "$OUT/xshot" scripts/xshot.c -lX11 </dev/null >"$OUT/xshot.log" 2>&1 || {
    cat "$OUT/xshot.log"
    echo "window-text-test: cannot build scripts/xshot.c"
    exit 2
}

# scripts/xinject.c's X test library is in the dev image without its header and development link
timeout 120 "$CC" -std=c99 -Wall -Wextra -o "$OUT/xinject" scripts/xinject.c -lX11 -l:libXtst.so.6 </dev/null >"$OUT/xinject.log" 2>&1 || {
    cat "$OUT/xinject.log"
    echo "window-text-test: cannot build scripts/xinject.c"
    exit 2
}

drivers=()
if [ $# -gt 0 ]; then
    names=()
    for n in "$@"; do
        case $n in sdl_place | sdl_resize | late_sleep) drivers+=("$n") ;; *) names+=("$n") ;; esac
    done
else
    drivers=(sdl_place sdl_resize late_sleep)
    names=()
    for f in conformance/window-text/*.bas; do
        n=${f##*/}
        names+=("${n%.bas}")
    done
fi

# run_side DIR XFLAGS ARG: the pictures of the program DIR/prog into DIR/pics and DIR/shots.txt; 0 when it was read
run_side() {
    local dir=$1 xflags=$2 arg=$3 status inject=() build=qbooster
    [ "${dir##*/}" = oracle ] && build=qb64pe
    mkdir -p "$dir/pics"
    rm -f "$dir/ready" "$dir/done"
    [ -s "$OUT/$name-build/input.txt" ] && inject=("$OUT/xinject" "$OUT/$name-build/input.txt" --)
    (
        cd "$dir" || exit 2
        # a $RESIZE:STRETCH window opens at the screen's size, as qb64pe's does (docs/adr/1054-*.md)
        export SDL_VIDEODRIVER=x11 SDL_AUDIODRIVER=dummy QBRT_WINDOW_REQUIRED=1 QBRT_WINDOW_ENLARGE=0 WINDOW_TEXT_BUILD=$build
        # shellcheck disable=SC2086
        timeout "$RUN_LIMIT" "$XVFB_RUN" -a -s "-screen 0 1280x1024x24" \
            "$OUT/xshot" $SHOT_FLAGS $xflags -t "$dir/title.txt" -I "$dir/icon.txt" -p "$dir/place.txt" -m "$dir/minimise.txt" -o "$dir/pics" -l "$dir/shots.txt" "$dir/ready" "$dir/done" -- ${inject[@]+"${inject[@]}"} "$dir/prog" ${arg:+"$arg"} \
            </dev/null >"$dir/stdout.txt" 2>"$dir/stderr.txt"
    )
    status=$?
    if [ "$status" -ne 0 ]; then
        echo "run ended with status $status: $(grep -v '^ALSA lib\|^MESA\|^libGL' "$dir/stderr.txt" "$dir/stdout.txt" | head -n 3 | tr '\n' ' ')"
        return 1
    fi
    awk '{print $1, $2}' "$dir/shots.txt" >"$dir/set.txt"
    if [ ! -s "$dir/set.txt" ]; then
        echo "showed no picture"
        return 1
    fi
    return 0
}

# near DIR N: 0 when both sides showed one picture, of one size, with no byte more than N apart
near() {
    local a b
    a=("$1"/oracle/pics/*)
    b=("$1"/prog/pics/*)
    [ ${#a[@]} -eq 1 ] && [ ${#b[@]} -eq 1 ] && [ "$(awk '{print $2}' "$1/oracle/set.txt")" = "$(awk '{print $2}' "$1/prog/set.txt")" ] &&
        { cmp -l "${a[0]}" "${b[0]}" 2>&1 || true; } | awk -v n="$2" '
            function dec(o) { return int(o / 100) * 64 + int(o % 100 / 10) * 8 + o % 10 }
            NF != 3 { bad = 1; next }
            { d = dec($2) - dec($3); if (d > n || d < -n) bad = 1 }
            END { exit bad }'
}

# run_arg NAME ARG XFLAGS ICON PLACE TOLERANCE: the verdict of one run of a program, into $OUT/NAME-TAG/verdict.txt
run_arg() {
    local name=$1 arg=$2 xflags=$3 icon=$4 place=$5 tolerance=$6 tag dir r1 r2 m1 m2
    tag=${arg:-run}
    tag=${tag//[^A-Za-z0-9_-]/_}
    dir="$OUT/$name-$tag"
    rm -rf "$dir"
    mkdir -p "$dir/oracle" "$dir/prog"
    cp "$OUT/$name-build/oracle" "$dir/oracle/prog"
    cp "$OUT/$name-build/prog" "$dir/prog/prog"
    run_side "$dir/oracle" "$xflags" "$arg" >"$dir/oracle.msg" &
    r1=$!
    run_side "$dir/prog" "$xflags" "$arg" >"$dir/prog.msg" &
    r2=$!
    wait "$r1"
    wait "$r2"
    m1=$(cat "$dir/oracle.msg")
    m2=$(cat "$dir/prog.msg")
    rm -f "$dir/oracle/prog" "$dir/prog/prog"
    {
        if [ -n "$m1" ] || [ -n "$m2" ]; then
            echo "FAIL $name${arg:+ [$arg]}: qb64pe: ${m1:-read}; qbooster: ${m2:-read}"
        elif ! cmp -s "$dir/oracle/title.txt" "$dir/prog/title.txt"; then
            echo "FAIL $name${arg:+ [$arg]}: the window titles differ: qb64pe '$(head -n 1 "$dir/oracle/title.txt")'; qbooster '$(head -n 1 "$dir/prog/title.txt")'"
        elif [ -n "$icon" ] && [ "$(head -n 1 "$dir/oracle/icon.txt")" != none ]; then
            echo "FAIL $name${arg:+ [$arg]}: qb64pe's window has an icon: $(head -n 1 "$dir/oracle/icon.txt")"
        elif [ -n "$icon" ] && { [ ! -f "$dir/prog/icon-expected.txt" ] || ! tr -d '\r' <"$dir/prog/icon-expected.txt" | cmp -s - "$dir/prog/icon.txt"; }; then
            echo "FAIL $name${arg:+ [$arg]}: the sdl2 window's icon is not the program's: window '$(head -n 1 "$dir/prog/icon.txt")', program '$(head -n 1 "$dir/prog/icon-expected.txt" 2>/dev/null | tr -d '\r')'"
        elif [ -z "$icon" ] && ! cmp -s "$dir/oracle/icon.txt" "$dir/prog/icon.txt"; then
            echo "FAIL $name${arg:+ [$arg]}: the window icons differ: qb64pe '$(head -n 1 "$dir/oracle/icon.txt")'; qbooster '$(head -n 1 "$dir/prog/icon.txt")'"
        elif ! cmp -s "$dir/oracle/minimise.txt" "$dir/prog/minimise.txt"; then
            echo "FAIL $name${arg:+ [$arg]}: asked to be minimised: qb64pe $(cat "$dir/oracle/minimise.txt") times; qbooster $(cat "$dir/prog/minimise.txt") times"
        elif [ -n "$place" ] && ! cmp -s "$dir/oracle/place.txt" "$dir/prog/place.txt"; then
            echo "FAIL $name${arg:+ [$arg]}: the windows' places differ: qb64pe '$(cat "$dir/oracle/place.txt")'; qbooster '$(cat "$dir/prog/place.txt")'"
        elif cmp -s "$dir/oracle/set.txt" "$dir/prog/set.txt" || { [ -n "$tolerance" ] && near "$dir" "$tolerance"; }; then
            echo "ok   $name${arg:+ [$arg]} ($(wc -l <"$dir/oracle/set.txt") pictures, $(awk 'NR==1{print $2}' "$dir/oracle/set.txt"), title '$(head -n 1 "$dir/oracle/title.txt")'${icon:+, icon $(head -n 1 "$dir/prog/icon.txt")}${place:+, at $(cat "$dir/prog/place.txt")}$(grep -vx 0 "$dir/prog/minimise.txt" | sed 's/.*/, minimised &/'))"
        else
            echo "FAIL $name${arg:+ [$arg]}: the windows differ"
            echo "  qb64pe:"
            sed 's/^/    /' "$dir/oracle/shots.txt"
            echo "  qbooster:"
            sed 's/^/    /' "$dir/prog/shots.txt"
        fi
    } >"$dir/verdict.txt"
}

fail=0
for name in ${drivers[@]+"${drivers[@]}"}; do
    dir="$OUT/$name"
    rm -rf "$dir"
    mkdir -p "$dir"
    wrap=()
    [ "$name" = late_sleep ] && wrap=(-Wl,--wrap=qbrt_headless_sleep_ns,--wrap=qbrt_sdl2_op_show)
    if ! timeout 300 "$CC" $CFLAGS $(pkg-config --cflags sdl2) -Iruntime/core -Iruntime/gfx -o "$dir/prog" "runtime/tests/window/$name.c" ${wrap[@]+"${wrap[@]}"} $LIBS \
        </dev/null >"$dir/build.log" 2>&1 || [ -s "$dir/build.log" ]; then
        echo "FAIL $name: build failed or printed output"
        tail -n 20 "$dir/build.log"
        fail=$((fail + 1))
    else
        SDL_VIDEODRIVER=dummy SDL_AUDIODRIVER=dummy timeout "$RUN_LIMIT" "$dir/prog" </dev/null >"$dir/out.txt" 2>"$dir/err.txt"
        if [ $? -eq 0 ] && grep -qx "$name: all passed" "$dir/out.txt"; then
            echo "ok   $name ($(grep -c '^ok ' "$dir/out.txt") checks)"
        else
            echo "FAIL $name"
            cat "$dir/out.txt" "$dir/err.txt" | grep -v '^ok ' | head -n 40
            fail=$((fail + 1))
        fi
    fi
done
verdicts=()
for name in ${names[@]+"${names[@]}"}; do
    src="conformance/window-text/$name.bas"
    if [ ! -f "$src" ]; then
        echo "FAIL $name: no such file $src"
        fail=$((fail + 1))
        continue
    fi
    argline=$(sed -n "2s/^' args: //p" "$src")
    xflags=$(sed -n "1,4s/^' xshot: //p" "$src")
    icon=$(sed -n "1,4s/^' icon: //p" "$src")
    place=$(sed -n "1,4s/^' place: //p" "$src")
    tolerance=$(sed -n "1,4s/^' tolerance: //p" "$src")
    if [ -n "$argline" ]; then
        IFS='|' read -r -a args <<<"$argline"
    else
        args=("")
    fi
    base="$OUT/$name-build"
    rm -rf "$base"
    mkdir -p "$base"
    sed -n "s/^'> //p" "$src" >"$base/input.txt"
    if ! QB64PE="$QB64PE" scripts/with-qb64pe-lock.sh timeout 300 "$QB64PE" -x -q -m "$src" -o "$base/oracle" \
        </dev/null >"$base/qb64pe.log" 2>&1 || [ ! -x "$base/oracle" ]; then
        echo "FAIL $name: qb64pe compile failed"
        tail -n 5 "$base/qb64pe.log"
        fail=$((fail + 1))
        continue
    fi
    if ! timeout 60 "$QBOOSTER" "$src" -o "$base/prog.c" </dev/null >"$base/qbooster.log" 2>&1 ||
        ! timeout 300 "$CC" $CFLAGS -Iruntime/core -Iruntime/gfx -o "$base/prog" "$base/prog.c" $LIBS </dev/null >>"$base/qbooster.log" 2>&1; then
        echo "FAIL $name: qbooster build failed"
        tail -n 8 "$base/qbooster.log"
        fail=$((fail + 1))
        continue
    fi
    for arg in "${args[@]}"; do
        arg=$(echo "$arg" | sed 's/^ *//; s/ *$//')
        tag=${arg:-run}
        tag=${tag//[^A-Za-z0-9_-]/_}
        while [ "$(jobs -r | wc -l)" -ge "$JOBS" ]; do
            wait -n
        done
        run_arg "$name" "$arg" "$xflags" "$icon" "$place" "$tolerance" &
        verdicts+=("$OUT/$name-$tag/verdict.txt")
    done
    wait
    rm -f "$base/oracle" "$base/prog"
done
wait

for v in ${verdicts[@]+"${verdicts[@]}"}; do
    cat "$v"
    grep -q '^FAIL' "$v" && fail=$((fail + 1))
done

if [ "$fail" -ne 0 ]; then
    echo "window-text-test: $fail failed"
    exit 1
fi
echo "window-text-test: all passed"
