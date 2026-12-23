#!/usr/bin/env bash
# Runs an imgdiff build (SSS's tools/imgdiff.bas) on a fixed set of image pairs
# from SSS's render goldens and prints, for each, its exit status, its output and
# the SHA-256 of the diff image it wrote. scripts/sss-game-oracle.sh --bless
# records this for the qb64pe build in conformance/sss-game/imgdiff.txt;
# scripts/sss-render.sh compares the qbooster build's with it before it trusts
# that build's verdicts.
#
# usage: scripts/sss-imgdiff-check.sh IMGDIFF SSS_DIR WORK_DIR
#
# The pairs cover: identical images, differing frames with and without masks,
# tolerances below and above the largest channel delta, --max-frac, the diff
# image, and each argument and file error (exit 2). The runs are made from
# WORK_DIR (emptied first), which holds a link to the goldens, so relative paths
# resolve against it (imgdiff takes them from _STARTDIR$); WORK_DIR's path is
# printed as WORK.
set -uo pipefail

[ $# -eq 3 ] || { echo "usage: $0 IMGDIFF SSS_DIR WORK_DIR" >&2; exit 2; }
IMGDIFF=$1 SSS=$2 WORK=$3
rm -rf "$WORK"
mkdir -p "$WORK"
WORK=$(cd "$WORK" && pwd -P)
# On Windows (MSYS2) imgdiff names the folder with a drive letter: D:/a/... for /d/a/...
WORK_W=$(cd "$WORK" && pwd -W 2>/dev/null) || WORK_W=$WORK
ln -s "$SSS/tests/render/golden" "$WORK/golden"
cp "$SSS/tests/render/scenes/title.txt" "$WORK/not-an-image.png"

G=golden
MASK=120,224,200,16
PAIRS=(
    "same|$G/title-100.png $G/title-100.png"
    "frames|$G/title-100.png $G/title-160.png --diff d-frames.png"
    "frames-mask|$G/title-100.png $G/title-160.png --mask $MASK --diff d-frames-mask.png"
    "frames-masks|$G/title-100.png $G/title-160.png --mask $MASK --mask 0,0,160,120 --diff d-frames-masks.png"
    "frames-tol|$G/title-100.png $G/title-160.png --tol 40 --diff d-frames-tol.png"
    "frames-tol-all|$G/title-100.png $G/title-160.png --tol 255"
    "frames-frac|$G/title-100.png $G/title-160.png --max-frac 0.5"
    "frames-frac-low|$G/title-100.png $G/title-160.png --max-frac 0.0001"
    "scenes|$G/dock-60.png $G/boss3-360.png --diff d-scenes.png"
    "scenes-tol|$G/boss3-360.png $G/boss3-440.png --tol 8 --max-frac 0.25 --diff d-scenes-tol.png"
    "consent|$G/consent-30.png $G/consent_pad-30.png"
    "missing|$G/title-100.png $G/no-such-golden.png"
    "not-image|$G/title-100.png not-an-image.png"
    "one-arg|$G/title-100.png"
    "three-args|$G/title-100.png $G/title-100.png $G/title-160.png"
    "unknown-option|$G/title-100.png $G/title-100.png --bogus"
    "bad-mask|$G/title-100.png $G/title-160.png --mask 1,2,3"
)
for p in "${PAIRS[@]}"; do
    name=${p%%|*}
    read -r -a argv <<<"${p#*|}"
    out=$(cd "$WORK" && timeout 60 "$IMGDIFF" "${argv[@]}" </dev/null 2>/dev/null | head -c 4096; exit "${PIPESTATUS[0]}")
    status=$?
    diffsum=none
    for a in "${argv[@]}"; do
        case $a in d-*.png) [ -f "$WORK/$a" ] && diffsum=$(sha256sum "$WORK/$a" | cut -d' ' -f1) ;; esac
    done
    printf 'pair %s: exit %s, diff %s\n' "$name" "$status" "$diffsum"
    printf '%s\n' "$out" | tr -d '\r' | sed -e "s|$WORK_W|WORK|g" -e "s|$WORK|WORK|g" -e 's/^/  /'
done
