#!/usr/bin/env bash
# Regenerate conformance/expected/NAME.txt from qb64pe.
#
# usage: scripts/bless.sh [--pending] [NAME...]
#        scripts/bless.sh --check [--pending] [--all] [NAME...]
#
# For each conformance/NAME.bas (or only the NAMEs given as arguments):
# compile it with qb64pe, run it under a time limit with stdin from /dev/null (or the
# bytes of its "'< " and "'<x " lines, scripts/case-stdin.sh),
# and save its stdout. This is the only way expected output is made; never edit
# conformance/expected/ by hand.
#
# Where cases run: a qb64pe-built program makes its executable's directory its
# current directory at start-up (_CWD$ is the executable's directory,
# _STARTDIR$ the one it was started from). So each case is compiled into its
# own fresh directory, build/bless/run/NAME/NAME (build/bless-check/... with
# --check), which is emptied before every compile; files a case writes land
# there and never reach another case or a later run. Compile logs and captured
# output stay in build/bless/ (or build/bless-check/).
#
# With --pending, work on conformance/pending/NAME.bas instead, writing
# conformance/pending/expected/NAME.txt: cases the runtime is tested against
# (scripts/rt-test.sh) before qbooster can compile them. With no NAMEs,
# --pending covers every pending case.
#
# With --check, nothing is written to conformance/expected/: each case is
# re-run and compared with the committed file, and the exit status is non-zero
# if any differ (used by the oracle workflow). With NAMEs, exactly those are
# checked. With no NAMEs, --check covers conformance/ and conformance/pending/
# (only pending/ with --pending), but selects only the cases whose inputs
# changed relative to the merge base of HEAD with origin/main, including
# uncommitted and untracked files. A case's inputs are its .bas, every file it
# $INCLUDEs (recursively, resolved as the compiler resolves them, from either
# candidate directory), its $EMBED files and its expected file. A change to
# scripts/bless.sh, scripts/install-qb64pe.sh or .github/workflows/oracle.yml
# (which pins the qb64pe version) selects every case, as does a missing base
# ref (a detached or shallow checkout without origin/main). The selection and
# its reason are printed. --all checks every case regardless.
#
# The program's exit status is part of the expectation (ADR-1557): a status other
# than 0 is recorded as conformance/expected/NAME.status (the number and a
# newline), a status of 0 leaves no such file (and removes a stale one);
# --check compares it with the committed file (absent means 0). A fatal case
# (below) has no recorded status.
#
# A case whose second line is "' fatal: MESSAGE" ends in a critical runtime
# error, which ON ERROR cannot trap: 300 to 315 (fix_error() prints
# "Runtime error: Line: N (in main module)" and the message on the next line)
# or 11, 256, 257, 259 to 261, 270, 271, 502 to 518 (error() prints
# "Runtime error: " and the message on one line, which is then MESSAGE).
# qb64pe's console build may wait for a key after printing it, so the run is
# cut at QBOOSTER_FATAL_TIMEOUT. The case is accepted when stderr ends with
# MESSAGE (where qb64pe prints it); the stdout before the first blank line is
# the expected output, so a fatal case prints no blank line.
#
# A window case (docs/adr/1041-*.md) has the line "' window" among its first
# five lines. It is a $CONSOLE program (not $CONSOLE:ONLY) that opens a screen
# (SCREEN _NEWIMAGE, _DISPLAY and the window statements), usually with
# $SCREENHIDE, and prints its results on the console after _DEST _CONSOLE; a
# case without $CONSOLE (docs/adr/1169-*.md) writes them to /dev/stdout. It
# runs under xvfb-run (a private X server per run, screen 1280x1024x24), with
# the time limit applied to the program inside it. Blessing or checking a
# window case needs xvfb-run; where it is missing, bless.sh refuses before
# compiling anything and names the command to use instead: the dev container
# has it, so run scripts/dev.sh scripts/bless.sh ... .
#
# A clipboard case (docs/adr/1709-*.md) has the line "' clipboard" among its
# first five lines. As a window case it has the clipboard of its own X server;
# otherwise it runs with DISPLAY removed, so that it never reads or changes the
# clipboard of the desktop bless.sh is run on.
#
# A dialog case (docs/adr/1710-*.md) has the line "' dialog" among its first
# five lines and is no window case. qb64pe shows its dialogs through zenity,
# which is scripts/dialog-standin.sh here and answers each as cancelled: no
# dialog opens on the desktop bless.sh is run on, and qb64pe does not ask on the
# console, where it would not come back at the end of the input.
#
# An input case (docs/adr/1055-*.md) is a window case with lines starting
# "'> ": together, with that prefix removed, they are an input script of key,
# focus and mouse events and waits for files the program creates. The program runs
# under scripts/xinject.c (built here with cc, X11 and the dev image's XTest
# library), which types the script into its window as real X server events
# (XTEST) inside the same xvfb-run. A line starting "xinject:" on
# stderr (a wait or the window that never came) fails the case.
# scripts/conformance.sh gives the same script to the headless backend.
#
# Environment:
#   QB64PE               qb64pe binary (default: qb64pe on PATH)
#   QBOOSTER_COMPILE_TIMEOUT  seconds per qb64pe compile (default 300)
#   QBOOSTER_RUN_TIMEOUT      seconds per program run (default 10)
#   QBOOSTER_FATAL_TIMEOUT    seconds per run of a fatal case (default 3)
#   QBOOSTER_ORACLE_BASE      ref the changed-only check diffs against, through
#                             its merge base with HEAD (default origin/main)
#   QBOOSTER_XVFB_RUN         xvfb-run command for window cases (default xvfb-run)
#
# qb64pe compiles inside its own install directory, so two compiles on one
# install must not overlap, from any worktree or checkout. Each compile runs
# under scripts/with-qb64pe-lock.sh, whose lock is keyed on the resolved qb64pe
# install (see that script for QBOOSTER_QB64PE_LOCK, nesting and how outside
# callers share or skip the lock). Other tools that drive the same install
# should use that helper too.
set -euo pipefail

