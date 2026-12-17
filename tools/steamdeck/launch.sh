#!/bin/sh
# Starts a program packed by scripts/steamdeck-pack.sh (docs/adr/1380-*.md).
# Installed as NAME.sh beside the program NAME, its libraries in lib/ and
# NAME.args, the arguments it always gets, one per line, before the caller's.
# The launch folder (the shortcut's "Start In") stays the current directory.
here=$(dirname "$(readlink -f "$0")")
name=$(basename "$0" .sh)
LD_LIBRARY_PATH="$here/lib${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"
export LD_LIBRARY_PATH
n=$#
if [ -f "$here/$name.args" ]; then
    while IFS= read -r arg || [ -n "$arg" ]; do
        [ -n "$arg" ] && set -- "$@" "$arg"
    done <"$here/$name.args"
fi
while [ "$n" -gt 0 ]; do
    set -- "$@" "$1"
    shift
    n=$((n - 1))
done
exec "$here/$name" "$@"
