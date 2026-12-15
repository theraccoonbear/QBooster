#!/usr/bin/env bash
# Install qb64pe into the dev image (run by tools/container/Containerfile).
#
# usage: install-qb64pe-image.sh TAG DEST
#
# scripts/install-qb64pe.sh does the install; this wrapper only adapts it to an
# image build: setup_lnx.sh refuses to run as root, so it runs as a throwaway
# user; the result moves to DEST and is made writable by any uid, because
# qb64pe compiles inside its install and scripts/dev.sh runs containers as the
# caller's uid. A GitHub token, if the build was given the gh_token secret,
# avoids the API's anonymous rate limit. Finally one $CONSOLE:ONLY program is
# compiled so the libqb objects console programs need are prebuilt.
set -euo pipefail

TAG=${1:?usage: install-qb64pe-image.sh TAG DEST}
DEST=${2:?usage: install-qb64pe-image.sh TAG DEST}
HERE=$(cd "$(dirname "$0")" && pwd)

useradd -m qbbuild
mkdir -p /home/qbbuild/.local/share/applications
cp "$HERE/install-qb64pe.sh" /home/qbbuild/
: >/home/qbbuild/.gh_token
[ -r /run/secrets/gh_token ] && cat /run/secrets/gh_token >/home/qbbuild/.gh_token
chmod 600 /home/qbbuild/.gh_token
chown -R qbbuild:qbbuild /home/qbbuild
su qbbuild -s /bin/bash -c 'cd ~ && t=$(cat .gh_token) && rm -f .gh_token && GH_TOKEN=$t QB64PE_DEST=$HOME/qb64pe bash install-qb64pe.sh "$1"' \
    install "$TAG" </dev/null
mv /home/qbbuild/qb64pe "$DEST"
userdel -r qbbuild

work=$(mktemp -d)
cp "$HERE/warm.bas" "$work/"
timeout 600 "$DEST/qb64pe" -x -q -m "$work/warm.bas" -o "$work/warm" </dev/null >"$work/log" 2>&1 \
    || { tail -n 30 "$work/log"; echo "install-qb64pe-image: warm-up compile failed" >&2; exit 1; }
[ "$(timeout 10 "$work/warm" </dev/null)" = warm ] || { echo "install-qb64pe-image: warm-up program misbehaved" >&2; exit 1; }
rm -rf "$work"
chmod -R a+rwX "$DEST"
echo "install-qb64pe-image: $("$DEST/qb64pe" -v </dev/null 2>&1 | head -n 1) in $DEST"
