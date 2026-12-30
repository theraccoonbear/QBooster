#!/usr/bin/env bash
# The qb64pe side of the SSS game checks (#48, #49, #52): builds SSS's game and
# tools/imgdiff.bas with qb64pe at the commit pinned by sss.ref and records, in
# conformance/sss-game/, what the qbooster builds are compared with.
#
# usage: scripts/dev.sh scripts/sss-game-oracle.sh --bless   (re)write the records
#        scripts/dev.sh scripts/sss-game-oracle.sh --check   compare, writing nothing
#
# Records (each written only by --bless, never by hand; the header names the
# qb64pe version and the SSS commit):
#   cli.txt              sss --version and --help (scripts/sss-cli.sh); checked by
#                        scripts/sss-game.sh
#   imgdiff.txt          imgdiff on fixed image pairs (scripts/sss-imgdiff-check.sh);
#                        checked by scripts/sss-render.sh
#   render-baseline.txt  the render scenes as the qb64pe build renders them
#                        (scripts/sss-render.sh --qb64pe): scene, group, pass or
#                        differ, and each frame's verdict against SSS's goldens.
#                        SSS does not gate its gameplay goldens, so some may be
#                        stale; the scenes that pass here are the render targets.
#   milestones/CASE.log  milestones.log of each scripted run
#                        (scripts/sss-playthrough.sh --qb64pe); checked byte for
#                        byte by scripts/sss-playthrough.sh
#
# Needs qb64pe, xvfb-run and libcurl's development files: the dev container has
# them, and its qb64pe install is a private copy (scripts/sss-game.sh links
# <install>/assets for the compile). The qb64pe runs are under Xvfb, as SSS's own
# runners run them.
#
# Environment: SSS_DIR (default: scripts/fetch-sss.sh), QB64PE.
set -uo pipefail

ROOT=$(cd "$(dirname "$0")/.." && pwd -P)
DATA="$ROOT/conformance/sss-game"

die() { echo "sss-game-oracle: $*" >&2; exit 2; }

case "${1:-}" in
--bless) MODE=bless ;;
--check) MODE=check ;;
*) die "usage: $0 --bless | --check" ;;
esac

cd "$ROOT" || exit 2
SSS=${SSS_DIR:+$(SSS_DIR=$SSS_DIR scripts/fetch-sss.sh | tail -n 1)}
[ -n "$SSS" ] || SSS=$(scripts/fetch-sss.sh | tail -n 1)
SSS=$(cd "$SSS" && pwd -P)
SSS_SHA=$(git -C "$SSS" rev-parse HEAD 2>/dev/null || echo unknown)
QB64PE=${QB64PE:-$(command -v qb64pe || true)}
[ -n "$QB64PE" ] && [ -x "$QB64PE" ] || die "qb64pe not found; run in the dev container (scripts/dev.sh $0 $1)"
command -v xvfb-run >/dev/null || die "xvfb-run not found; run in the dev container (scripts/dev.sh $0 $1)"
QVER=$(timeout 20 "$QB64PE" -v </dev/null 2>&1 | grep -m1 -i 'qb64' | tr -d '\r')
export SSS_DIR="$SSS"

OUT="$ROOT/build/sss-game-oracle"
rm -rf "$OUT"
mkdir -p "$OUT/milestones"

scripts/sss-game.sh --qb64pe sss.bas tools/imgdiff.bas || die "the qb64pe build failed"
GAME="$ROOT/build/sss-game/qb64pe"

xvfb-run -a -s "-screen 0 1280x720x24" scripts/sss-cli.sh "$GAME/sss" "$OUT/cli-run" >"$OUT/cli.txt" 2>&1 </dev/null
scripts/sss-imgdiff-check.sh "$GAME/imgdiff" "$SSS" "$OUT/imgdiff-run" >"$OUT/imgdiff.txt" 2>&1
scripts/sss-render.sh --qb64pe --no-build
cut -f 1-4 "$ROOT/build/sss-render/qb64pe/results.tsv" >"$OUT/render-baseline.txt"
scripts/sss-playthrough.sh --qb64pe --no-build
for c in playthrough tutorial waiver gated; do
    f="$ROOT/build/sss-playthrough/qb64pe/$c/milestones.log"
    [ -s "$f" ] || die "the qb64pe $c run wrote no milestones.log"
    cp "$f" "$OUT/milestones/$c.log"
done

FILES=(cli.txt imgdiff.txt render-baseline.txt milestones/playthrough.log milestones/tutorial.log
    milestones/waiver.log milestones/gated.log)

if [ "$MODE" = bless ]; then
    mkdir -p "$DATA/milestones"
    for f in "${FILES[@]}"; do
        {
            echo "# Written by scripts/sss-game-oracle.sh --bless from the qb64pe build; never edit by hand."
            echo "# qb64pe: $QVER"
            echo "# sss: $SSS_SHA"
            echo "# host: $(uname -s) $(uname -m)"
            cat "$OUT/$f"
        } >"$DATA/$f"
    done
    echo "sss-game-oracle: blessed ${#FILES[@]} files from $QVER, SSS $SSS_SHA"
    exit 0
fi

fail=0
for f in "${FILES[@]}"; do
    if [ ! -f "$DATA/$f" ]; then
        echo "sss-game-oracle: no $DATA/$f"
        fail=1
    elif [ "$(sed -n 's/^# sss: //p' "$DATA/$f")" != "$SSS_SHA" ]; then
        echo "sss-game-oracle: $f was blessed for another SSS commit; re-bless"
        fail=1
    elif ! diff <(grep -v '^#' "$DATA/$f") "$OUT/$f" >"$OUT/diff.txt"; then
        echo "sss-game-oracle: the qb64pe build no longer gives conformance/sss-game/$f (< recorded, > now):"
        head -n 20 "$OUT/diff.txt"
        fail=1
    fi
done
[ "$fail" -eq 1 ] || echo "sss-game-oracle: the qb64pe build matches ${#FILES[@]} records ($QVER, SSS ${SSS_SHA:0:12})"
exit "$fail"
