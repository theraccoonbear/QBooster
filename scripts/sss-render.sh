#!/usr/bin/env bash
# Milestone M3 render harness (#49): SSS's render scenes, run by SSS's own
# tests/render/run.sh with the game built by scripts/sss-game.sh, compared with
# SSS's goldens exactly as SSS compares them (tools/imgdiff.bas, tolerance 0,
# the scenes' masks).
#
# usage: scripts/sss-render.sh [--qb64pe] [--no-build] [-j N] [--part K/N] [--list] [SCENE ...]
#
#   (default)  qbooster builds of sss.bas and tools/imgdiff.bas; checks imgdiff
#              against conformance/sss-game/imgdiff.txt, then gates on the ratchet
#   --qb64pe   qb64pe builds, run under the real xvfb-run (dev container only:
#              scripts/dev.sh scripts/sss-render.sh --qb64pe); reports, no gate.
#              scripts/sss-game-oracle.sh uses it to record the qb64pe baseline.
#   --no-build use the builds scripts/sss-game.sh already made
#   -j N       scenes at once (default QBOOSTER_JOBS, else the number of CPUs)
#   --part K/N part K of N of all scenes: they are dealt out in the order in which they start
#   --list     print the scenes in the order in which they start, and run nothing
#   SCENE      only these scenes (names of tests/render/scenes/*.txt); default all
#
# Each scene runs in a launch tree of its own, build/sss-render/<builder>/tree/SCENE:
# symlinks to the SSS root's entries, with tests/render/ holding links to SSS's
# run.sh, scenes/, golden/ and fixtures/ (the saved settings a scene starts with;
# run.sh finds the root from its own path, and writes out/ here, not in the SSS
# tree), tools/buildqb linked to scripts/sss-shims/buildqb
# and builds/ linking the prebuilt sss and imgdiff. run.sh runs there as
# "run.sh --no-build SCENE", with stdin from /dev/null and a wall-clock limit
# (QBOOSTER_RENDER_TIMEOUT, default 300 s). For the qbooster builds,
# scripts/sss-shims/ is first on PATH: its xvfb-run runs the game directly,
# because the headless backend needs no X server.
#
# The scenes that take longest start first: slingshot2*, which take minutes each under qemu (#540), then by
# the last frame that is compared.
#
# Results: build/sss-render/<builder>/results.tsv, one line per scene:
#   scene, group, status (pass, differ: a frame does not match its golden, or error:
#   no screenshot, a non-zero exit or a timeout), frames ("100:match 160:differ"), seconds
# and for each scene log/SCENE.log (run.sh's output) and out/SCENE/ (the
# screenshots, and diff-N.png for each frame that differs: red differs, blue masked).
#
# Ratchet (qbooster builds): conformance/sss-render-passing.txt lists the scenes
# that must pass; the exit status is non-zero only when one of them does not (or
# imgdiff disagrees with the qb64pe build's). SSS itself does not gate its
# gameplay scenes (GAMEPLAY_GATING=0 in run.sh); this harness gates every listed
# scene, whatever its group. conformance/sss-game/render-baseline.txt records
# which scenes the qb64pe build matches (scripts/sss-game-oracle.sh); a scene
# that passes and is not listed is reported so it can be added.
#
# Environment: SSS_DIR (default: scripts/fetch-sss.sh), CC, QB64PE,
# QBOOSTER_JOBS, QBOOSTER_RENDER_TIMEOUT.
set -uo pipefail

ROOT=$(cd "$(dirname "$0")/.." && pwd -P)
RUN_TIMEOUT=${QBOOSTER_RENDER_TIMEOUT:-300}
RATCHET="$ROOT/conformance/sss-render-passing.txt"
BASELINE="$ROOT/conformance/sss-game/render-baseline.txt"
IMGDIFF_EXPECTED="$ROOT/conformance/sss-game/imgdiff.txt"

die() { echo "sss-render: $*" >&2; exit 2; }

