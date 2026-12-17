#!/usr/bin/env bash
# The expected output of QB64-PE's tests/compile_tests, from qb64pe (ADR-1374).
#
# usage: scripts/qb64pe-tests-oracle.sh [-j N] [ID...]
#        scripts/qb64pe-tests-oracle.sh --key
#
# For every test of scripts/qb64pe-tests-lib.sh's qt_list (or only the IDs
# given, CATEGORY/NAME): compile it with qb64pe as tests/compile_tests.sh does
# (-f:OptimizeCppProgram=true -f:StripDebugSymbols=false -q -m -x), run it under
# xvfb-run as that script does on Linux, and keep what it printed. The
# repository's NAME.output files are never used as the expected output; they
# are only compared with what qb64pe printed here, and the number that differ
# is reported for information.
#
# Writes $OUT (default build/qb64pe-tests/expected):
#   index.tsv    ID, oracle status (ok, exit N, timeout, compile-fail, or
#                excluded: qt_excluded, not compiled or run), and
#                "same"/"differs" against the repository's .output
#   out/FLAT.txt what the program printed (stdout and stderr together)
#   key.txt      the inputs this was made from (--key); scripts/qb64pe-tests.sh
#                refuses an $OUT whose key is not the current one
# Nothing is written to the checkout; the script fails if the checkout has
# changes afterwards.
#
# --key prints those inputs: the pinned commit and sha256 (qb64pe-tests.ref),
# the qb64pe version line, and the sha256 of this script and of
# scripts/qb64pe-tests-lib.sh. CI keys its cache of $OUT on it.
#
# Compiles: qb64pe compiles inside its install, so each compile runs under
# scripts/with-qb64pe-lock.sh. Each of the N workers (-j N, default 1) uses a
# copy of the install of its own, $OUT/../oracle-work/qb64pe-K, with tests/
# linked into it as in a QB64-PE checkout (some tests' $INCLUDE and $EMBED paths
# are relative to qb64pe's directory), so N compiles run at once without
# sharing an install, each under a lock of its own, and the install itself is
# never written to.
#
# Environment: QB64PE (default qb64pe on PATH), QB64PE_TESTS_DIR (see
# scripts/fetch-qb64pe-tests.sh), QBOOSTER_QB64PE_TESTS_EXPECTED ($OUT),
# QBOOSTER_COMPILE_TIMEOUT (seconds per compile, default 300),
# QBOOSTER_RUN_TIMEOUT (seconds per run, default 120: audio_sound_test plays
# its tune in real time), QBOOSTER_XVFB_RUN
# (default xvfb-run).
set -uo pipefail

ROOT=$(cd "$(dirname "$0")/.." && pwd -P)
# shellcheck source=scripts/qb64pe-tests-lib.sh
. "$ROOT/scripts/qb64pe-tests-lib.sh"
OUT=${QBOOSTER_QB64PE_TESTS_EXPECTED:-$ROOT/build/qb64pe-tests/expected}
COMPILE_TIMEOUT=${QBOOSTER_COMPILE_TIMEOUT:-300}
RUN_TIMEOUT=${QBOOSTER_RUN_TIMEOUT:-120}
read -r -a XVFB <<<"${QBOOSTER_XVFB_RUN:-xvfb-run}"
QB64PE=${QB64PE:-$(command -v qb64pe || true)}
JOBS=1

key() {
    local v
    v=$(timeout 20 "$QB64PE" -v </dev/null 2>&1 | grep -m1 -i 'qb64') || v='version unknown'
    grep -E '^(commit|sha256) ' "$ROOT/qb64pe-tests.ref"
    printf 'qb64pe %s\n' "$v"
    (cd "$ROOT" && sha256sum scripts/qb64pe-tests-oracle.sh scripts/qb64pe-tests-lib.sh)
}

[ -n "$QB64PE" ] && [ -x "$QB64PE" ] || { echo "qb64pe-tests-oracle: qb64pe not found; set QB64PE" >&2; exit 2; }
while [ $# -gt 0 ]; do
    case $1 in
    --key) key; exit 0 ;;
    -j) JOBS=${2:-}; shift ;;
    -j*) JOBS=${1#-j} ;;
    *) break ;;
    esac
    shift
done
[[ $JOBS =~ ^[1-9][0-9]*$ ]] || { echo "qb64pe-tests-oracle: job count must be a positive integer" >&2; exit 2; }
command -v "${XVFB[0]}" >/dev/null || {
    echo "qb64pe-tests-oracle: ${XVFB[0]} not found; run it in the dev container: scripts/dev.sh $0" >&2
    exit 2
}

