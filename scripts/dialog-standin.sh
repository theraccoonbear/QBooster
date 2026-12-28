#!/usr/bin/env bash
# Stands for zenity, kdialog, notify-send or osascript: the name it is run by
# (it is copied under that name) says which (docs/adr/1710-*.md).
#
# Without QBOOSTER_DIALOG_DIR every dialog is cancelled: scripts/bless.sh runs
# the dialog cases so. With it, the calls of a run are numbered from 1: the tool's
# name and the arguments of call N, each ended by a NUL byte, go to
# $QBOOSTER_DIALOG_DIR/args.N, and answer.N holds what to do, first the exit
# status on a line, then what to print. A call with no answer file is cancelled.
# fds.N lists the descriptors 3 to 9 that are open in call N.
# If there is a file until.N, call N first waits for the file it names.
tool=${0##*/}
# what tinyfiledialogs asks a tool about itself
case "$*" in
--version) echo 3.44.0; exit 0 ;;
--attach | --passivepopup) exit 1 ;;
esac
dir=${QBOOSTER_DIALOG_DIR:-}
[ -n "$dir" ] || exit 1
n=1
while ! (set -o noclobber && : >"$dir/call.$n") 2>/dev/null; do
    n=$((n + 1))
done
echo $$ >"$dir/pid.$n"
for f in 3 4 5 6 7 8 9; do
    { true >&"$f"; } 2>/dev/null && echo "$f"
done >"$dir/fds.$n"
printf '%s\0' "$tool" "$@" >"$dir/args.$n.new"
mv "$dir/args.$n.new" "$dir/args.$n"
if [ -f "$dir/until.$n" ]; then
    awaited=$(cat "$dir/until.$n")
    for ((i = 0; i < 600; i++)); do
        [ -e "$awaited" ] && break
        sleep 0.05
    done
fi
[ -f "$dir/answer.$n" ] || exit 1
status=$(head -n 1 "$dir/answer.$n")
tail -n +2 "$dir/answer.$n"
exit "$status"
