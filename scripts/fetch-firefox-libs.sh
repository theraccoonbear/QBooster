#!/usr/bin/env bash
# Put the libraries that Firefox needs and the dev image lacks in build/firefox-libs/: the packages of
# tools/firefox/packages.txt at exactly those versions, unpacked and not installed (docs/adr/1811-*.md).
# They come from the pinned Ubuntu snapshot that apt in the image reads, and apt checks them: the signature of
# the snapshot's index with Ubuntu's keys, and each package against the hash in that index.
#
# usage, in the dev image with a network:
#   QBOOSTER_DEV_TARGET=emscripten QBOOSTER_DEV_NET=1 scripts/dev.sh scripts/fetch-firefox-libs.sh [--list]
#   --list   only print what packages.txt has to say for this image: libgtk-3-0t64 and what it needs
#
# Three tries, 15 minutes at most. Exit status 3: the network or the server failed in all of them; 1: anything else.
set -uo pipefail
export LC_ALL=C

ROOT=$(cd "$(dirname "$0")/.." && pwd -P)
LIST=$ROOT/tools/firefox/packages.txt
OUT=$ROOT/build/firefox-libs
die() { echo "fetch-firefox-libs: $*" >&2; exit 1; }
[ $# -eq 0 ] || { [ $# -eq 1 ] && [ "$1" = --list ]; } || die "usage: $0 [--list]"
want=$(grep -v '^#' "$LIST" | grep .) || die "no packages in $LIST"
bad=$(grep -vE '^[a-z0-9][a-z0-9.+-]*=[A-Za-z0-9.+:~-]+$' <<<"$want") && die "$LIST: not NAME=VERSION: $bad"
if [ $# -eq 0 ] && [ "$(cat "$OUT/packages.txt" 2>/dev/null)" = "$want" ]; then
    echo "$OUT"
    exit 0
fi
command -v apt-get >/dev/null && command -v dpkg-deb >/dev/null || die "no apt here: run it in the dev image"

mkdir -p "$ROOT/build" || exit 1
WORK=$(mktemp -d "$ROOT/build/.firefox-libs.XXXXXX") || exit 1
trap 'rm -rf "$WORK"' EXIT
mkdir -p "$WORK/lists/partial" "$WORK/cache/archives/partial" "$WORK/debs" "$WORK/out" || exit 1
# apt's own directories belong to root
APT=(-q -o "Dir::State::lists=$WORK/lists" -o "Dir::Cache=$WORK/cache" -o Debug::NoLocking=1 -o APT::Sandbox::User= -o Acquire::Retries=2)

# try LIMIT COMMAND...: what it says goes to $WORK/log. Tries that cannot help are not made
try() {
    local limit=$1 delay status
    shift
    for delay in 10 30 none; do
        status=0
        timeout "$limit" "$@" >"$WORK/log" 2>&1 </dev/null || status=$?
        [ "$status" -eq 0 ] && return
        tail -n 20 "$WORK/log" >&2
        if grep -qE "^E: (Version '.*' for '.*' was not found|Unable to locate package|Can't find a source)" "$WORK/log"; then
            die "the image's snapshot does not have these versions; --list prints those that it has (see $LIST)"
        fi
        [ "$delay" = none ] && break
        echo "fetch-firefox-libs: failed (exit $status); trying again in $delay s" >&2
        sleep "$delay"
    done
    # before the network: apt also says of these that it failed to fetch them
    if grep -qE 'is not signed|GPG error|NO_PUBKEY|signatures? (were|was|could|couldn)|Hash Sum mismatch|unexpected size|cannot be authenticated|could not be authenticated' "$WORK/log"; then
        die "in three tries what came was not what Ubuntu signed"
    fi
    if [ "$status" -eq 124 ] || grep -qE 'Failed to fetch|Could not (resolve|connect)|Temporary failure resolving|Connection (failed|timed out|reset)' "$WORK/log"; then
        echo "fetch-firefox-libs: NETWORK: snapshot.ubuntu.com did not give the packages in three tries. No code of this repository has failed: run the job again" >&2
        exit 3
    fi
    die "apt failed (exit $status)"
}

try 100 apt-get "${APT[@]}" -o APT::Update::Error-Mode=any update
if [ $# -eq 1 ]; then
    try 60 apt-get "${APT[@]}" -s install --no-install-recommends libgtk-3-0t64
    sed -nE 's/^Inst ([^ ]+) \(([^ ]+) .*/\1=\2/p' "$WORK/log" | sort
    exit
fi
cd "$WORK/debs" || exit 1
# shellcheck disable=SC2086
try 180 apt-get "${APT[@]}" download $want
n=0
for d in ./*.deb; do
    dpkg-deb -x "$d" "$WORK/out" || die "cannot unpack $d"
    n=$((n + 1))
done
[ "$n" -eq "$(wc -l <<<"$want")" ] || die "$n packages came, not $(wc -l <<<"$want")"
printf '%s\n' "$want" >"$WORK/out/packages.txt" && rm -rf "$OUT" && mv "$WORK/out" "$OUT" || exit 1
echo "$OUT"
