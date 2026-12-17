#!/usr/bin/env bash
# Install the HTTPS test CA into the dev image (run by tools/container/Containerfile).
#
# usage: install-test-ca.sh [--no-install] KEYDIR
#
# Generates a CA with the image's openssl and adds its certificate to the
# system store (update-ca-certificates), so that qb64pe's libcurl and every
# HTTP backend under test find it where they find the public roots on a
# user's machine. The CA key stays in KEYDIR, readable by any uid, because
# scripts/sss-http-test.sh signs its per-run server certificates with it as
# the caller's uid (docs/adr/1465-*.md). The key exists only in this
# container image: it is never part of a build, and the container's store is
# not the host's. With --no-install only the files are made (the macOS and
# Windows CI jobs, scripts/sss-https-host-test.sh, trust the CA themselves).
set -euo pipefail

INSTALL=1
if [ "${1:-}" = --no-install ]; then
    INSTALL=0
    shift
fi
KEYDIR=${1:?usage: install-test-ca.sh [--no-install] KEYDIR}
CRT=/usr/local/share/ca-certificates/qbooster-test-ca.crt

mkdir -p "$KEYDIR"
openssl ecparam -name prime256v1 -genkey -noout -out "$KEYDIR/ca.key"
openssl req -x509 -new -key "$KEYDIR/ca.key" -sha256 -days 36500 \
    -subj "/CN=qbooster test CA" \
    -addext "basicConstraints=critical,CA:TRUE" \
    -addext "keyUsage=critical,keyCertSign,cRLSign" \
    -out "$KEYDIR/ca.crt"
chmod 0644 "$KEYDIR/ca.key" "$KEYDIR/ca.crt"
chmod 0755 "$KEYDIR"
[ "$INSTALL" -eq 1 ] || exit 0
cp "$KEYDIR/ca.crt" "$CRT"
update-ca-certificates
openssl verify -CAfile /etc/ssl/certs/ca-certificates.crt "$KEYDIR/ca.crt"