BUILDER=qbooster
BUILD=1
PART=
LIST=0
JOBS=${QBOOSTER_JOBS:-$(nproc 2>/dev/null || getconf _NPROCESSORS_ONLN 2>/dev/null || echo 1)}
while [ $# -gt 0 ]; do
    case $1 in
    --qb64pe) BUILDER=qb64pe ;;
    --no-build) BUILD=0 ;;
    -j) [ $# -ge 2 ] || die "-j needs a number"; JOBS=$2; shift ;;
    -j*) JOBS=${1#-j} ;;
    --part) [[ ${2:-} =~ ^([1-9])/([1-9])$ ]] && [ "${BASH_REMATCH[1]}" -le "${BASH_REMATCH[2]}" ] || die "--part needs K/N"; PART=$2; shift ;;
    --list) LIST=1 ;;
    -*) die "usage: $0 [--qb64pe] [--no-build] [-j N] [--part K/N] [--list] [SCENE ...]" ;;
    *) break ;;
    esac
    shift
done
case $JOBS in
'' | *[!0-9]* | 0*) die "job count must be a positive integer, not '$JOBS'" ;;
esac

cd "$ROOT" || exit 2
SSS=${SSS_DIR:+$(SSS_DIR=$SSS_DIR scripts/fetch-sss.sh | tail -n 1)}
[ -n "$SSS" ] || SSS=$(scripts/fetch-sss.sh | tail -n 1)
[ -x "$SSS/tests/render/run.sh" ] || die "no tests/render/run.sh in $SSS"
SSS=$(cd "$SSS" && pwd -P)

if [ $# -gt 0 ]; then
    [ -z "$PART" ] || die "--part is a part of all scenes"
    scenes=("$@")
else
    # in byte order, whatever the host's locale
    mapfile -t scenes < <(for f in "$SSS"/tests/render/scenes/*.txt; do basename "$f" .txt; done | LC_ALL=C sort)
fi
mapfile -t order < <(for s in "${scenes[@]}"; do
    last=$(sed -n 's/^#! *shots: *//p' "$SSS/tests/render/scenes/$s.txt" 2>/dev/null | tr -s ', ' '\n' | sort -n | tail -n 1)
    case $s in slingshot2*) last=1000000 ;; esac
    printf '%s\t%s\n' "${last:-0}" "$s"
done | LC_ALL=C sort -t "$(printf '\t')" -k1,1nr -k2,2 | cut -f 2)
if [ -n "$PART" ]; then
    # a scene that has to pass and is in no part would go unnoticed
    gone=$(grep -v -e '^[[:space:]]*#' -e '^[[:space:]]*$' "$RATCHET" | tr -d '\r' | grep -vxF -f <(printf '%s\n' "${scenes[@]}"))
    [ -z "$gone" ] || die "SSS has no scene $gone, which conformance/sss-render-passing.txt lists"
    mapfile -t order < <(printf '%s\n' "${order[@]}" | awk -v k="${PART%/*}" -v n="${PART#*/}" 'NR % n == k % n')
    mapfile -t scenes < <(printf '%s\n' "${order[@]}" | LC_ALL=C sort)
    set -- "${scenes[@]}"
fi
if [ "$LIST" = 1 ]; then
    printf '%s\n' "${order[@]}"
    exit
fi

if [ "$BUILDER" = qbooster ]; then
    [ "$BUILD" = 0 ] || scripts/sss-game.sh sss.bas tools/imgdiff.bas || die "scripts/sss-game.sh failed"
    GAME="$ROOT/build/sss-game"
    PATH="$ROOT/scripts/sss-shims:$PATH"
else
    [ "$BUILD" = 0 ] || scripts/sss-game.sh --qb64pe sss.bas tools/imgdiff.bas || die "scripts/sss-game.sh --qb64pe failed"
    GAME="$ROOT/build/sss-game/qb64pe"
    command -v xvfb-run >/dev/null || die "xvfb-run not found; run in the dev container (scripts/dev.sh $0 --qb64pe)"
fi
[ -x "$GAME/sss" ] && [ -x "$GAME/imgdiff" ] || die "no $GAME/sss or $GAME/imgdiff (build them with scripts/sss-game.sh)"
export PATH

