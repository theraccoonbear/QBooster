#!/usr/bin/env bash
# Milestone M4 audio oracle (#53): SSS's offline audio renderers,
# tools/musrender.bas (music cues) and tools/voicerender.bas (the speech
# synthesizer), built with qbooster must write the same files, byte for byte,
# as the qb64pe builds.
#
# usage: scripts/sss-audio-oracle.sh           qbooster builds; compare with the recorded sums
#        scripts/sss-audio-oracle.sh --bless   qb64pe builds; (re)write the recorded sums
#        scripts/sss-audio-oracle.sh --check   qb64pe builds; compare with the recorded sums,
#                                              writing nothing
#
# Each mode builds both tools and makes the same renders (RUNS below): every
# music cue for 30 s, two cue sequences, a candidate score loaded over
# music.mus, and voicerender --timings over conformance/sss-audio/voice-lines.txt.
# Every file a render writes (WAVs, voicerender's manifest.tsv) and each run's
# standard output, with the output directory replaced by "OUT", is listed as
# (standard error is kept in build/ but not compared: the qb64pe builds print
# ALSA messages there when the host has no sound card)
# "sha256 size path" and compared with conformance/sss-audio/expected.txt.
# That file is only ever written by --bless from the qb64pe builds; its header
# names the qb64pe version and the SSS commit it was made from, and a qbooster
# run fails when sss.ref pins another commit (re-bless after moving the pin).
#
# --bless and --check need qb64pe. qb64pe resolves SSS's $EMBED paths
# ('assets/...') against its install directory, so the compile links
# <install>/assets to the SSS checkout's assets/ (under the install lock,
# scripts/with-qb64pe-lock.sh) and removes the link afterwards. An install that
# already has an assets/ entry pointing elsewhere is left alone and the run
# fails: use the dev container, whose install is a private copy
# (scripts/dev.sh scripts/sss-audio-oracle.sh --bless).
#
# Outputs go under build/sss-audio/<qbooster|qb64pe>/ (out/ holds the renders,
# sums.txt the listing); the SSS tree is never written.
# Expected sums are from x86-64 Linux (ADR-1036); the renders use the host's
# libm (SIN, EXP, ...), so on another host a difference can come from libm.
#
# Environment: SSS_DIR (default: scripts/fetch-sss.sh), CC, QB64PE,
# QBOOSTER_COMPILE_TIMEOUT (seconds per qb64pe compile, default 300),
# QBOOSTER_RUN_TIMEOUT (seconds per render, default 120).
set -uo pipefail

ROOT=$(cd "$(dirname "$0")/.." && pwd -P)
CC=${CC:-cc}
RUN_TIMEOUT=${QBOOSTER_RUN_TIMEOUT:-120}
COMPILE_TIMEOUT=${QBOOSTER_COMPILE_TIMEOUT:-300}
DATA="$ROOT/conformance/sss-audio"
EXPECTED="$DATA/expected.txt"
TOOLS="musrender voicerender"

die() { echo "sss-audio-oracle: $*" >&2; exit 2; }

# Internal: --qb64pe-build SSS SRC EXE, run by qb64pe_build under the install lock.
if [ "${1:-}" = --qb64pe-build ]; then
    sss=$2 src=$3 exe=$4
    qdir=$(dirname "$(realpath "$QB64PE")")
    made=
    if [ -L "$qdir/assets" ] || [ -e "$qdir/assets" ]; then
        [ "$(realpath "$qdir/assets" 2>/dev/null)" = "$(realpath "$sss/assets")" ] ||
            die "$qdir/assets exists and is not a link to $sss/assets; run in the dev container (scripts/dev.sh $0 ...)"
    else
        ln -s "$sss/assets" "$qdir/assets" || die "cannot link $qdir/assets"
        made=1
    fi
    timeout "$COMPILE_TIMEOUT" "$QB64PE" -x -q -m "$sss/$src" -o "$exe" </dev/null
    status=$?
    [ -z "$made" ] || rm -f "$qdir/assets"
    exit "$status"
fi

MODE=qbooster
case "${1:-}" in
--bless) MODE=bless ;;
--check) MODE=check ;;
"") ;;
*) die "usage: $0 [--bless | --check]" ;;
esac
BUILDER=qbooster
[ "$MODE" = qbooster ] || BUILDER=qb64pe
OUT="$ROOT/build/sss-audio/$BUILDER"

cd "$ROOT" || exit 2
SSS=${SSS_DIR:+$(SSS_DIR=$SSS_DIR scripts/fetch-sss.sh | tail -n 1)}
[ -n "$SSS" ] || SSS=$(scripts/fetch-sss.sh | tail -n 1)
[ -f "$SSS/tools/musrender.bas" ] || die "no tools/musrender.bas in $SSS"
SSS=$(cd "$SSS" && pwd -P)
SSS_SHA=$(git -C "$SSS" rev-parse HEAD 2>/dev/null || echo unknown)
PIN=$(grep -v '^#' sss.ref | tr -d '[:space:]')

