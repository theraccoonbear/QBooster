#!/usr/bin/env bash
# QB64-PE's tests/compile_tests built with qbooster and checked against qb64pe's
# output, as a per-test ratchet (ADR-1374).
#
# usage: scripts/qb64pe-tests.sh [-j N] [ID...]
#
# The tests are fetched by scripts/fetch-qb64pe-tests.sh (pinned commit and
# sha256, never written to) and are those of scripts/qb64pe-tests-lib.sh's
# qt_list: the ones with a NAME.output. The expected output comes from
# scripts/qb64pe-tests-oracle.sh in build/qb64pe-tests/expected, never from the
# .output files. When that directory is missing or was made from other inputs
# (its key.txt), this script runs the oracle first, with -j N, which needs
# qb64pe and xvfb-run (the dev container: scripts/dev.sh); without them it stops
# and names the command.
#
# Each test (or each ID given, CATEGORY/NAME) is translated by qbooster from the
# directory compile_tests.sh compiles it in, compiled with cc, and run as
# compile_tests.sh runs it, without xvfb-run (scripts/qb64pe-tests-lib.sh). It
# is classified as
#   pass            exit 0 and output byte-identical to qb64pe's
#   diff            exit 0, other output
#   run-fail        nonzero exit or past the wall-clock limit
#   cc-fail         the generated C did not compile (first error recorded)
#   transpile-fail  qbooster rejected it (first diagnostic recorded)
#   oracle-fail     the qb64pe build did not compile or run to exit 0 here, so
#                   there is nothing to compare with; not run
#   excluded        needs what the test environment cannot give honestly
#                   (qt_excluded in scripts/qb64pe-tests-lib.sh); not run on
#                   either side
# Tests run N at a time (-j N; default QBOOSTER_JOBS, else the number of CPUs),
# each in build/qb64pe-tests/run/FLAT; results and exit status do not depend
# on N.
#
# Results: build/qb64pe-tests/results.tsv (ID, status, detail) and a count of
# the failures by detail, so failure reasons can be grouped.
#
# Ratchet: conformance/qb64pe-tests-passing.txt lists the IDs that must pass.
# The exit status is non-zero only if a listed test does not pass; passing tests
# that are not listed are reported so they can be added.
#
# Environment: CC, QB64PE_TESTS_DIR (see fetch-qb64pe-tests.sh), QBOOSTER_JOBS,
# QBOOSTER_RUN_TIMEOUT (seconds per run, default 120, as the oracle's),
# QBOOSTER_QB64PE_TESTS_EXPECTED (the oracle's directory),
# QBOOSTER_QB64PE_TESTS_OUT (the output directory instead of build/qb64pe-tests/qbooster).
set -uo pipefail

ROOT=$(cd "$(dirname "$0")/.." && pwd -P)
# shellcheck source=scripts/qb64pe-tests-lib.sh
. "$ROOT/scripts/qb64pe-tests-lib.sh"
CC=${CC:-cc}
RUN_TIMEOUT=${QBOOSTER_RUN_TIMEOUT:-120}
EXPECTED=${QBOOSTER_QB64PE_TESTS_EXPECTED:-$ROOT/build/qb64pe-tests/expected}
OUT=${QBOOSTER_QB64PE_TESTS_OUT:-$ROOT/build/qb64pe-tests/qbooster}
RATCHET=$ROOT/conformance/qb64pe-tests-passing.txt
JOBS=${QBOOSTER_JOBS:-$(nproc 2>/dev/null || getconf _NPROCESSORS_ONLN 2>/dev/null || echo 1)}

while [ $# -gt 0 ]; do
    case $1 in
    -j) JOBS=${2:-}; shift ;;
    -j*) JOBS=${1#-j} ;;
    *) break ;;
    esac
    shift
done
[[ $JOBS =~ ^[1-9][0-9]*$ ]] || { echo "qb64pe-tests: job count must be a positive integer" >&2; exit 2; }

cd "$ROOT" || exit 2
SRC=$(scripts/fetch-qb64pe-tests.sh | tail -n 1) || exit 2

# The oracle's key without its qb64pe line (the qb64pe version is pinned by the
# dev image and is part of CI's cache key), so this check needs no qb64pe.
want_key() {
    grep -E '^(commit|sha256) ' qb64pe-tests.ref
    sha256sum scripts/qb64pe-tests-oracle.sh scripts/qb64pe-tests-lib.sh
}
if [ "$(grep -v '^qb64pe ' "$EXPECTED/key.txt" 2>/dev/null)" != "$(want_key)" ]; then
    if command -v "${QB64PE:-qb64pe}" >/dev/null && command -v xvfb-run >/dev/null; then
        echo "qb64pe-tests: no expected output for the current inputs in ${EXPECTED#"$ROOT"/}; running the oracle"
        QBOOSTER_QB64PE_TESTS_EXPECTED=$EXPECTED scripts/qb64pe-tests-oracle.sh -j "$JOBS" || exit 2
    else
        echo "qb64pe-tests: no expected output for the current inputs in ${EXPECTED#"$ROOT"/};" \
            "make it with: scripts/dev.sh scripts/qb64pe-tests-oracle.sh -j N" >&2
        exit 2
    fi
fi

timeout 300 make --no-print-directory -s all >/dev/null 2>&1 || { echo "qb64pe-tests: build failed" >&2; exit 2; }
CFLAGS=$(make --no-print-directory -s print-cflags)
LIBS=$(make --no-print-directory -s print-libs)