OUT="$ROOT/build/sss-render/$BUILDER"
rm -rf "$OUT"
mkdir -p "$OUT/tree" "$OUT/log" "$OUT/out" "$OUT/res"

group_of() {
    if [ "$(sed -n 's/^#! *group: *//p' "$SSS/tests/render/scenes/$1.txt" 2>/dev/null)" = gameplay ]; then
        echo gameplay
    else
        echo ui
    fi
}

make_tree() { # SCENE
    local t="$OUT/tree/$1" p name
    mkdir -p "$t/tests/render" "$t/tools" "$t/builds"
    for p in "$SSS"/* "$SSS"/.[!.]*; do
        [ -e "$p" ] || continue
        name=$(basename "$p")
        case $name in .git | builds | tests | tools) continue ;; esac
        ln -s "$p" "$t/$name"
    done
    for p in "$SSS"/tests/*; do
        [ "$(basename "$p")" = render ] || ln -s "$p" "$t/tests/$(basename "$p")"
    done
    for p in run.sh scenes golden fixtures; do
        [ ! -e "$SSS/tests/render/$p" ] || ln -s "$SSS/tests/render/$p" "$t/tests/render/$p"
    done
    for p in "$SSS"/tools/*; do
        [ "$(basename "$p")" = buildqb ] || ln -s "$p" "$t/tools/$(basename "$p")"
    done
    ln -s "$ROOT/scripts/sss-shims/buildqb" "$t/tools/buildqb"
    ln -s "$GAME/sss" "$t/builds/sss"
    ln -s "$GAME/imgdiff" "$t/builds/imgdiff"
}

# One scene through run.sh; leaves res/SCENE.tsv.
render_scene() { # SCENE
    local s=$1 t="$OUT/tree/$1" log="$OUT/log/$1.log" began=$SECONDS status frames fr verdict result shots
    make_tree "$s"
    (cd "$t" && timeout "$RUN_TIMEOUT" tests/render/run.sh --no-build "$s" </dev/null >"$log" 2>&1)
    status=$?
    [ -d "$t/tests/render/out/$s" ] && mv "$t/tests/render/out/$s" "$OUT/out/$s"
    shots=$(sed -n 's/^#! *shots: *//p' "$SSS/tests/render/scenes/$s.txt" 2>/dev/null | tr ',' ' ')
    frames=
    result=pass
    for fr in $shots; do
        if grep -q "^    frame $fr ok:" "$log"; then
            verdict=match
        elif grep -q "^    FAIL frame $fr doesn't match" "$log"; then
            verdict=differ
            result=differ
        else
            verdict=none
            result=error
        fi
        frames="$frames $fr:$verdict"
    done
    [ -n "$shots" ] || result=error
    if [ "$status" -eq 124 ]; then
        result=error
        echo "sss-render: timed out after ${RUN_TIMEOUT}s" >>"$log"
    elif [ "$status" -ne 0 ] && [ "$status" -ne 1 ]; then
        result=error
    fi
    printf '%s\t%s\t%s\t%s\t%s\n' "$s" "$(group_of "$s")" "$result" "${frames# }" "$((SECONDS - began))" >"$OUT/res/$s.tsv"
}

trap 'kill $(jobs -p) 2>/dev/null; exit 130' INT TERM
start=$SECONDS
for s in "${order[@]}"; do
    [ -f "$SSS/tests/render/scenes/$s.txt" ] || die "no scene $s in $SSS/tests/render/scenes"
    while [ "$(jobs -rp | wc -l)" -ge "$JOBS" ]; do
        wait -n 2>/dev/null || true
    done
    render_scene "$s" </dev/null >/dev/null 2>&1 &
done
wait
secs=$((SECONDS - start))

: >"$OUT/results.tsv"
for s in "${scenes[@]}"; do
    if [ -f "$OUT/res/$s.tsv" ]; then
        cat "$OUT/res/$s.tsv" >>"$OUT/results.tsv"
    else
        printf '%s\t%s\terror\t\n' "$s" "$(group_of "$s")" >>"$OUT/results.tsv"
    fi
done

