#!/usr/bin/env bash
# The files that the QB64-PE IDE reads in its browser build, its /app in the page (docs/adr/1711-*.md,
# 1767-*.md). Called by scripts/web-ide.sh.
#
# usage: scripts/web-ide-stage.sh QB64PE DIR
#   QB64PE  the install; DIR must not exist
#
# Not in it: the help files (internal/help), whose terms are not known, and the converters
# (internal/support/converter), of which one has terms of its own and which a page cannot run. The IDE says so
# itself when it needs one of them. tools/web-ide/stage.sha256 has the SHA-256 of each file, and what is
# published must be exactly those (scripts/web-ide-check.sh).
set -uo pipefail

die() { echo "web-ide-stage: $*" >&2; exit 2; }
[ $# -eq 2 ] || die "usage: $0 QB64PE DIR"
QB=$1 DIR=$2
[ ! -e "$DIR" ] || die "$DIR is there already"

core=internal/c/parts/core
mkdir -p "$DIR/internal/temp" "$DIR/$core" "$DIR/settings" &&
    cp -r "$QB/internal/support" "$DIR/internal/" && rm -rf -- "$DIR/internal/support/converter" &&
    cp -r "$QB/$core/gl_header_for_parsing" "$DIR/$core/" || exit 2
# the IDE's own Open and Save, as a page answers every system dialog as cancelled (#692), and as if two messages
# had been seen that mean nothing in a page: the folder of the built program, and virus scanners
sed -e 's/^UseGuiDialogs=True/UseGuiDialogs=False/' -e 's/^\(ExeToSourceFolder\|WhiteListQB64\)FirstTimeMsg=False/\1FirstTimeMsg=True/' \
    "$QB/settings/config.ini" >"$DIR/settings/config.ini"
for setting in UseGuiDialogs=False ExeToSourceFolderFirstTimeMsg=True WhiteListQB64FirstTimeMsg=True; do
    grep -q "^$setting" "$DIR/settings/config.ini" || die "$QB/settings/config.ini has no ${setting%=*}"
done
# the file web_ide_source (tools/web-ide/insert.bas) writes there; it also marks the data package
echo "web-ide: this is the QB64-PE IDE" >"$DIR/internal/temp/web-ide.txt"
