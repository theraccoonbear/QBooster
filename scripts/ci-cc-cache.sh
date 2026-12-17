#!/usr/bin/env bash
# CI: the object cache of scripts/cc-cached.sh, kept between runs by
# .github/actions/cc-cache (docs/adr/1307-*.md).
#
# usage: scripts/ci-cc-cache.sh prefix NAME   print prefix=cc-NAME-<dev image ID>-
#        scripts/ci-cc-cache.sh begin DIR     clear DIR's records of the last job
#        scripts/ci-cc-cache.sh end DIR       report hits and stores, drop the
#                                             entries this job did not use, print
#                                             save=true if it stored any
#
# The prefix names the dev image by its ID (the digest of its configuration,
# which changes with any layer), so a cache is only ever restored into the
# toolchain that wrote it. The entries' own names cover the compile's inputs
# in full (scripts/cc-cached.sh); the prefix only keeps another image's
# entries from being downloaded for nothing.
set -euo pipefail

ROOT=$(cd "$(dirname "$0")/.." && pwd -P)
case "${1:-}:${2:-}" in
prefix:?*)
    engine=${QBOOSTER_ENGINE:-docker}
    id=$("$engine" image inspect --format '{{.Id}}' "$("$ROOT/scripts/dev.sh" --tag)")
    id=${id#sha256:}
    [ -n "$id" ] || { echo "ci-cc-cache: no image ID" >&2; exit 2; }
    echo "prefix=cc-$2-$id-"
    ;;
begin:?*)
    mkdir -p "$2"
    rm -f "$2/.used" "$2/.stored"
    echo "ci-cc-cache: $(find "$2" -maxdepth 1 -name '*.o' | wc -l | tr -d ' ') objects restored in $2" >&2
    ;;
end:?*)
    dir=$2
    mkdir -p "$dir"
    touch "$dir/.used" "$dir/.stored"
    stored=$(sort -u "$dir/.stored" | wc -l | tr -d ' ')
    hits=$(sort -u "$dir/.used" | grep -vxF -f "$dir/.stored" | wc -l | tr -d ' ' || true)
    dropped=0
    for f in "$dir"/*; do
        [ -e "$f" ] || continue
        name=${f##*/}
        if [[ $name == *.o ]] && grep -qxF "${name%.o}" "$dir/.used"; then
            continue
        fi
        rm -f "$f"
        dropped=$((dropped + 1))
    done
    echo "ci-cc-cache: $dir: $hits hits, $stored stored, $dropped dropped" >&2
    if [ "$stored" -gt 0 ]; then echo save=true; else echo save=false; fi
    ;;
*)
    sed -n '5,9p' "$0" | sed 's/^# \{0,1\}//' >&2
    exit 2
    ;;
esac
