#!/usr/bin/env bash
# Install a QB64-PE release into qb64pe-bin/ (Linux), the way Super-Spaceguy-
# Shooter's setup-qb64pe action does. Skips the download if qb64pe-bin/qb64pe
# already exists (for example restored from a cache).
#
# usage: scripts/install-qb64pe.sh [TAG]   (default v4.5.0)
# Needs: curl, jq, gh or GH_TOKEN-less public API access, and the libraries
# QB64-PE links against (apt: libgl1-mesa-dev libglu1-mesa-dev libasound2-dev
# libx11-dev libxext-dev libpng-dev libcurl4-openssl-dev libxrandr-dev
# libxcursor-dev libxinerama-dev libxi-dev).
#
# The archive must match the SHA-256 pinned below for TAG (QB64PE_SHA256 gives
# it for another tag); the API call and the download are retried with backoff
# (ADR-1083, addendum for #353).
set -euo pipefail

TAG=${1:-v4.5.0}
DEST=${QB64PE_DEST:-qb64pe-bin}
case "$TAG" in
v4.5.0) SHA256=f84c181dd91f492cfdb72576844898b1600138001034552c3506a0729d2ca64c ;;
*) SHA256=${QB64PE_SHA256:-} ;;
esac
[ -n "$SHA256" ] || { echo "install-qb64pe: no SHA-256 pinned for $TAG; set QB64PE_SHA256" >&2; exit 2; }
CURL=(curl -fsSL --retry 6 --retry-connrefused --connect-timeout 30 --max-time 600)

if [ -x "$DEST/qb64pe" ]; then
    echo "install-qb64pe: $DEST already present"
    exit 0
fi

release=$("${CURL[@]}" ${GH_TOKEN:+-H "Authorization: Bearer $GH_TOKEN"} \
    "https://api.github.com/repos/QB64-Phoenix-Edition/QB64pe/releases/tags/$TAG")
url=$(echo "$release" | jq -r 'first(.assets[] | select(.name | ascii_downcase | contains("lnx")) | .browser_download_url)')
[ -n "$url" ] && [ "$url" != null ] || { echo "install-qb64pe: no Linux asset for $TAG" >&2; exit 1; }

work=$(mktemp -d)
"${CURL[@]}" -o "$work/qb64pe.tar.gz" "$url"
printf '%s  %s\n' "$SHA256" "$work/qb64pe.tar.gz" | sha256sum -c - >&2 ||
    { echo "install-qb64pe: $url does not match the pinned SHA-256" >&2; exit 1; }
tar xzf "$work/qb64pe.tar.gz" -C "$work"
(cd "$work/qb64pe" && bash setup_lnx.sh 1)
rm -rf "$DEST"
mv "$work/qb64pe" "$DEST"
rm -rf "$work"
echo "install-qb64pe: installed $TAG into $DEST"