echo "SSS render scenes, $BUILDER build (SSS $(git -C "$SSS" rev-parse --short=12 HEAD 2>/dev/null || echo unknown))"
awk -F'\t' '{ printf "%-20s %-9s %-7s %4ss %s\n", $1, $2, $3, $5, $4 }' "$OUT/results.tsv"
n_scenes=$(wc -l <"$OUT/results.tsv" | tr -d ' ')
n_pass=$(awk -F'\t' '$3 == "pass"' "$OUT/results.tsv" | wc -l | tr -d ' ')
n_frames=$(awk -F'\t' '{ n += split($4, a, " ") } END { print n + 0 }' "$OUT/results.tsv")
n_match=$(awk -F'\t' '{ n += gsub(/:match/, "", $4) } END { print n + 0 }' "$OUT/results.tsv")
echo
echo "scenes passing: $n_pass of $n_scenes; frames matching: $n_match of $n_frames (${secs}s, $JOBS at once)"
for s in $(awk -F'\t' '$3 == "error" { print $1 }' "$OUT/results.tsv"); do
    echo "  $s: error; last lines of build/sss-render/$BUILDER/log/$s.log:"
    tail -n 3 "$OUT/log/$s.log" | sed 's/^/    /'
done
[ "$BUILDER" = qbooster ] || exit 0

fail=0
# imgdiff built by qbooster against the qb64pe build's recorded results
if [ -f "$IMGDIFF_EXPECTED" ]; then
    scripts/sss-imgdiff-check.sh "$GAME/imgdiff" "$SSS" "$OUT/imgdiff" >"$OUT/imgdiff.txt" 2>&1
    if diff <(grep -v '^#' "$IMGDIFF_EXPECTED") "$OUT/imgdiff.txt" >"$OUT/imgdiff.diff"; then
        echo "imgdiff: the qbooster build agrees with the qb64pe build on $(grep -c '^pair' "$OUT/imgdiff.txt") image pairs"
    else
        echo "imgdiff: the qbooster build disagrees with the qb64pe build (< qb64pe, > qbooster):"
        head -n 20 "$OUT/imgdiff.diff"
        fail=1
    fi
else
    echo "imgdiff: no $IMGDIFF_EXPECTED; record it with scripts/dev.sh scripts/sss-game-oracle.sh --bless"
    fail=1
fi

required=()
[ -f "$RATCHET" ] && mapfile -t required < <(grep -v -e '^[[:space:]]*#' -e '^[[:space:]]*$' "$RATCHET" | tr -d '\r')
regressed=()
for s in ${required[@]+"${required[@]}"}; do
    [ $# -eq 0 ] || grep -qx "$s" <<<"$(printf '%s\n' "${scenes[@]}")" || continue
    awk -F'\t' -v s="$s" '$1 == s && $3 == "pass" { f = 1 } END { exit !f }' "$OUT/results.tsv" || regressed+=("$s")
done
newly=()
for s in $(awk -F'\t' '$3 == "pass" { print $1 }' "$OUT/results.tsv"); do
    grep -qx "$s" <<<"$(printf '%s\n' ${required[@]+"${required[@]}"})" || newly+=("$s")
done
[ ${#newly[@]} -eq 0 ] || echo "newly passing: add to conformance/sss-render-passing.txt: ${newly[*]}"
if [ -f "$BASELINE" ]; then
    todo=$(awk -F'\t' '!/^#/ && $3 == "pass" { print $1 }' "$BASELINE" | while read -r s; do
        grep -qx "$s" <<<"$(printf '%s\n' "${scenes[@]}")" || continue
        awk -F'\t' -v s="$s" '$1 == s && $3 == "pass" { f = 1 } END { exit !f }' "$OUT/results.tsv" || printf ' %s' "$s"
    done)
    [ -z "$todo" ] || echo "qb64pe baseline scenes not passing yet:$todo"
fi
if [ ${#regressed[@]} -gt 0 ]; then
    echo "sss-render: ratcheted scenes not passing: ${regressed[*]} (screenshots and diffs: build/sss-render/$BUILDER/out/)"
    fail=1
fi
exit "$fail"
