#!/usr/bin/env bash
# The dialogs of the sdl2 backend on macOS (docs/adr/1710-*.md), without opening
# one:
#
#   scripts/dialog-osascript-test.sh
#
#   1. The script of runtime/backends/sdl2/dialogs_osascript.h compiles (osacompile).
#   2. osascript hands arguments to a script unchanged, ones with quotes, newlines
#      and leading dashes too, after a first one that is no option.
#   3. conformance/dialog-tools/answers.bas with scripts/dialog-standin.sh in the
#      place of osascript: the program's results are the ones qb64pe gives
#      (runtime/tests/dialogs/result.txt, checked by scripts/dialog-test.sh), the
#      arguments the ones in runtime/tests/dialogs/osascript.args.
# The files of a run are in build/dialogs-osascript/.
set -uo pipefail

ROOT=$(cd "$(dirname "$0")/.." && pwd -P)
cd "$ROOT" || exit 2
OUT="$ROOT/build/dialogs-osascript"
. scripts/dialog-lib.sh
if [ "$(uname -s)" != Darwin ]; then
    echo "dialog-osascript-test: needs macOS" >&2
    exit 2
fi
rm -rf "$OUT" && mkdir -p "$OUT"
CC=${CC:-$(make --no-print-directory -s BACKEND=sdl2 print-cc)}
CFLAGS=$(make --no-print-directory -s BACKEND=sdl2 print-cflags)
LIBS=$(make --no-print-directory -s BACKEND=sdl2 print-libs)

fail=0
verdict() { # NAME PROBLEM
    if [ -n "$2" ]; then
        echo "FAIL $1: $2"
        fail=$((fail + 1))
    else
        echo "ok   $1"
    fi
}

"$CC" -std=c99 -Wall -Wextra -Werror -Iruntime/backends/sdl2 -o "$OUT/print-script" runtime/tests/dialogs/print_script.c || exit 2
"$OUT/print-script" >"$OUT/dialog.applescript"
verdict "the script compiles" "$(osacompile -o "$OUT/dialog.scpt" "$OUT/dialog.applescript" 2>&1 </dev/null || echo "status $?")"

args=(input "a \"b\" 'c' \$(touch pwned) \\n" $'--help\n-second line' "-e" "")
echo_script=$'on run argv\nset AppleScript\'s text item delimiters to "|"\nreturn argv as text\nend run\n'
got=$(osascript -e "$echo_script" "${args[@]}" </dev/null 2>&1)
want=$(IFS='|' && echo "${args[*]}")
verdict "osascript hands the arguments on unchanged" "$([ "$got" = "$want" ] || printf 'got %s, want %s' "$got" "$want")"

make --no-print-directory -s BACKEND=sdl2 all >"$OUT/make.log" 2>&1 || { tail -n 20 "$OUT/make.log"; exit 2; }
# shellcheck disable=SC2086
if ! build/qbooster conformance/dialog-tools/answers.bas -o "$OUT/answers.c" ||
    ! "$CC" $CFLAGS -Iruntime/core -o "$OUT/answers.prog" "$OUT/answers.c" $LIBS; then
    echo "dialog-osascript-test: cannot build answers.bas"
    exit 2
fi
dialog_setup mac "$OUT/answers.prog" osascript
dialog_answers mac osascript
(cd "$OUT/mac/work" && env -u SDL_VIDEODRIVER SDL_AUDIODRIVER=dummy QBOOSTER_DIALOG_DIR="$OUT/mac/calls" \
    "$ROOT/scripts/run-limited.sh" 60 "$OUT/mac/hang" -- /usr/bin/env PATH="$OUT/mac/bin" ./prog) </dev/null >"$OUT/mac/stdout.txt" 2>"$OUT/mac/stderr.txt"
status=$?
verdict "the program's results are qb64pe's" "$([ "$status" -eq 0 ] || echo "exit $status: $(head -n 3 "$OUT/mac/stderr.txt")")$(diff runtime/tests/dialogs/result.txt <(dialog_result mac) | head -n 10)"
"$OUT/print-script" | tr '\n' '\001' | sed "s/\\\\/&&/g; s/$(printf '\001')/\\\\n/g" >"$OUT/script.line"
dialog_args mac | awk -v script="$OUT/script.line" 'BEGIN { getline line <script; close(script); } $0 == line { print "SCRIPT"; next } { print }' >"$OUT/osascript.args"
verdict "the arguments" "$(diff runtime/tests/dialogs/osascript.args "$OUT/osascript.args" | head -n 10)"
verdict "no file of the program is open in the tool" "$(dialog_open_files mac)"
verdict "no string ran as a command" "$(find "$OUT" -name 'pwned*' | head -n 3)"

if [ "$fail" -ne 0 ]; then
    echo "dialog-osascript-test: $fail failed"
    exit 1
fi
echo "dialog-osascript-test: all passed"
