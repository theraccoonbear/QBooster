#!/usr/bin/env bash
# Writes the files an app embeds or reads at build time from environment variables
# (docs/adr/1486-*.md).
#
#   scripts/app-build-vars.sh [--platform] MANIFEST APPROOT   write each file the manifest declares
#                                                under APPROOT
#   scripts/app-build-vars.sh --names [MANIFEST...]   print the environment variable names the
#                                                manifests use, one per line (default: every
#                                                tools/apps/*/build-vars)
#
# A manifest lists generated files and, for each, the KEY=ENVVAR lines to put in it:
#
#   # a comment
#   [assets/.env]        a file, relative to the app root (no leading /, no .. component)
#   DB_URL=SSS_DB_URL    the line DB_URL=<value of $SSS_DB_URL> goes into it
#   DB_KEY=SSS_DB_KEY
#
# --platform first resolves the build's platform and toolchain with scripts/build-platform.sh and
# sets QBOOSTER_BUILD_OS, QBOOSTER_BUILD_ARCH, QBOOSTER_BUILD_TARGET and QBOOSTER_BUILD_CC from it,
# for manifest lines that name them (BUILD_OS=QBOOSTER_BUILD_OS ...). Those values are not secrets.
#
# KEY and ENVVAR are names (letters, digits, underscore). A variable that is unset or empty gives
# `KEY=`; when every variable of a file is unset or empty the file is empty, which is what a build
# with no variables has always had. A value containing a line break is an error. Files are written
# mode 600, replacing what is there (a symlink is replaced, never written through), and only inside
# APPROOT: a file whose directory resolves outside it is refused, so a launch tree that links into
# a read-only checkout is never written into the checkout. Values are never printed.
set -uo pipefail

die() { echo "app-build-vars: $*" >&2; exit 2; }

NAME_RE='^[A-Za-z_][A-Za-z0-9_]*$'

# parse MANIFEST: calls emit_file PATH and emit_var KEY ENVVAR per entry, in order
parse() {
    local manifest=$1 line key var cur=
    [ -f "$manifest" ] || die "no manifest $manifest"
    local n=0
    while IFS= read -r line || [ -n "$line" ]; do
        n=$((n + 1))
        line=${line%$'\r'}
        case "$line" in
        '' | '#'*) continue ;;
        '['*']')
            cur=${line#[}
            cur=${cur%]}
            case "$cur" in
            '' | /* | .. | ../* | */.. | */../*) die "$manifest:$n: bad file path '$cur'" ;;
            esac
            emit_file "$cur"
            ;;
        *=*)
            [ -n "$cur" ] || die "$manifest:$n: a KEY=ENVVAR line before any [file]"
            key=${line%%=*}
            var=${line#*=}
            [[ $key =~ $NAME_RE ]] || die "$manifest:$n: bad key '$key'"
            [[ $var =~ $NAME_RE ]] || die "$manifest:$n: bad variable name '$var'"
            emit_var "$key" "$var"
            ;;
        *) die "$manifest:$n: expected [file], KEY=ENVVAR or a comment" ;;
        esac
    done <"$manifest"
}

if [ "${1:-}" = --names ]; then
    shift
    ROOT=$(cd "$(dirname "$0")/.." && pwd -P)
    if [ $# -eq 0 ]; then
        set -- "$ROOT"/tools/apps/*/build-vars
        [ -f "$1" ] || exit 0
    fi
    emit_file() { :; }
    emit_var() { echo "$2"; }
    for m in "$@"; do parse "$m"; done | sort -u
    exit 0
fi

PLATFORM=0
if [ "${1:-}" = --platform ]; then
    PLATFORM=1
    shift
fi
[ $# -eq 2 ] || die "usage: app-build-vars.sh [--platform] MANIFEST APPROOT | --names [MANIFEST...]"
MANIFEST=$1
APPROOT=$(cd "$2" 2>/dev/null && pwd -P) || die "no app root $2"

if [ "$PLATFORM" = 1 ]; then
    plat=$("$(dirname "$0")/build-platform.sh") || die "scripts/build-platform.sh failed"
    while IFS='=' read -r k v; do
        export "QBOOSTER_$k=$v"
    done <<<"$plat"
fi

# collect the files and their lines first, so a bad manifest or value writes nothing
FILES=()
LINES=() # per file: its lines, newline-terminated, in one string
cur_index=-1
emit_file() {
    FILES+=("$1")
    LINES+=("")
    cur_index=$((${#FILES[@]} - 1))
}
ANY=() # per file: 1 when a variable had a value
emit_var() {
    local key=$1 var=$2 val
    val=${!var-}
    case "$val" in
    *$'\n'* | *$'\r'*) die "variable $var contains a line break; it cannot go in a one-line KEY=value entry" ;;
    esac
    LINES[cur_index]+="$key=$val"$'\n'
    [ -n "$val" ] && ANY[cur_index]=1
}
parse "$MANIFEST"

for i in "${!FILES[@]}"; do
    rel=${FILES[i]}
    dest="$APPROOT/$rel"
    dir=$(dirname "$dest")
    mkdir -p "$dir" || die "cannot make $dir"
    real=$(cd "$dir" && pwd -P) || die "cannot enter $dir"
    case "$real" in
    "$APPROOT" | "$APPROOT"/*) ;;
    *) die "$rel resolves outside the app root; refusing to write there" ;;
    esac
    rm -f "$dest" || die "cannot replace $rel"
    if [ "${ANY[i]:-}" = 1 ]; then
        (umask 077 && printf '%s' "${LINES[i]}" >"$dest") || die "cannot write $rel"
    else
        (umask 077 && : >"$dest") || die "cannot write $rel"
    fi
done
