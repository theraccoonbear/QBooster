#!/usr/bin/env bash
# _CLIPBOARD$ between two programs through the X11 clipboard (docs/adr/1709-*.md).
#
#   scripts/clipboard-test.sh
#
# Each program of conformance/clipboard-x11/ is built by qb64pe and by
# qbooster's sdl2 backend. scripts/xclip.c, in an X server of the run's own
# (xvfb-run), stands for the other program: it holds a text when the program
# starts, takes the text the program sets, and copies a second one. What the
# program read and what the other program took must be the same bytes for both
# builds, and the bytes that were copied. The texts are plain ones, a UTF-8
# one, bytes that are not UTF-8, a NUL byte, long ones, long ones handed over in
# pieces (INCR), and a clipboard that holds no text. SDL 2 differs in two ways
# (#751), which are checked as they are: the other program takes a text up to its
# first NUL byte, and pieces are either all read or not read at all.
#
# It needs what the dev image holds (qb64pe, xvfb-run, the X11 and SDL2
# headers): scripts/dev.sh scripts/clipboard-test.sh. It never runs on the
# caller's own X server, whose clipboard it would change. The files of a run are
# in build/clipboard/PROGRAM-TEXT/{oracle,prog}.
# Environment: QB64PE (default qb64pe on PATH), CC, QBOOSTER_XVFB_RUN.
set -uo pipefail

ROOT=$(cd "$(dirname "$0")/.." && pwd -P)
cd "$ROOT" || exit 2
OUT="$ROOT/build/clipboard"
QB64PE=${QB64PE:-$(command -v qb64pe || true)}
XVFB_RUN=${QBOOSTER_XVFB_RUN:-xvfb-run}
if [ -z "$QB64PE" ] || [ ! -x "$QB64PE" ] || ! command -v "$XVFB_RUN" >/dev/null 2>&1; then
    echo "clipboard-test: needs qb64pe and $XVFB_RUN (run it in the dev image: scripts/dev.sh scripts/clipboard-test.sh)" >&2
    exit 2
fi
rm -rf "$OUT" && mkdir -p "$OUT/texts"

BUILD=build/sdl2
if ! timeout 900 make --no-print-directory -s BACKEND=sdl2 BUILD="$BUILD" all >"$OUT/make.log" 2>&1; then
    tail -n 30 "$OUT/make.log"
    echo "clipboard-test: sdl2 build failed"
    exit 2
fi
CC=${CC:-$(make --no-print-directory -s BACKEND=sdl2 BUILD="$BUILD" print-cc)}
CFLAGS=$(make --no-print-directory -s BACKEND=sdl2 BUILD="$BUILD" print-cflags)
LIBS=$(make --no-print-directory -s BACKEND=sdl2 BUILD="$BUILD" print-libs)
if ! timeout 120 "$CC" -std=c99 -Wall -Wextra -Werror -o "$OUT/xclip" scripts/xclip.c -lX11 </dev/null; then
    echo "clipboard-test: cannot build scripts/xclip.c"
    exit 2
fi

# TEXT-{first,set,second}: what the other program holds, the program sets, the other program copies
text() { # NAME FIRST SET SECOND
    printf "$2" >"$OUT/texts/$1-first"
    printf "$3" >"$OUT/texts/$1-set"
    printf "$4" >"$OUT/texts/$1-second"
}
text plain 'from outside' 'from the program' 'a second copy'
text lines 'one\r\ntwo\tthree\n' '\nfour\r\n' 'five\n\n'
text utf8 'caf\303\251 \342\202\254' '\360\237\230\200 na\303\257ve' '\316\251'
text bytes '\377\200\001x' '\001\002\376\245' '\200'
text nul 'ab\000cd' 'ef\000gh' 'i\000'
text notext 'unused' 'kept text' 'unused'
yes 'a line of a long text' | head -c 300000 >"$OUT/texts/long-first"
yes 'the program sets this' | head -c 700000 >"$OUT/texts/long-set"
yes 'and a second long one' | head -c 1500000 >"$OUT/texts/long-second"
for part in first set second; do
    cp "$OUT/texts/long-$part" "$OUT/texts/pieces-$part"
done

