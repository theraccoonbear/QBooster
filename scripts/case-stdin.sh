#!/usr/bin/env bash
# The stdin of a conformance case: scripts/bless.sh and scripts/conformance.sh
# both read it from here, so qb64pe and qbooster programs get the same bytes.
#
# usage: scripts/case-stdin.sh CASE.bas   writes the bytes to stdout
#
# A line "'< TEXT" adds TEXT and a newline ("'<" alone adds an empty line); a
# line "'<x HH HH ..." adds those bytes, two hex digits each, with no newline
# (control characters that cannot sit in a source line). Both may be anywhere
# in the file, in order. Exit status 0 when the case has any such line, else 1
# (and nothing is written): the case then gets /dev/null as its stdin.
set -u
found=1
while IFS= read -r line || [ -n "$line" ]; do
    line=${line%$'\r'}
    case $line in
        "'<x "*)
            for h in ${line#"'<x "}; do
                case $h in
                    [0-9A-Fa-f][0-9A-Fa-f]) printf "\\x$h" ;;
                    *) echo "case-stdin: bad hex byte '$h' in $1" >&2; exit 2 ;;
                esac
            done
            found=0
            ;;
        "'<x") found=0 ;;
        "'< "*) printf '%s\n' "${line#"'< "}"; found=0 ;;
        "'<") printf '\n'; found=0 ;;
    esac
done <"$1"
exit $found