saved_args=("$@")
CHECK=0
PENDING=0
ALL=0
while [ $# -gt 0 ]; do
    case "$1" in
    --check) CHECK=1 ;;
    --pending) PENDING=1 ;;
    --all) ALL=1 ;;
    *) break ;;
    esac
    shift
done
if [ "$ALL" -eq 1 ] && [ "$CHECK" -eq 0 ]; then
    echo "bless: --all applies only to --check (blessing with no NAMEs already covers every case)" >&2
    exit 2
fi

ROOT=$(cd "$(dirname "$0")/.." && pwd -P)
QB64PE=${QB64PE:-$(command -v qb64pe || true)}
COMPILE_TIMEOUT=${QBOOSTER_COMPILE_TIMEOUT:-300}
RUN_TIMEOUT=${QBOOSTER_RUN_TIMEOUT:-10}
FATAL_TIMEOUT=${QBOOSTER_FATAL_TIMEOUT:-3}
BASE_REF=${QBOOSTER_ORACLE_BASE:-origin/main}
XVFB_RUN=${QBOOSTER_XVFB_RUN:-xvfb-run}
XVFB_SCREEN="-screen 0 1280x1024x24"
ALL_TRIGGERS="scripts/bless.sh scripts/xinject.c scripts/install-qb64pe.sh .github/workflows/oracle.yml"
MAX_OUTPUT=1048576
OUT="$ROOT/build/bless"
[ "$CHECK" -eq 1 ] && OUT="$ROOT/build/bless-check"

if [ -z "$QB64PE" ] || [ ! -x "$QB64PE" ]; then
    echo "bless: qb64pe not found; set QB64PE=/path/to/qb64pe" >&2
    exit 2
