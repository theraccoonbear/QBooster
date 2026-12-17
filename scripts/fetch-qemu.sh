#!/usr/bin/env bash
# Put a QEMU user-mode emulator in build/qemu/NAME: the emulator that runs a
# harness target's programs, static Linux executables of another architecture,
# on an x86-64 host without binfmt_misc. REF names the image, pinned by index
# digest, and the file in it:
#
#   IMAGE:TAG@sha256:DIGEST /path/in/image
#
# NAME is that file's name without a trailing -static. With no REF it is
# tools/vita/qemu.ref, qemu-arm for TARGET=vita-linux (docs/adr/1430-*.md);
# tools/wiiu/qemu-ppc.ref gives qemu-ppc for TARGET=wiiu-linux
# (docs/adr/1431-*.md). The image is pulled from each registry in turn
# (QBOOSTER_PULL_REGISTRIES, default mirror.gcr.io docker.io), each pull retried
# after 5, 15 and 45 s, and the file is copied out of it. Nothing is installed
# on the host. Prints the path.
#
# usage: scripts/fetch-qemu.sh [REF]
#
# Environment: QBOOSTER_ENGINE (podman or docker, default: podman if found).
set -euo pipefail

ROOT=$(cd "$(dirname "$0")/.." && pwd -P)
[ $# -le 1 ] || { sed -n '17p' "$0" | sed 's/^# //' >&2; exit 2; }
REF=${1:-$ROOT/tools/vita/qemu.ref}
line=$(grep -v '^#' "$REF" | grep -v '^[[:space:]]*$' | head -n 1)
ref=${line%% *} path=${line#* }
repo=${ref%%[:@]*} digest=${ref#*@}
case $digest in sha256:*) ;; *) echo "fetch-qemu: no digest in $REF" >&2; exit 2 ;; esac
case $path in /*) ;; *) echo "fetch-qemu: no path in $REF" >&2; exit 2 ;; esac
name=$(basename "$path" -static)
OUT=$ROOT/build/qemu/$name
stamp=$ROOT/build/qemu/$name.ref

if [ -x "$OUT" ] && [ "$(cat "$stamp" 2>/dev/null)" = "$line" ]; then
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
# an image may have no shell or entry point; create needs a command, never run
cid=$(timeout 120 "$ENGINE" create "$image" "$path" </dev/null)
status=0
timeout 120 "$ENGINE" cp "$cid:$path" "$OUT.tmp" </dev/null >&2 || status=$?
timeout 120 "$ENGINE" rm "$cid" </dev/null >/dev/null || true
[ "$status" = 0 ] || { echo "fetch-qemu: cannot copy $path out of $image" >&2; exit 1; }
chmod +x "$OUT.tmp"
mv "$OUT.tmp" "$OUT"
printf '%s\n' "$line" >"$stamp"
echo "$OUT"
