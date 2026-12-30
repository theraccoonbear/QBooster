#!/usr/bin/env bash
# Put Firefox in build/firefox/: the release archive that tools/firefox/firefox.ref
# names, as "URL SHA256", checked against that sum before it is unpacked. It is for
# scripts/web-firefox-test.sh (docs/adr/1811-*.md), which runs it in the dev image;
# nothing is installed on the host. Prints the path of the program.
#
# usage: scripts/fetch-firefox.sh
#
# Exit status 3: the network or the server failed, after the tries of curl.
set -euo pipefail

ROOT=$(cd "$(dirname "$0")/.." && pwd -P)
REF=$ROOT/tools/firefox/firefox.ref
OUT=$ROOT/build/firefox
line=$(grep -v '^#' "$REF" | grep -v '^[[:space:]]*$' | head -n 1)
url=${line%% *} sum=${line#* }
case $url in https://*) ;; *) echo "fetch-firefox: no address in $REF" >&2; exit 2 ;; esac
[[ $sum =~ ^[0-9a-f]{64}$ ]] || { echo "fetch-firefox: no SHA-256 in $REF" >&2; exit 2; }

if [ -x "$OUT/firefox/firefox" ] && [ "$(cat "$OUT/ref" 2>/dev/null)" = "$line" ]; then
    echo "$OUT/firefox/firefox"
    exit 0
fi
rm -rf "$OUT"
mkdir -p "$OUT"
curl -fsSL --retry 6 --retry-connrefused --connect-timeout 30 --max-time 900 -o "$OUT/firefox.tar.xz" "$url" || {
    echo "fetch-firefox: NETWORK: $url could not be downloaded (curl says why above; a 404 means that the address in $REF is gone). No code of this repository has failed: run the job again" >&2
    exit 3
}
printf '%s  %s\n' "$sum" "$OUT/firefox.tar.xz" | sha256sum -c - >&2
tar -xJf "$OUT/firefox.tar.xz" -C "$OUT"
rm "$OUT/firefox.tar.xz"
[ -x "$OUT/firefox/firefox" ] || { echo "fetch-firefox: no firefox/firefox in the archive" >&2; exit 1; }
printf '%s\n' "$line" >"$OUT/ref"
echo "$OUT/firefox/firefox"
