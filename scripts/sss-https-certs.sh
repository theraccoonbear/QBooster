#!/usr/bin/env bash
# Generate the server certificates scripts/sss-http-test.sh needs, with the
# image's openssl (docs/adr/1465-*.md).
#
# usage: scripts/sss-https-certs.sh OUTDIR
#
# Writes into OUTDIR, each as NAME.crt and NAME.key:
#   good      signed by the system-trusted test CA (tools/container/
#             install-test-ca.sh); names localhost and 127.0.0.1
#   mismatch  signed by the test CA; name other.invalid only
#   expired   signed by the test CA; names localhost and 127.0.0.1; its
#             validity ended on 2020-01-02
#   untrusted signed by a second CA that no store holds; names localhost and
#             127.0.0.1
#
# Environment: QBOOSTER_TEST_CA_DIR (default /opt/qbooster-test-ca).
set -euo pipefail

ROOT=$(cd "$(dirname "$0")/.." && pwd -P)
OUT=${1:?usage: sss-https-certs.sh OUTDIR}
CADIR=${QBOOSTER_TEST_CA_DIR:-/opt/qbooster-test-ca}
[ -r "$CADIR/ca.key" ] && [ -r "$CADIR/ca.crt" ] || {
    echo "sss-https-certs: no test CA in $CADIR (it is part of the dev image: scripts/dev.sh)" >&2
    exit 2
}

mkdir -p "$OUT"
export CA_CRT=$CADIR/ca.crt CA_KEY=$CADIR/ca.key
CNF=$ROOT/tools/sss-http/ca.cnf
LOCAL_SAN="subjectAltName=DNS:localhost,IP:127.0.0.1"

# leaf NAME SAN CA_CRT CA_KEY [openssl ca date options...]
leaf() {
    local name=$1 san=$2 crt=$3 key=$4
    shift 4
    openssl ecparam -name prime256v1 -genkey -noout -out "$OUT/$name.key"
    openssl req -new -key "$OUT/$name.key" -subj "/CN=localhost" -addext "$san" -out "$OUT/$name.csr"
    DIR=$OUT/ca-$name
    export DIR
    rm -rf "$DIR"
    mkdir -p "$DIR"
    : >"$DIR/index.txt"
    echo 01 >"$DIR/serial"
    CA_CRT=$crt CA_KEY=$key openssl ca -batch -config "$CNF" -notext -in "$OUT/$name.csr" -out "$OUT/$name.crt" "$@" \
        >/dev/null 2>"$OUT/$name.log" || { cat "$OUT/$name.log" >&2; exit 2; }
}

leaf good "$LOCAL_SAN" "$CA_CRT" "$CA_KEY" -days 30
leaf mismatch "subjectAltName=DNS:other.invalid" "$CA_CRT" "$CA_KEY" -days 30
leaf expired "$LOCAL_SAN" "$CA_CRT" "$CA_KEY" -startdate 20200101000000Z -enddate 20200102000000Z

# a CA of its own, in no store
openssl ecparam -name prime256v1 -genkey -noout -out "$OUT/other-ca.key"
openssl req -x509 -new -key "$OUT/other-ca.key" -sha256 -days 30 -subj "/CN=untrusted test CA" \
    -addext "basicConstraints=critical,CA:TRUE" -addext "keyUsage=critical,keyCertSign,cRLSign" \
    -out "$OUT/other-ca.crt"
leaf untrusted "$LOCAL_SAN" "$OUT/other-ca.crt" "$OUT/other-ca.key" -days 30
echo "sss-https-certs: good mismatch expired untrusted in $OUT"