fail=0
run_side() { # DIR TEXT FLAGS EXE
    local dir=$1 text=$2 flags=$3 exe=$4 status
    mkdir -p "$dir"
    cp "$exe" "$dir/prog"
    cp "$OUT/texts/$text-set" "$dir/set.bin"
    # shellcheck disable=SC2086
    (cd "$dir" && SDL_VIDEODRIVER=x11 SDL_AUDIODRIVER=dummy QBRT_WINDOW_REQUIRED=1 \
        timeout 90 "$XVFB_RUN" -a -s "-screen 0 1280x1024x24" "$OUT/xclip" $flags "$OUT/texts/$text-first" \
        "$OUT/texts/$text-second" taken.bin ready done -- ./prog) </dev/null >"$dir/stdout.txt" 2>"$dir/stderr.txt"
    status=$?
    rm -f "$dir/prog"
    [ "$status" -eq 0 ] || echo "exit $status: $(grep '^xclip:' "$dir/stderr.txt" | head -n 1)"
}

for src in conformance/clipboard-x11/*.bas; do
    name=$(basename "$src" .bas)
    base="$OUT/$name-build"
    mkdir -p "$base"
    if ! QB64PE="$QB64PE" scripts/with-qb64pe-lock.sh timeout 300 "$QB64PE" -x -q -m "$src" -o "$base/oracle" \
        </dev/null >"$base/qb64pe.log" 2>&1 || [ ! -x "$base/oracle" ]; then
        echo "FAIL $name: qb64pe compile failed"
        tail -n 5 "$base/qb64pe.log"
        fail=$((fail + 1))
        continue
    fi
    # shellcheck disable=SC2086
    if ! timeout 60 build/qbooster "$src" -o "$base/prog.c" </dev/null >"$base/qbooster.log" 2>&1 ||
        ! timeout 300 "$CC" $CFLAGS -Iruntime/core -o "$base/prog" "$base/prog.c" $LIBS </dev/null >>"$base/qbooster.log" 2>&1; then
        echo "FAIL $name: qbooster build failed"
        tail -n 8 "$base/qbooster.log"
        fail=$((fail + 1))
        continue
    fi
    for text in plain lines utf8 bytes nul long pieces notext; do
        dir="$OUT/$name-$text"
        flags=
        [ "$text" = pieces ] && flags=-i
        [ "$text" = notext ] && flags=-n
        m1=$(run_side "$dir/oracle" "$text" "$flags" "$base/oracle")
        m2=$(run_side "$dir/prog" "$text" "$flags" "$base/prog")
        bad=
        for f in got-first.bin got-own.bin got-second.bin taken.bin; do
            case $text-$f in
            nul-taken.bin)
                [ "$(cat "$dir/prog/$f")" = ef ] || bad="$bad $f is not the text up to its NUL byte"
                continue
                ;;
            pieces-got-first.bin)
                [ -f "$dir/prog/$f" ] && [ ! -s "$dir/prog/$f" ] && continue
                ;;
            pieces-got-second.bin)
                cmp -s "$OUT/texts/pieces-set" "$dir/prog/$f" && continue
                ;;
            esac
            cmp -s "$dir/oracle/$f" "$dir/prog/$f" || bad="$bad $f ($(wc -c <"$dir/oracle/$f" 2>/dev/null) bytes with qb64pe, $(wc -c <"$dir/prog/$f" 2>/dev/null) here)"
        done
        if [ "$text" = pieces ]; then
            cmp -s "$OUT/texts/$text-set" "$dir/prog/taken.bin" || bad="$bad program's text not taken"
        elif [ "$text" != nul ] && [ "$text" != notext ]; then
            cmp -s "$OUT/texts/$text-first" "$dir/prog/got-first.bin" || bad="$bad first text not read"
            cmp -s "$OUT/texts/$text-set" "$dir/prog/taken.bin" || bad="$bad program's text not taken"
            cmp -s "$OUT/texts/$text-second" "$dir/prog/got-second.bin" || bad="$bad second text not read"
        fi
        if [ -n "$m1$m2$bad" ]; then
            echo "FAIL $name $text:${m1:+ qb64pe $m1}${m2:+ qbooster $m2}$bad"
            fail=$((fail + 1))
        else
            echo "ok   $name $text (read $(wc -c <"$dir/prog/got-first.bin") and $(wc -c <"$dir/prog/got-second.bin") bytes, gave $(wc -c <"$dir/prog/taken.bin"))"
        fi
    done
done

if [ "$fail" -ne 0 ]; then
    echo "clipboard-test: $fail failed"
    exit 1
fi
echo "clipboard-test: all passed"
