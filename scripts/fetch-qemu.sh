#!/usr/bin/env bash
# Put qemu-arm in build/qemu/qemu-arm (docs/adr/1430-*.md): the user-mode
# emulator that runs TARGET=vita-linux programs, static 32-bit ARM Linux
# executables, on an x86-64 host without binfmt_misc. It is copied out of the
# image pinned in tools/vita/qemu.ref (by index digest, the host's platform),
# pulled from each registry in turn (QBOOSTER_PULL_REGISTRIES, default
# mirror.gcr.io docker.io), each pull retried after 5, 15 and 45 s. Nothing is
# installed on the host. Prints the path.
#
# usage: scripts/fetch-qemu.sh
#
# Environment: QBOOSTER_ENGINE (podman or docker, default: podman if found).
set -euo pipefail

ROOT=$(cd "$(dirname "$0")/.." && pwd -P)
OUT=$ROOT/build/qemu/qemu-arm
ref=$(grep -v '^#' "$ROOT/tools/vita/qemu.ref" | tr -d '[:space:]')
repo=${ref%%[:@]*} digest=${ref#*@}
case $digest in sha256:*) ;; *) echo "fetch-qemu: no digest in tools/vita/qemu.ref" >&2; exit 2 ;; esac
stamp=$ROOT/build/qemu/ref

if [ -x "$OUT" ] && [ "$(cat "$stamp" 2>/dev/null)" = "$ref" ]; then
    echo "$OUT"
    exit 0
fi
if [ -n "${QBOOSTER_ENGINE:-}" ]; then
    ENGINE=$QBOOSTER_ENGINE
elif command -v podman >/dev/null 2>&1; then
    ENGINE=podman
else
    ENGINE=docker
fi

image=
for reg in ${QBOOSTER_PULL_REGISTRIES:-mirror.gcr.io docker.io}; do
    for delay in 5 15 45 none; do
        echo "fetch-qemu: pulling $reg/$repo@$digest" >&2
        if timeout 600 "$ENGINE" pull "$reg/$repo@$digest" </dev/null >&2; then
            image=$reg/$repo@$digest
            break 2
        fi
        [ "$delay" = none ] && break
        echo "fetch-qemu: pull failed; retrying in ${delay}s" >&2
        sleep "$delay"
    done
done
[ -n "$image" ] || { echo "fetch-qemu: could not pull $repo@$digest" >&2; exit 1; }

mkdir -p "$ROOT/build/qemu"
cid=$(timeout 120 "$ENGINE" create "$image" </dev/null)
status=0
timeout 120 "$ENGINE" cp "$cid:/usr/bin/qemu-arm" "$OUT.tmp" </dev/null >&2 || status=$?
timeout 120 "$ENGINE" rm "$cid" </dev/null >/dev/null || true
[ "$status" = 0 ] || { echo "fetch-qemu: cannot copy qemu-arm out of $image" >&2; exit 1; }
chmod +x "$OUT.tmp"
mv "$OUT.tmp" "$OUT"
printf '%s\n' "$ref" >"$stamp"
echo "$OUT"
