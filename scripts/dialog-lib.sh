# shellcheck shell=bash
# Sourced by scripts/dialog-test.sh and scripts/dialog-osascript-test.sh: a run
# of a program of conformance/dialog-tools/ with scripts/dialog-standin.sh in the
# place of the system's dialog tools. The caller sets OUT, the directory of the runs.

# dialog_setup NAME PROGRAM TOOL...: the directory $OUT/NAME of a run: the program
# in work/, the only PATH it gets in bin/, the calls of the tools in calls/
dialog_setup() {
    local dir="$OUT/$1" exe=$2 t
    shift 2
    mkdir -p "$dir/bin" "$dir/work/sub" "$dir/calls"
    cp "$exe" "$dir/work/prog"
    for t in bash sh env cat head tail mv sleep which; do
        ln -s "$(command -v "$t")" "$dir/bin/$t"
    done
    for t in "$@"; do
        cp scripts/dialog-standin.sh "$dir/bin/$t"
    done
    touch "$dir/work/one.txt" "$dir/work/two.txt" "$dir/work/a (1).bas" \
        "$dir/work/a|b.txt" "$dir/work/é 日.txt" "$dir/work/end  " "$dir/work/sub/in.txt"
}

dialog_answer() { # NAME CALL STATUS TEXT
    printf '%s\n%b' "$3" "$4" >"$OUT/$1/calls/answer.$2"
}

# dialog_answers NAME TOOL: answers to the calls of answers.bas, by number, as the tool writes them
dialog_answers() {
    local n=$1 colour=$'rgb(1,20,255)\n' colour2=$'#0a0affff1212\n' black=$'#000000\n' several='one.txt|two.txt\n' missing='one.txt|none.txt|two.txt\n'
    local gone='none.txt|gone.txt|lost.txt\n' accented='é 日.txt|one.txt\n' spaces='end  |one.txt\n' sep='|'
    case $2 in
    kdialog)
        colour=$'#0114ff\n' colour2=$'#0aff12\n'
        several='one.txt\ntwo.txt\n' missing='one.txt\nnone.txt\ntwo.txt\n'
        gone='none.txt\ngone.txt\nlost.txt\n' accented='é 日.txt\none.txt\n' spaces='end  \none.txt\n' sep='\n'
        ;;
    osascript) colour=$'1 20 255\n' colour2=$'10 255 18\n' black=$'0 0 0\n' ;;
    esac
    dialog_answer "$n" 1 0 "it's \"typed\" \$(touch pwned)\n"
    dialog_answer "$n" 2 0 'x\n'
    dialog_answer "$n" 3 0 'secret\n'
    dialog_answer "$n" 4 0 '\n'
    dialog_answer "$n" 5 1 'typed\n'
    dialog_answer "$n" 6 0 'a (1).bas\n'
    dialog_answer "$n" 7 0 'none.txt\n'
    dialog_answer "$n" 8 0 "$OUT/$n/work/one.txt\n"
    dialog_answer "$n" 9 0 'sub\n'
    dialog_answer "$n" 11 0 "$several"
    dialog_answer "$n" 12 0 'two.txt\n'
    dialog_answer "$n" 13 0 "$missing"
    dialog_answer "$n" 14 0 'new file.bas\n'
    dialog_answer "$n" 15 0 'x\n'
    dialog_answer "$n" 16 0 'sub/x.bas\n'
    dialog_answer "$n" 17 0 'none/x.bas\n'
    dialog_answer "$n" 18 0 'a?b.bas\n'
    dialog_answer "$n" 20 0 'sub\n'
    dialog_answer "$n" 21 0 'one.txt\n'
    dialog_answer "$n" 23 0 "$colour"
    dialog_answer "$n" 24 0 "$colour2"
    dialog_answer "$n" 25 0 "$black"
    dialog_answer "$n" 27 0 ''
    dialog_answer "$n" 28 0 ''
    dialog_answer "$n" 29 0 ''
    dialog_answer "$n" 30 0 'x\n'
    dialog_answer "$n" 31 0 'x\n'
    dialog_answer "$n" 32 0 'x.dat\n'
    dialog_answer "$n" 33 0 "$gone"
    dialog_answer "$n" 34 0 'none.txt\n'
    dialog_answer "$n" 35 0 'a|b.txt\n'
    dialog_answer "$n" 36 0 'one.txt|two.txt\n'
    dialog_answer "$n" 37 0 'a|b.txt\n'
    dialog_answer "$n" 38 0 'a|b.txt\n'
    dialog_answer "$n" 39 0 'one.txt\n'
    dialog_answer "$n" 40 0 'sub\n'
    dialog_answer "$n" 41 0 'sub/\n'
    dialog_answer "$n" 42 0 'none/\n'
    dialog_answer "$n" 43 0 'é 日.txt\n'
    dialog_answer "$n" 44 0 "$accented"
    dialog_answer "$n" 45 0 'é 日.txt\n'
    dialog_answer "$n" 46 0 'end  \n'
    dialog_answer "$n" 47 0 "$spaces"
    dialog_answer "$n" 48 0 'end  \n'
    dialog_answer "$n" 49 0 "$OUT/$n/work/sub/in.txt\n"
    dialog_answer "$n" 50 0 "n1${sep}n2${sep}n3${sep}n4\n"
    dialog_answer "$n" 51 0 "n1$sep\n"
    dialog_answer "$n" 52 0 "${sep}n1\n"
    dialog_answer "$n" 53 0 "n1$sep${sep}n2\n"
}

# dialog_args NAME: the arguments of every call, one on a line, with a newline
# inside one written as \n and a backslash as \\
dialog_args() {
    local i soh
    soh=$(printf '\001')
    for ((i = 1; i <= 60; i++)); do
        [ -f "$OUT/$1/calls/args.$i" ] || continue
        echo "== $i"
        tr '\n\0' '\001\n' <"$OUT/$1/calls/args.$i" | sed "s/\\\\/&&/g; s/$soh/\\\\n/g; s,$OUT/$1/work,RUN,g"
    done
}

# dialog_open_files NAME: a problem when a tool had a file of the program open (descriptors 3 to 9)
dialog_open_files() {
    [ -e "$OUT/$1/calls/fds.1" ] || echo "no call was made"
    grep . "$OUT/$1/calls"/fds.* /dev/null | sed "s,$OUT/$1/calls/,," | head -n 3
}

# dialog_result NAME: what the program wrote
dialog_result() { tr -d '\r' <"$OUT/$1/work/result.txt" 2>/dev/null | sed "s,$OUT/$1/work,RUN,g"; }