cd "$ROOT" || exit 2
SRC=$(scripts/fetch-qb64pe-tests.sh | tail -n 1) || exit 2
if [ $# -gt 0 ]; then ids=("$@"); else mapfile -t ids < <(qt_list "$SRC"); fi
for t in "${ids[@]}"; do
    [ -f "$SRC/tests/compile_tests/$t.bas" ] || { echo "qb64pe-tests-oracle: no test $t" >&2; exit 2; }
    [ ! -f "$SRC/tests/compile_tests/$t.flags" ] || { echo "qb64pe-tests-oracle: $t has a .flags file, which is not handled" >&2; exit 2; }
done

WORK=$(dirname "$OUT")/oracle-work
rm -rf "$OUT" "$WORK"
mkdir -p "$OUT/out" "$WORK/res" "$WORK/home" "$WORK/claim"
# A null ALSA device as the default: the container and CI runners have no sound
# card, and without a device ALSA prints its errors into the programs' output
printf 'pcm.!default { type null }\nctl.!default { type hw card 0 }\n' >"$WORK/home/.asoundrc"
INSTALL=$(dirname "$(readlink -f "$QB64PE")")
echo "qb64pe-tests-oracle: $(timeout 20 "$QB64PE" -v </dev/null 2>&1 | grep -m1 -i qb64), ${#ids[@]} tests, $JOBS at once"

oracle_test() { # IDX ID QB64PE
    local i=$1 id=$2 qb=$3 flat dir exe st
    flat=$(qt_flat "$id")
    dir=$WORK/run/$flat
    exe=$dir/bin/$flat
    qt_launch_tree "$SRC" "$id" "$dir"
    qt_compile_args "$SRC" "$id"
    if ! (cd "$qt_cwd" && QB64PE=$qb "$ROOT/scripts/with-qb64pe-lock.sh" timeout "$COMPILE_TIMEOUT" \
        "$qb" -f:OptimizeCppProgram=true -f:StripDebugSymbols=false -q -m -x "$qt_src" -o "$exe") \
        </dev/null >"$dir/compile.log" 2>&1 || [ ! -x "$exe" ]; then
        printf '%s\tcompile-fail\n' "$id" >"$WORK/res/$i"
        return
    fi
    qt_run "$id" "$dir" "$exe" "$RUN_TIMEOUT" "$OUT/out/$flat.txt" env HOME="$WORK/home" "${XVFB[@]}" -a
    case $qt_status in
    0) st=ok ;;
    124 | 137) st=timeout ;;
    *) st="exit $qt_status" ;;
    esac
    printf '%s\t%s\n' "$id" "$st" >"$WORK/res/$i"
}

worker() { # K
    local k=$1 qb i
    # tests/ beside qb64pe, as in a QB64-PE checkout: compile_tests resolves some
    # $INCLUDE and $EMBED paths from qb64pe's own directory (include_paths, embed)
    cp -a "$INSTALL" "$WORK/qb64pe-$k" || exit 2
    ln -s "$SRC/tests" "$WORK/qb64pe-$k/tests" || exit 2
    qb=$WORK/qb64pe-$k/$(basename "$QB64PE")
    # each worker takes the next test no other worker has claimed (mkdir is atomic)
    for ((i = 0; i < ${#ids[@]}; i++)); do
        mkdir "$WORK/claim/$i" 2>/dev/null || continue
        if qt_excluded "${ids[$i]}" >/dev/null; then
            printf '%s\texcluded\n' "${ids[$i]}" >"$WORK/res/$i"
        else
            oracle_test "$i" "${ids[$i]}" "$qb"
        fi
    done
}

trap 'kill $(jobs -p) 2>/dev/null; exit 130' INT TERM
for ((k = 0; k < JOBS; k++)); do
    worker "$k" >/dev/null 2>&1 &
done
wait

ok=0 differs=0
: >"$OUT/index.tsv"
for ((i = 0; i < ${#ids[@]}; i++)); do
    id=${ids[$i]}
    st=$(cut -f2 "$WORK/res/$i" 2>/dev/null) || st=
    [ -n "$st" ] || st="no result"
    same=-
    if [ "$st" = ok ]; then
        ok=$((ok + 1))
        # compile_tests.sh compares through $(...), which drops trailing newlines
        if [ ! -f "$SRC/tests/compile_tests/$id.output" ]; then
            same=-
        elif [ "$(cat "$OUT/out/$(qt_flat "$id").txt")" = "$(cat "$SRC/tests/compile_tests/$id.output")" ]; then
            same=same
        else
            same=differs
            differs=$((differs + 1))
        fi
    fi
    printf '%s\t%s\t%s\n' "$id" "$st" "$same" >>"$OUT/index.tsv"
done
key >"$OUT/key.txt"
rm -rf "$WORK"

awk -F'\t' '$2 != "ok" { printf "  %-60s %s\n", $1, $2 }' "$OUT/index.tsv"
echo "qb64pe-tests-oracle: $ok of ${#ids[@]} ran to exit 0 under qb64pe; $differs of those differ from the repository's .output (information only)"
if [ -n "$(git -C "$SRC" status --porcelain 2>/dev/null)" ]; then
    echo "qb64pe-tests-oracle: the checkout $SRC was changed:" >&2
    git -C "$SRC" status --porcelain | head -20 >&2
    exit 1
fi