fi
mkdir -p "$OUT"
QB64PE_V=$(timeout 20 "$QB64PE" -v </dev/null 2>&1 || true)
echo "bless: using $QB64PE ($(grep -m1 -i 'qb64' <<<"$QB64PE_V" || echo 'version unknown'))"

# Each entry is "DIR:NAME" where DIR is "." (conformance/) or "pending".
entries=()
if [ $# -gt 0 ]; then
    for n in "$@"; do
        if [ "$PENDING" -eq 1 ]; then entries+=("pending:$n"); else entries+=(".:$n"); fi
    done
else
    if [ "$PENDING" -eq 0 ]; then
        for f in "$ROOT"/conformance/*.bas; do
            [ -f "$f" ] && entries+=(".:$(basename "$f" .bas)")
        done
    fi
    if [ "$PENDING" -eq 1 ] || [ "$CHECK" -eq 1 ]; then
        for f in "$ROOT"/conformance/pending/*.bas; do
            [ -f "$f" ] && entries+=("pending:$(basename "$f" .bas)")
        done
    fi
fi

# norm PATH: PATH relative to ROOT with "." and ".." resolved lexically; an
# absolute path outside ROOT prints nothing.
norm() {
    local p=$1 part parts out=()
    p=${p//\\//}
    case $p in
    "$ROOT"/*) p=${p#"$ROOT"/} ;;
    /*) return 0 ;;
    esac
    IFS=/ read -r -a parts <<<"$p"
    for part in ${parts[@]+"${parts[@]}"}; do
        case $part in
        '' | .) ;;
        ..) [ ${#out[@]} -eq 0 ] || out=(${out[@]+"${out[@]:0:${#out[@]}-1}"}) ;;
        *) out+=("$part") ;;
        esac
    done
    [ ${#out[@]} -eq 0 ] || (IFS=/ && printf '%s\n' "${out[*]}")
}

# meta_paths KEYWORD FILE: the first quoted path of each $KEYWORD line of FILE,
# in any case and also inside comments, trimmed of blanks.
meta_paths() {
    grep -i -o "[\$]$1[[:space:]]*:\{0,1\}[[:space:]]*'[^']*'" "$2" 2>/dev/null |
        sed "s/^[^']*'[[:space:]]*//; s/[[:space:]]*'\$//" || true
}

