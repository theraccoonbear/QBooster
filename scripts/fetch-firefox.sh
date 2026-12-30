#!/usr/bin/env bash
# Put Firefox in build/firefox/: the release archive that tools/firefox/firefox.ref
# names, as "URL SHA256", checked against that sum before it is unpacked. It is for
# scripts/web-firefox-test.sh (docs/adr/1811-*.md), which runs it in the dev image;
# nothing is installed on the host. Prints the path of the program.
#
# usage: scripts/fetch-firefox.sh
#
# Three tries, 13 minutes at most. Exit status 3: the network or the server failed in all of them; 1: anything
# else, an address that is gone included.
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
for delay in 10 30 none; do
    status=0
    answer=$(curl -fsSL --connect-timeout 30 --max-time 240 -w '%{http_code}' -o "$OUT/firefox.tar.xz" "$url" </dev/null) || status=$?
    [ "$status" -eq 0 ] && break
    case $answer in
    408 | 429) ;;
    4??) echo "fetch-firefox: $url is gone (HTTP $answer): $REF needs another address" >&2; exit 1 ;;
    esac
    if [ "$delay" = none ]; then
        echo "fetch-firefox: NETWORK: $url did not come in three tries. No code of this repository has failed: run the job again" >&2
        exit 3
    fi
    echo "fetch-firefox: failed (exit $status); trying again in $delay s" >&2
    sleep "$delay"
done
printf '%s  %s\n' "$sum" "$OUT/firefox.tar.xz" | sha256sum -c - >&2
tar -xJf "$OUT/firefox.tar.xz" -C "$OUT"
rm "$OUT/firefox.tar.xz"
[ -x "$OUT/firefox/firefox" ] || { echo "fetch-firefox: no firefox/firefox in the archive" >&2; exit 1; }
printf '%s\n' "$line" >"$OUT/ref"
echo "$OUT/firefox/firefox"