if [ "$MODE" = qbooster ]; then
    [ -f "$EXPECTED" ] || die "no $EXPECTED; bless it with scripts/dev.sh $0 --bless"
    rec=$(sed -n 's/^# sss: //p' "$EXPECTED")
    [ "$rec" = "$PIN" ] || die "expected.txt was blessed for SSS $rec, sss.ref pins $PIN: re-bless with scripts/dev.sh $0 --bless"
    timeout 300 make --no-print-directory -s all >/dev/null 2>&1 || die "build failed"
    CFLAGS=$(make --no-print-directory -s print-cflags)
    LIBS=$(make --no-print-directory -s print-libs)
else
    QB64PE=${QB64PE:-$(command -v qb64pe || true)}
    [ -n "$QB64PE" ] && [ -x "$QB64PE" ] || die "qb64pe not found; set QB64PE=/path/to/qb64pe"
    export QB64PE
    QVER=$(timeout 20 "$QB64PE" -v </dev/null 2>&1 | grep -m1 -i 'qb64' | tr -d '\r')
fi

rm -rf "$OUT"
mkdir -p "$OUT/bin" "$OUT/out"

for t in $TOOLS; do
    exe="$OUT/bin/$t"
    if [ "$BUILDER" = qbooster ]; then
        # from the SSS root: its $EMBED paths are relative to the working directory (ADR-0015)
        (cd "$SSS" && timeout 60 "$ROOT/build/qbooster" "tools/$t.bas" -o "$OUT/bin/$t.c") \
            </dev/null >"$OUT/bin/$t.log" 2>&1 || { head -n 5 "$OUT/bin/$t.log" >&2; die "qbooster rejected tools/$t.bas"; }
        # shellcheck disable=SC2086
        timeout 300 scripts/cc-program.sh "$exe" "$OUT/bin/$t.c" "$CC" $CFLAGS -Iruntime/core -- $LIBS \
            </dev/null >>"$OUT/bin/$t.log" 2>&1 || { head -n 20 "$OUT/bin/$t.log" >&2; die "cc failed for tools/$t.bas"; }
    else
        "$ROOT/scripts/with-qb64pe-lock.sh" "$0" --qb64pe-build "$SSS" "tools/$t.bas" "$exe" \
            >"$OUT/bin/$t.log" 2>&1 || true
        [ -x "$exe" ] || { tail -n 20 "$OUT/bin/$t.log" >&2; die "qb64pe failed for tools/$t.bas"; }
    fi
done

# NAME|TOOL ARGS...; @OUT is the run's output directory, @DATA conformance/sss-audio.
# Relative paths in ARGS resolve against _STARTDIR$, the SSS root.
RUNS=(
    "mus-all|musrender all 30 @OUT"
    "seq-intro|musrender seq silence:4,crawl:8,emperor:6 @OUT"
    "seq-game|musrender seq silence:2,title:6,lvl1:6,boss:6,gameover:4 @OUT"
    "mus-candidate|musrender --mus assets/music/theme1.mus game 20 @OUT"
    "voice|voicerender --timings @DATA/voice-lines.txt @OUT"
)
failed=0
for r in "${RUNS[@]}"; do
    name=${r%%|*}
    cmd=${r#*|}
    dir="$OUT/out/$name"
    mkdir -p "$dir"
    cmd=${cmd//@OUT/$dir}
    cmd=${cmd//@DATA/$DATA}
    read -r -a argv <<<"$cmd"
    tool=${argv[0]}
    (cd "$SSS" && timeout "$RUN_TIMEOUT" "$OUT/bin/$tool" "${argv[@]:1}" </dev/null 2>"$OUT/$name.err" | head -c 1048576 >"$OUT/$name.raw"
        exit "${PIPESTATUS[0]}")
    status=$?
    sed -e "s|$dir|OUT|g" "$OUT/$name.raw" >"$dir.out"
    rm -f "$OUT/$name.raw"
    if [ "$status" -ne 0 ]; then
        echo "sss-audio-oracle: $name: $tool exited $status" >&2
        head -n 5 "$dir.out" >&2
        tail -n 5 "$OUT/$name.err" >&2
        failed=1
    fi
done
[ "$failed" -eq 0 ] || exit 1

(cd "$OUT/out" && find . -type f | sed 's|^\./||' | LC_ALL=C sort | while IFS= read -r f; do
    printf '%s %s %s\n' "$(sha256sum "$f" | cut -d' ' -f1)" "$(wc -c <"$f" | tr -d ' ')" "$f"
done) >"$OUT/sums.txt"
n=$(wc -l <"$OUT/sums.txt" | tr -d ' ')

if [ "$MODE" = bless ]; then
    {
        echo "# Written by scripts/sss-audio-oracle.sh --bless from the qb64pe builds; never edit by hand."
        echo "# qb64pe: $QVER"
        echo "# sss: $SSS_SHA"
        echo "# host: $(uname -s) $(uname -m)"
        cat "$OUT/sums.txt"
    } >"$EXPECTED"
    echo "sss-audio-oracle: blessed $n files from $QVER, SSS $SSS_SHA"
    exit 0
fi

if diff <(grep -v '^#' "$EXPECTED") "$OUT/sums.txt" >"$OUT/diff.txt"; then
    echo "sss-audio-oracle: $BUILDER builds match: $n files (SSS ${SSS_SHA:0:12})"
    exit 0
fi
echo "sss-audio-oracle: $BUILDER builds differ from $EXPECTED (< expected, > $BUILDER):"
head -n 60 "$OUT/diff.txt"
exit 1