if [ $# -gt 0 ]; then ids=("$@"); else mapfile -t ids < <(qt_list "$SRC"); fi
rm -rf "$OUT"
mkdir -p "$OUT/res" "$OUT/run"

one_test() { # IDX ID
    local i=$1 id=$2 flat dir exe ost why res=$OUT/res/$1
    flat=$(qt_flat "$id")
    dir=$OUT/run/$flat
    exe=$dir/bin/$flat
    if why=$(qt_excluded "$id"); then
        printf '%s\texcluded\t%s\n' "$id" "$why" >"$res"
        return
    fi
    ost=$(awk -F'\t' -v t="$id" '$1 == t { print $2 }' "$EXPECTED/index.tsv")
    if [ "$ost" != ok ]; then
        printf '%s\toracle-fail\tqb64pe: %s\n' "$id" "${ost:-not in the oracle index}" >"$res"
        return
    fi
    qt_launch_tree "$SRC" "$id" "$dir"
    qt_compile_args "$SRC" "$id"
    if ! (cd "$qt_cwd" && timeout 60 "$ROOT/build/qbooster" "$qt_src" -o "$dir/$flat.c") </dev/null >/dev/null 2>"$dir/qbooster.log"; then
        printf '%s\ttranspile-fail\t%s\n' "$id" "$(head -n 1 "$dir/qbooster.log" | sed 's|^[^:]*:[0-9]*: ||' | tr '\t' ' ')" >"$res"
        return
    fi
    # shellcheck disable=SC2086
    if ! timeout 300 scripts/cc-program.sh -j 1 "$exe" "$dir/$flat.c" "$CC" $CFLAGS -Iruntime/core -- $LIBS \
        >"$dir/cc.log" 2>&1; then
        printf '%s\tcc-fail\t%s\n' "$id" "$(grep -m1 'error' "$dir/cc.log" | sed 's|^[^ ]*: ||' | tr '\t' ' ')" >"$res"
        return
    fi
    QBRT_AUDIO_DRAIN=never qt_run "$id" "$dir" "$exe" "$RUN_TIMEOUT" "$dir/out.txt"
    if [ "$qt_status" -eq 124 ] || [ "$qt_status" -eq 137 ]; then
        printf '%s\trun-fail\tpast the %ss limit\n' "$id" "$RUN_TIMEOUT" >"$res"
    elif [ "$qt_status" -ne 0 ]; then
        printf '%s\trun-fail\texit %s\n' "$id" "$qt_status" >"$res"
    elif cmp -s "$dir/out.txt" "$EXPECTED/out/$flat.txt"; then
        printf '%s\tpass\t\n' "$id" >"$res"
    else
        printf '%s\tdiff\toutput differs from qb64pe\n' "$id" >"$res"
    fi
}

trap 'kill $(jobs -p) 2>/dev/null; exit 130' INT TERM
for ((i = 0; i < ${#ids[@]}; i++)); do
    while [ "$(jobs -rp | wc -l)" -ge "$JOBS" ]; do
        wait -n 2>/dev/null || sleep 0.2
    done
    one_test "$i" "${ids[$i]}" </dev/null >/dev/null 2>&1 &
done
wait

: >"$OUT/results.tsv"
for ((i = 0; i < ${#ids[@]}; i++)); do
    if [ -f "$OUT/res/$i" ]; then
        cat "$OUT/res/$i" >>"$OUT/results.tsv"
    else
        printf '%s\trun-fail\tno result\n' "${ids[$i]}" >>"$OUT/results.tsv"
    fi
done
cp "$OUT/results.tsv" "$(dirname "$OUT")/results.tsv"

echo "QB64-PE compile_tests ($(awk '$1 == "commit" { print substr($2, 1, 12) }' qb64pe-tests.ref)) with qbooster"
awk -F'\t' '{ printf "%-62s %-15s %s\n", $1, $2, $3 }' "$OUT/results.tsv" | cut -c1-200
echo
for st in pass diff run-fail cc-fail transpile-fail oracle-fail excluded; do
    printf '%-15s %s\n' "$st" "$(awk -F'\t' -v s="$st" '$2 == s' "$OUT/results.tsv" | wc -l)"
done
echo
echo "failures by reason:"
awk -F'\t' '$2 != "pass" { print $2 ": " $3 }' "$OUT/results.tsv" | sort | uniq -c | sort -rn | cut -c1-200

if [ -n "$(git -C "$SRC" status --porcelain 2>/dev/null)" ]; then
    echo "qb64pe-tests: the checkout $SRC was changed" >&2
    exit 2
fi

required=()
if [ -f "$RATCHET" ]; then
    mapfile -t required < <(grep -v -e '^[[:space:]]*#' -e '^[[:space:]]*$' "$RATCHET")
fi
regressed=()
for t in ${required[@]+"${required[@]}"}; do
    st=$(awk -F'\t' -v t="$t" '$1 == t { print $2 }' "$OUT/results.tsv")
    if [ $# -gt 0 ] && [ -z "$st" ]; then continue; fi
    [ "$st" = pass ] || regressed+=("$t")
done
# membership is read from a file, not a pipe: under pipefail grep -q could end its writer with SIGPIPE (#164)
printf '%s\n' ${required[@]+"${required[@]}"} >"$OUT/required.txt"
newly=()
while IFS=$'\t' read -r t st _; do
    [ "$st" = pass ] || continue
    grep -qxF -- "$t" "$OUT/required.txt" || newly+=("$t")
done <"$OUT/results.tsv"
if [ "${#newly[@]}" -gt 0 ]; then
    echo "newly passing: add to conformance/qb64pe-tests-passing.txt:"
    printf '  %s\n' "${newly[@]}"
fi
if [ "${#regressed[@]}" -gt 0 ]; then
    echo "qb64pe-tests: required tests not passing:"
    printf '  %s\n' "${regressed[@]}"
    exit 1
fi