# inputs_of SRC: every input of the case whose source is SRC (relative to ROOT),
# one per line: the source, its $INCLUDE closure and its $EMBED files. Include
# paths resolve against the including file's directory, then (for nested
# includes) the main file's; $EMBED "./x" against the main file's directory,
# any other relative path is listed against both that and ROOT. Both
# candidates are listed so that a change to either is seen.
inputs_of() {
    local main=$1 mdir queue f dir w seen=" "
    mdir=$(dirname "$main")
    queue=("$main")
    while [ ${#queue[@]} -gt 0 ]; do
        f=${queue[0]}
        queue=(${queue[@]+"${queue[@]:1}"})
        [ -n "$f" ] || continue
        case $seen in *" $f "*) continue ;; esac
        seen="$seen$f "
        printf '%s\n' "$f"
        [ -f "$ROOT/$f" ] || continue
        dir=$(dirname "$f")
        while IFS= read -r w; do
            [ -n "$w" ] || continue
            case $w in
            /*) queue+=("$(norm "$w")") ;;
            *)
                queue+=("$(norm "$dir/$w")")
                [ "$f" = "$main" ] || queue+=("$(norm "$mdir/$w")")
                ;;
            esac
        done < <(meta_paths include "$ROOT/$f")
        while IFS= read -r w; do
            [ -n "$w" ] || continue
            w=${w//\\//}
            case $w in
            /*) norm "$w" ;;
            ./*) norm "$mdir/${w#./}" ;;
            *) norm "$mdir/$w"; norm "$w" ;;
            esac
        done < <(meta_paths embed "$ROOT/$f")
    done
}

# Changed-only selection: --check with no NAMEs and no --all.
if [ "$CHECK" -eq 1 ] && [ $# -eq 0 ] && [ "$ALL" -eq 0 ] && [ ${#entries[@]} -gt 0 ]; then
    nl=$'\n'
    reason=
    base=$(git -C "$ROOT" merge-base "$BASE_REF" HEAD 2>/dev/null || true)
    if [ -z "$base" ]; then
        reason="no merge base with $BASE_REF"
    else
        changed=$({
            git -C "$ROOT" diff --name-only --no-renames "$base" -- </dev/null
            git -C "$ROOT" ls-files --others --exclude-standard </dev/null
        } | sort -u)
        echo "bless: changed-only check against $BASE_REF (merge base $(git -C "$ROOT" rev-parse --short "$base")): $(printf '%s' "$changed" | grep -c . || true) changed file(s)"
        for t in $ALL_TRIGGERS; do
            case "$nl$changed$nl" in *"$nl$t$nl"*) reason="${reason:+$reason, }$t changed" ;; esac
        done
    fi
    if [ -n "$reason" ]; then
        echo "bless: checking every case: $reason"
    else
        selected=()
        for entry in "${entries[@]}"; do
            dir=${entry%%:*}
            name=${entry#*:}
            if [ "$dir" = pending ]; then
                src=conformance/pending/$name.bas
                exp=conformance/pending/expected/$name.txt
                label=pending/$name
            else
                src=conformance/$name.bas
                exp=conformance/expected/$name.txt
                label=$name
            fi
            why=
            while IFS= read -r p; do
                case "$nl$changed$nl" in *"$nl$p$nl"*) why="${why:+$why }$p" ;; esac
            done < <(inputs_of "$src"; printf '%s\n' "$exp")
            if [ -n "$why" ]; then
                echo "select $label: changed $why"
                selected+=("$entry")
            fi
        done
        echo "bless: ${#selected[@]} of ${#entries[@]} case(s) selected (--check --all checks every case)"
        entries=(${selected[@]+"${selected[@]}"})
    fi
fi

# src_of ENTRY: the source path of a "DIR:NAME" entry.
src_of() {
    if [ "${1%%:*}" = pending ]; then
        printf '%s\n' "$ROOT/conformance/pending/${1#*:}.bas"
    else
        printf '%s\n' "$ROOT/conformance/${1#*:}.bas"
    fi
}
# is_window SRC: SRC is a window case.
is_window() {
    grep -qx "' window" <<<"$(head -n 5 "$1" 2>/dev/null | tr -d '\r')"
}

# is_clipboard SRC: SRC reads or sets the clipboard.
is_clipboard() {
    grep -qx "' clipboard" <<<"$(head -n 5 "$1" 2>/dev/null | tr -d '\r')"
}

# is_dialog SRC: SRC opens dialogs.
is_dialog() {
    grep -qx "' dialog" <<<"$(head -n 5 "$1" 2>/dev/null | tr -d '\r')"
}

window_cases=()
for entry in ${entries[@]+"${entries[@]}"}; do
    if is_window "$(src_of "$entry")"; then
        if [ "${entry%%:*}" = pending ]; then window_cases+=("pending/${entry#*:}"); else window_cases+=("${entry#*:}"); fi
    fi
done
if [ ${#window_cases[@]} -gt 0 ] && ! command -v "$XVFB_RUN" >/dev/null 2>&1; then
    echo "bless: window case(s) ${window_cases[*]} need xvfb-run ($XVFB_RUN), which is not on PATH;" >&2
    again="scripts/dev.sh scripts/bless.sh"
    for a in ${saved_args[@]+"${saved_args[@]}"}; do again="$again $(printf '%q' "$a")"; done
    echo "bless: run them in the dev container, which has it: $again" >&2
    exit 2
fi
# is_input SRC: SRC is an input case.
is_input() {
    grep -q "^'> " "$1" 2>/dev/null
}
XINJECT=
for entry in ${entries[@]+"${entries[@]}"}; do
    if is_input "$(src_of "$entry")"; then
        XINJECT="$OUT/xinject"
        if ! timeout 120 "${CC:-cc}" -std=c99 -Wall -Wextra -o "$XINJECT" "$ROOT/scripts/xinject.c" -lX11 -l:libXtst.so.6 \
            </dev/null >"$OUT/xinject.log" 2>&1; then
            echo "bless: cannot build scripts/xinject.c (it needs the X11 headers of the dev image):" >&2
            head -n 10 "$OUT/xinject.log" >&2
            exit 2
        fi
        break
    fi
done

failed=0
for entry in ${entries[@]+"${entries[@]}"}; do
    dir=${entry%%:*}
    name=${entry#*:}
    if [ "$dir" = "pending" ]; then
        src="$ROOT/conformance/pending/$name.bas"
        EXPECTED="$ROOT/conformance/pending/expected"
        label="pending/$name"
    else
        src="$ROOT/conformance/$name.bas"
        EXPECTED="$ROOT/conformance/expected"
        label="$name"
    fi
    [ "$CHECK" -eq 1 ] || mkdir -p "$EXPECTED"
    tag=${label//\//_}
    rundir="$OUT/run/$tag"
    exe="$rundir/$tag"
    if [ ! -f "$src" ]; then
        echo "FAIL $label: no such file $src"
        failed=$((failed + 1))
        continue
    fi
    rm -rf "$rundir" && mkdir -p "$rundir"
    if ! QB64PE="$QB64PE" "$ROOT/scripts/with-qb64pe-lock.sh" timeout "$COMPILE_TIMEOUT" \
        "$QB64PE" -x -q -m "$src" -o "$exe" </dev/null >"$OUT/$tag.compile.log" 2>&1 || [ ! -x "$exe" ]; then
        echo "FAIL $label: qb64pe compile failed (log: build/bless/$tag.compile.log)"
        tail -n 5 "$OUT/$tag.compile.log"
        failed=$((failed + 1))
        continue
    fi
    set +e
    fatal=$(sed -n "2s/^' fatal: //p" "$src")
    run_timeout=$RUN_TIMEOUT
    [ -n "$fatal" ] && run_timeout=$FATAL_TIMEOUT
    runner=()
    # the outer limit only backs up the inner one, so that xvfb-run can stop its X server
    is_window "$src" && runner=(timeout $((run_timeout + 30)) "$XVFB_RUN" -a -s "$XVFB_SCREEN")
    is_clipboard "$src" && ! is_window "$src" && runner=(env -u DISPLAY)
    if is_dialog "$src"; then
        mkdir -p "$OUT/dialog-tools"
        # a copy: tinyfiledialogs wants the tool's name in the path a symlink leads to
        cp "$ROOT/scripts/dialog-standin.sh" "$OUT/dialog-tools/zenity"
        # tinyfiledialogs looks for a tool only when DISPLAY is set, and takes zenity unless the desktop is KDE
        runner=(env -u XDG_SESSION_DESKTOP -u QBOOSTER_DIALOG_DIR DISPLAY=:9999 PATH="$OUT/dialog-tools:$PATH")
    fi
    if is_input "$src"; then
        if ! is_window "$src"; then
            echo "FAIL $label: an input case must be a window case (\"' window\" in its first five lines)"
            failed=$((failed + 1))
            continue
        fi
        sed -n "s/^'> //p" "$src" | tr -d '\r' >"$rundir/input.txt"
        runner+=("$XINJECT" input.txt --)
    fi
    stdin_file=/dev/null
    if "$ROOT/scripts/case-stdin.sh" "$src" >"$rundir/stdin.txt"; then
        stdin_file=$rundir/stdin.txt
    fi
    (cd "$rundir" && ${runner[@]+"${runner[@]}"} timeout "$run_timeout" "$exe" <"$stdin_file") 2>"$OUT/$tag.stderr" | head -c "$MAX_OUTPUT" >"$OUT/$tag.txt"
    status=${PIPESTATUS[0]}
    set -e
    if [ -n "$fatal" ]; then
        # A critical error ends the program in qb64pe through a dialog
        # (tinyfiledialogs) that has no way to return in a console run: with a
        # terminal tool it prints "Runtime error:" and the message to stderr and
        # waits for a key; without one it writes a banner to stdout after a blank
        # line. The expected output is the stdout before the first blank line
        # (a fatal case prints none), and the message is checked where it is
        # visible: always when blessing, when present in --check.
        sed '/^$/,$d' "$OUT/$tag.txt" >"$OUT/$tag.cut"
        mv "$OUT/$tag.cut" "$OUT/$tag.txt"
        if grep -q '^Runtime error:' "$OUT/$tag.stderr"; then
            if [ "$(grep -v '^$' "$OUT/$tag.stderr" | tail -n 1)" != "$fatal" ]; then
                echo "FAIL $label: expected the fatal error '$fatal', got: $(tail -n 3 "$OUT/$tag.stderr" | tr '\n' '|')"
                failed=$((failed + 1))
                continue
            fi
        elif [ "$CHECK" -eq 0 ]; then
            echo "FAIL $label: no 'Runtime error:' message in stderr; the fatal error '$fatal' cannot be confirmed"
            failed=$((failed + 1))
            continue
        fi
        status=fatal
    elif [ "$status" -eq 124 ]; then
        echo "FAIL $label: timed out after ${RUN_TIMEOUT}s"
        failed=$((failed + 1))
        continue
    fi
    if [ ${#runner[@]} -gt 0 ] && grep -q '^xvfb-run: error' "$OUT/$tag.stderr"; then
        echo "FAIL $label: xvfb-run failed: $(grep -m1 '^xvfb-run: error' "$OUT/$tag.stderr")"
        failed=$((failed + 1))
        continue
    fi
    if grep -q '^xinject:' "$OUT/$tag.stderr"; then
        echo "FAIL $label: input injection failed: $(grep -m1 '^xinject:' "$OUT/$tag.stderr")"
        failed=$((failed + 1))
        continue
    fi
    if grep -q -e 'Continue?' -e 'y/n' "$OUT/$tag.txt" "$OUT/$tag.stderr"; then
        echo "FAIL $label: runtime error prompt in output"
        failed=$((failed + 1))
        continue
    fi
    if [ "$status" = fatal ]; then
        want_status=
    else
        want_status=$status
        [ "$status" -ne 0 ] && printf '%s\n' "$status" >"$OUT/$tag.status"
    fi
    if [ "$CHECK" -eq 1 ]; then
        have_status=
        if [ -n "$want_status" ]; then
            have_status=0
            [ -f "$EXPECTED/$name.status" ] && have_status=$(tr -d '\n' <"$EXPECTED/$name.status")
        fi
        if [ "$want_status" != "$have_status" ]; then
            echo "DIFF $label: qb64pe exit status $want_status differs from the recorded ${have_status}"
            failed=$((failed + 1))
        elif cmp -s "$EXPECTED/$name.txt" "$OUT/$tag.txt"; then
            echo "same $label"
        else
            echo "DIFF $label: qb64pe output differs from ${EXPECTED#"$ROOT"/}/$name.txt"
            diff -u "$EXPECTED/$name.txt" "$OUT/$tag.txt" | head -n 20 || true
            failed=$((failed + 1))
        fi
        continue
    fi
    mv "$OUT/$tag.txt" "$EXPECTED/$name.txt"
    rm -f "$EXPECTED/$name.status"
    [ -n "$want_status" ] && [ "$want_status" -ne 0 ] && mv "$OUT/$tag.status" "$EXPECTED/$name.status"
    echo "blessed $label (exit $status)"
done

if [ "$failed" -gt 0 ]; then
    echo "bless: $failed failed${CHECK:+ (check mode)}"
    exit 1
fi
