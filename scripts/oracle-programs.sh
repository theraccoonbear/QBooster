#!/usr/bin/env bash
# The oracle programs besides SSS (ADR-1345): open-source QB64-PE programs,
# pinned in oracle-programs.ref and fetched read-only into build/oracle/NAME,
# built with qbooster and compared with what their qb64pe builds did.
#
# usage: scripts/oracle-programs.sh [NAME...]           qbooster builds; compare, gated by the ratchet
#        scripts/oracle-programs.sh --bless [NAME...]   qb64pe builds; (re)write the expected transcripts
#        scripts/oracle-programs.sh --check [NAME...]   qb64pe builds; compare, writing nothing
#
# NAME defaults to every program with a conformance/oracle-programs/NAME/runs.tsv.
# That file lists the program's entries (a source file in the checkout, built
# as one executable) and the runs of each, in order (its header gives the
# format; instrumented entries are described further down). Each entry runs in a directory of its own that starts empty and
# holds its executable, so the files the program writes next to itself (it
# makes its executable's directory current) stay out of the checkout. Every
# run has a wall-clock limit, stdin from /dev/null and at most 1 MiB of
# standard output kept.
#
# An entry's transcript is the standard output and exit status of each run,
# then every file and directory left in its run directory ("sha256 size path",
# "dir path"; the executable excluded), with the run directory's path replaced
# by "RUN". Standard error is kept in build/ but not compared.
# conformance/oracle-programs/NAME/expected/ENTRY.txt holds the transcript of
# the qb64pe build; it is only ever written by --bless, and its header names
# the qb64pe version and the program's commit. A qbooster run of a program
# whose transcripts were blessed for another commit than the pinned one fails.
#
# An entry that draws to a window and polls the keyboard in real time cannot be
# compared as it is: it seeds from the clock, paces itself by the clock, and
# neither build can capture its screen from outside (ADR-1629). Such an entry
# has two more fields, an instrument.sed and a keys.txt (both under
# conformance/oracle-programs/NAME/). The checkout is copied into build/, the
# copy's source is passed through the sed script and conformance/oracle-programs/
# frames-helper.bas is appended to it; the copy is what both builders compile,
# so they build the same text. The program then reads its keys from keys.txt
# (copied to the run directory) by call count, not by clock, and saves its
# screen with _SAVEIMAGE at fixed calls. The frames are files left in the run
# directory, so the transcript holds their sha256 and the goldens are hashes.
# qb64pe runs such an entry under xvfb-run. The checkout itself is never written.
# The helper also writes poll-hashes.txt, a hash of the screen at every key poll (ADR-1839).
# It is left out of the transcript's files and compared line by line with
# expected/ENTRY.hashes.txt, so that a difference names the first poll whose screen differs.
# An entry may name a sixth field, an exit-input script (an input script as in
# scripts/xinject.c and QBRT_INPUT, ADR-1055): the program's END waits for a key in a window
# (ADR-1628), so its keys are typed after it, by xinject under qb64pe and by the headless
# backend's QBRT_INPUT under qbooster. The program makes the file the script waits for just
# before END, so keys sent earlier cannot be dropped by END. The same script types the answers of a program
# that asks with INPUT or INPUT$, whose copy calls QBAsk of the helper before it asks (ADR-1899).
#
# A program written for this repository (apps/NAME/, the gallery's own apps) is not
# fetched: its runs.tsv has a "source<TAB>in-repo<TAB>PATH" line (PATH relative to the
# repository). The program that is built, run and shipped is that source, unmodified:
# it takes its own test hooks from its arguments (a key script and a seed, listed in the
# run lines), so there is no instrument.sed, but for an old program that has none
# (apps/revolution, ADR-1899), whose entries are as a fetched one's. Its pin, recorded in the expected
# transcripts' "commit" line, is "in-repo sha256:" and a hash of the files under PATH,
# so any change to the program needs a re-bless in the same change. Each entry is built
# from a copy of PATH, and its fifth field (here the fourth is empty) names the files of
# conformance/oracle-programs/NAME/ (a glob, e.g. *.keys.txt) copied next to the
# executable for the runs to read; qb64pe runs such an entry under xvfb-run too.
#
# Each entry ends as one of:
#   pass            the transcript is the expected one
#   transpile-fail  qbooster rejected the source (first diagnostic shown)
#   cc-fail         the C compile or link failed
#   differs         the transcript differs from the expected one
# conformance/oracle-passing.txt lists the entries (NAME/ENTRY) that must
# pass. The qbooster mode exits 1 when a listed entry does not pass, reports
# entries that pass but are not listed, and exits 0 otherwise: what does not
# compile yet is reported on every run, never skipped silently. --check exits
# 1 when a qb64pe transcript differs from the expected one.
#
# Every mode exits 2 when a checkout is not at its pinned commit or has local
# changes afterwards: the programs are read-only. --bless and --check need
# qb64pe (scripts/dev.sh has it); its compiles run under
# scripts/with-qb64pe-lock.sh. Outputs go under build/oracle-programs/BUILDER/.
#
# Environment: CC, QB64PE, QBOOSTER_RUN_TIMEOUT (seconds per run, default 60),
# QBOOSTER_COMPILE_TIMEOUT (seconds per qb64pe compile, default 300).
# For scripts/oracle-programs-test.sh: QBOOSTER_ORACLE_DATA (instead of
# conformance/oracle-programs), QBOOSTER_ORACLE_PASSING (instead of
# conformance/oracle-passing.txt), QBOOSTER_ORACLE_OUT (instead of
# build/oracle-programs), QBOOSTER_ORACLE_CHECKOUT (a git checkout used for
# every NAME, pinned at its own HEAD, instead of fetching).
set -uo pipefail

ROOT=$(cd "$(dirname "$0")/.." && pwd -P)
CC=${CC:-cc}
RUN_TIMEOUT=${QBOOSTER_RUN_TIMEOUT:-60}
COMPILE_TIMEOUT=${QBOOSTER_COMPILE_TIMEOUT:-300}
DATA=${QBOOSTER_ORACLE_DATA:-$ROOT/conformance/oracle-programs}
PASSING=${QBOOSTER_ORACLE_PASSING:-$ROOT/conformance/oracle-passing.txt}
OUTBASE=${QBOOSTER_ORACLE_OUT:-$ROOT/build/oracle-programs}
US=$'\x1f'

die() { echo "oracle-programs: $*" >&2; exit 2; }

MODE=qbooster
case "${1:-}" in
--bless) MODE=bless; shift ;;
--check) MODE=check; shift ;;
--keywords) MODE=keywords; shift ;;
-*) die "usage: $0 [--bless | --check | --keywords] [NAME...]" ;;
esac
BUILDER=qbooster
[ "$MODE" = qbooster ] || BUILDER=qb64pe
OUT="$OUTBASE/$BUILDER"

cd "$ROOT" || exit 2
if [ $# -eq 0 ]; then
    for d in "$DATA"/*/; do
        [ -f "$d/runs.tsv" ] && set -- "$@" "$(basename "$d")"
    done
    [ $# -gt 0 ] || die "no programs under $DATA"
fi

# tree_hash DIR: a hash of the files under DIR (names and contents), the pin of an in-repo program
tree_hash() {
    (cd "$1" && find . -type f | LC_ALL=C sort | while IFS= read -r f; do
        printf '%s %s\n' "$({ sha256sum 2>/dev/null || shasum -a 256; } <"$f" | cut -d' ' -f1)" "$f"
    done | { sha256sum 2>/dev/null || shasum -a 256; } | cut -d' ' -f1)
}

# checkout NAME: sets src (the program's checkout) and pin (its pinned commit); inrepo is 1 for a program
# that lives in this repository (a "source<TAB>in-repo<TAB>PATH" line of its runs.tsv: PATH relative to the
# repository, or absolute), whose pin is a hash of its files, so that changing the game re-blesses
checkout() {
    [ -f "$DATA/$1/runs.tsv" ] || die "no $DATA/$1/runs.tsv"
    inrepo=0
    local rel
    rel=$(awk -F'\t' '$1 == "source" && $2 == "in-repo" { print $3 }' "$DATA/$1/runs.tsv")
    if [ -n "$rel" ]; then
        case "$rel" in /*) src=$rel ;; *) src=$ROOT/$rel ;; esac
        [ -d "$src" ] || die "$1: in-repo source $rel is not a directory"
        inrepo=1
        pin="in-repo sha256:$(tree_hash "$src")"
        return
    fi
    if [ -n "${QBOOSTER_ORACLE_CHECKOUT:-}" ]; then
        src=$(cd "$QBOOSTER_ORACLE_CHECKOUT" && pwd -P)
        pin=$(git -C "$src" rev-parse HEAD) || die "$src is not a git checkout"
    else
        src=$(scripts/fetch-oracle.sh "$1" | awk -v n="$1" '$1 == n { print $2 }')
        [ -n "$src" ] || die "fetch of $1 failed"
        pin=$(grep -v '^#' oracle-programs.ref | awk -v n="$1" '$1 == n { print $2 }')
    fi
    [ "$(git -C "$src" rev-parse HEAD)" = "$pin" ] || die "$1: $src is not at $pin"
    [ -z "$(git -C "$src" status --porcelain --untracked-files=all)" ] || die "$1: $src has local changes"
}

# sources FILE: FILE and the files it includes, recursively, relative to the checkout $src
sources() {
    local f=$1 inc dir
    [ -z "${SEEN[$f]:-}" ] || return 0
    SEEN[$f]=1
    printf '%s\n' "$f"
    dir=$(dirname "$f")
    while IFS= read -r inc; do
        if [ -f "$src/$dir/$inc" ]; then
            sources "$(realpath -m --relative-to="$src" "$src/$dir/$inc")"
        else
            echo "oracle-programs: $f includes $inc, which is not in the checkout" >&2
        fi
    done < <(tr -d '\r' <"$src/$f" | sed -n "s/^[[:space:]]*\(REM[[:space:]]*\|'\)[[:space:]]*\\\$INCLUDE[[:space:]]*:[[:space:]]*'\([^']*\)'.*/\2/Ip")
}

if [ "$MODE" = keywords ]; then
    grep -v -e '^#' -e '^$' scripts/coverage-probes.tsv | cut -f1 | LC_ALL=C sort -u >"$OUTBASE.kw" ||
        die "cannot read scripts/coverage-probes.tsv"
    for name in "$@"; do
        checkout "$name"
        declare -A SEEN=()
        files=$(grep -v '^#' "$DATA/$name/runs.tsv" | awk -F'\t' '$1 == "entry" { print $3 }' | while IFS= read -r s; do sources "$s"; done | LC_ALL=C sort -u)
        {
            echo "# Written by scripts/oracle-programs.sh --keywords; never edit by hand."
            echo "# The qb64pe keywords (scripts/coverage-probes.tsv) that the sources of $name's entries use,"
            echo "# for docs/coverage.md (scripts/coverage.sh)."
            echo "# commit: $pin"
            printf '# source: %s\n' $files
            for s in $files; do tr -d '\r' <"$src/$s" | awk -f scripts/bas-tokens.awk; done | LC_ALL=C sort -u |
                LC_ALL=C comm -12 - "$OUTBASE.kw"
        } >"$DATA/$name/keywords.txt"
        echo "oracle-programs: $name: $(grep -vc '^#' "$DATA/$name/keywords.txt") keywords in $(printf '%s\n' $files | wc -l) files"
    done
    rm -f "$OUTBASE.kw"
    exit 0
fi

if [ "$BUILDER" = qbooster ]; then
    timeout 300 make --no-print-directory -s all >/dev/null 2>&1 || die "build failed"
    CFLAGS=$(make --no-print-directory -s print-cflags)
    LIBS=$(make --no-print-directory -s print-libs)
else
    QB64PE=${QB64PE:-$(command -v qb64pe || true)}
    [ -n "$QB64PE" ] && [ -x "$QB64PE" ] || die "qb64pe not found; set QB64PE=/path/to/qb64pe or use scripts/dev.sh"
    export QB64PE
    QVER=$(timeout 20 "$QB64PE" -v </dev/null 2>&1 | grep -m1 -i 'qb64' | tr -d '\r')
fi

rm -rf "$OUT"
mkdir -p "$OUT"

# build SRCDIR SRC EXE LOG: build SRC (relative to SRCDIR) into EXE; prints the result class
build() {
    local srcdir=$1 src=$2 exe=$3 log=$4
    if [ "$BUILDER" = qbooster ]; then
        if ! (cd "$srcdir/$(dirname "$src")" && timeout 60 "$ROOT/build/qbooster" "$(basename "$src")" -o "$exe.c") \
            </dev/null >"$log" 2>&1; then
            echo "transpile-fail"
            return
        fi
        # shellcheck disable=SC2086
        if ! timeout 300 scripts/cc-program.sh "$exe" "$exe.c" "$CC" $CFLAGS -Iruntime/core -- $LIBS \
            </dev/null >>"$log" 2>&1; then
            echo "cc-fail"
            return
        fi
    else
        (cd "$srcdir/$(dirname "$src")" && "$ROOT/scripts/with-qb64pe-lock.sh" timeout "$COMPILE_TIMEOUT" \
            "$QB64PE" -x -q -m "$srcdir/$src" -o "$exe") </dev/null >"$log" 2>&1 || true
        if [ ! -x "$exe" ]; then
            echo "cc-fail"
            return
        fi
    fi
    echo "built"
}

# instrument NAME SRC SOURCE SED DEST: DEST is a copy of the checkout SRC (without .git)
# whose SOURCE went through the entry's sed script and has the frames helper appended
instrument() {
    local name=$1 from=$2 source=$3 sedf="$DATA/$1/$4" dest=$5 out
    [ -f "$sedf" ] || { echo "no $sedf"; return 1; }
    [ -f "$DATA/frames-helper.bas" ] || { echo "no $DATA/frames-helper.bas"; return 1; }
    rm -rf "$dest"
    cp -R "$from" "$dest" && rm -rf "$dest/.git" || return 1
    out="$dest/$source.instrumented"
    sed -f "$sedf" "$from/$source" >"$out" || return 1
    if cmp -s "$out" "$from/$source"; then
        echo "$sedf changed nothing in $source"
        return 1
    fi
    # the helper has the source's line endings
    { printf '\n'
      if grep -q $'\r' "$from/$source"; then sed 's/$/\r/' "$DATA/frames-helper.bas"; else cat "$DATA/frames-helper.bas"; fi
    } >>"$out"
    mv "$out" "$dest/$source"
}

# transcript NAME ENTRY RUNDIR EXE: run the entry's runs; the transcript on stdout
transcript() {
    local name=$1 entry=$2 run=$3 exe=$4 n=0 line status xinject
    local -a f wrap=() envp=()
    # an instrumented entry draws to a window: qb64pe needs an X server (a private one per run)
    if [ -n "$5" ] && [ "$BUILDER" = qb64pe ]; then
        wrap=(timeout $((RUN_TIMEOUT + 30)) xvfb-run -a -s "-screen 0 1280x1024x24")
    fi
    # an entry with an exit-input script has its keys typed after the program's END: qb64pe's
    # window receives them from scripts/xinject.c, the headless backend reads the same script
    if [ -n "$6" ]; then
        if [ "$BUILDER" = qb64pe ]; then
            xinject="$OUTBASE/xinject"
            if [ ! "$xinject" -nt "$ROOT/scripts/xinject.c" ] && ! timeout 120 "$CC" -std=c99 -Wall -Wextra -o "$xinject" "$ROOT/scripts/xinject.c" -lX11 -l:libXtst.so.6 \
                </dev/null >"$xinject.log" 2>&1; then
                echo "oracle-programs: cannot build scripts/xinject.c (it needs the X11 headers of the dev image)" >&2
                return 1
            fi
            wrap+=(env "XINJECT_WAIT_SECS=$RUN_TIMEOUT" "$xinject" exit-input.txt --)
        else
            envp=(env QBRT_INPUT=exit-input.txt)
        fi
    fi
    while IFS= read -r line; do
        IFS=$US read -r -a f <<<"${line//$'\t'/$US}"
        [ "${f[0]}" = run ] && [ "${f[1]}" = "$entry" ] || continue
        n=$((n + 1))
        printf '== run %d:' "$n"
        [ ${#f[@]} -le 2 ] || printf ' [%s]' "${f[@]:2}"
        printf '\n'
        (cd "$run" && "${wrap[@]}" ${envp[@]+"${envp[@]}"} timeout "$RUN_TIMEOUT" "$exe" "${f[@]:2}" </dev/null 2>>"$run.err" | head -c 1048576 >"$run.raw"
            exit "${PIPESTATUS[0]}")
        status=$?
        # xvfb-run folds the program's standard error into its standard output, where the dev
        # image's libasound reports the missing sound card
        if grep -q '^xinject:' "$run.raw"; then
            echo "oracle-programs: $name/$entry run $n: $(grep -m1 '^xinject:' "$run.raw")" >&2
            return 1
        fi
        sed -e "s|$run|RUN|g" ${wrap[@]+-e '/^ALSA lib /d'} "$run.raw"
        [ -z "$(tail -c 1 "$run.raw")" ] || printf '\n== no newline at the end\n'
        rm -f "$run.raw"
        echo "== exit $status"
        [ "$status" -ne 124 ] || echo "oracle-programs: $name/$entry run $n: past the ${RUN_TIMEOUT}s limit" >&2
    done < <(grep -v '^#' "$DATA/$name/runs.tsv")
    echo "== files"
    # The executable is not a file the program left; on Windows the linker names it NAME.exe.
    # The screen hashes are compared by hash_diff.
    (cd "$run" && find . -mindepth 1 ! -path ./poll-hashes.txt ! -path "./$(basename "$exe")" ! -path "./$(basename "$exe").exe" | sed 's|^\./||' | LC_ALL=C sort | while IFS= read -r p; do
        if [ -d "$p" ]; then
            printf 'dir %s\n' "$p"
        else
            printf '%s %s %s\n' "$({ sha256sum 2>/dev/null || shasum -a 256; } <"$p" | cut -d' ' -f1)" "$(wc -c <"$p" | tr -d ' ')" "$p"
        fi
    done)
}

# hash_diff EXPECTED ACTUAL: what differs between two lists of screen hashes ("POLL HASH" lines; either
# file may be missing), in one phrase; nothing when they are equal
hash_diff() {
    [ -f "$1" ] || [ -f "$2" ] || return 0
    [ -f "$1" ] || { echo "no expected screen hashes; bless them"; return; }
    [ -f "$2" ] || { echo "the program wrote no screen hashes"; return; }
    { grep -v '^#' "$1" | sed 's/^/want /'; tr -d '\r' <"$2" | sed 's/^/got /'; } | awk '
        $1 == "want" { want[++n] = $2 " " $3; next }
        { m++; if (m <= n && $2 " " $3 != want[m]) { d++; if (!first) first = $2 } }
        END {
            if (d) printf "the screen at key poll %s differs, the first of %d in %d polls", first, d, n
            if (m != n) printf "%s%d key polls instead of %d", d ? "; " : "", m, n
        }'
}

declare -A RESULT DETAIL
ENTRIES=()
failed_check=0
for name in "$@"; do
    checkout "$name"
    exp="$DATA/$name/expected"
    if [ "$MODE" = qbooster ]; then
        for e in "$exp"/*.txt; do
            [ -f "$e" ] || continue
            rec=$(sed -n 's/^# commit: //p' "$e")
            [ "$rec" = "$pin" ] || die "$e was blessed for $name $rec, the pin is $pin: re-bless with scripts/dev.sh $0 --bless $name"
        done
    fi
    [ "$MODE" != bless ] || { rm -rf "$exp"; mkdir -p "$exp"; }

    while IFS= read -r line; do
        IFS=$US read -r -a f <<<"${line//$'\t'/$US}"
        [ "${f[0]}" = entry ] || continue
        entry=${f[1]} source=${f[2]} sedname=${f[3]:-} keys=${f[4]:-} exitin=${f[5]:-}
        id="$name/$entry"
        ENTRIES+=("$id")
        run="$OUT/$name/$entry"
        mkdir -p "$run"
        exe="$run/$entry"
        bsrc=$src
        : >"$run.build.log"
        if [ "$inrepo" = 1 ]; then
            # built from a copy, so that no builder leaves anything in the source tree; the entry's
            # keys field names the files of the program's data directory that its runs read
            bsrc="$run.src"
            rm -rf "$bsrc"
            cp -R "$src" "$bsrc" || { RESULT[$id]=transpile-fail; DETAIL[$id]="cannot copy $src"; continue; }
            if [ -n "$keys" ] && [ -z "$sedname" ]; then
                # shellcheck disable=SC2086
                cp "$DATA/$name"/$keys "$run/" 2>>"$run.build.log" || { RESULT[$id]=transpile-fail; DETAIL[$id]="no $keys in $DATA/$name"; continue; }
            fi
        fi
        if [ -n "$sedname" ]; then
            bsrc="$run.src"
            if [ ! -f "$DATA/$name/$keys" ] || ! instrument "$name" "$src" "$source" "$sedname" "$bsrc" >"$run.build.log" 2>&1; then
                [ -f "$DATA/$name/$keys" ] || echo "no $DATA/$name/$keys" >>"$run.build.log"
                RESULT[$id]=transpile-fail
                DETAIL[$id]="instrumentation: $(head -n 1 "$run.build.log" | head -c 200)"
                continue
            fi
            cp "$DATA/$name/$keys" "$run/keys.txt"
        fi
        if [ -n "$exitin" ]; then
            if [ -z "$sedname" ] || [ ! -f "$DATA/$name/$exitin" ]; then
                RESULT[$id]=transpile-fail
                DETAIL[$id]="no $DATA/$name/$exitin (the exit-input script of an instrumented entry)"
                continue
            fi
            cp "$DATA/$name/$exitin" "$run/exit-input.txt"
        fi
        res=$(build "$bsrc" "$source" "$exe" "$run.build.log")
        if [ "$res" != built ]; then
            RESULT[$id]=$res
            DETAIL[$id]=$(grep -m1 -E 'error' "$run.build.log" | head -c 200)
            [ -n "${DETAIL[$id]}" ] || DETAIL[$id]=$(head -n 1 "$run.build.log" | head -c 200)
            continue
        fi
        rm -f "$exe.c" "$exe.o" "$run".*.o "$exe.h" "$exe".[0-9]*.c "$exe".[0-9]*.o
        : >"$run.err"
        transcript "$name" "$entry" "$run" "$exe" "$sedname$keys" "$exitin" >"$run.txt" || die "$id: the run could not be set up"
        if [ "$MODE" = bless ]; then
            if grep -q '^== exit 124$' "$run.txt"; then
                die "$id: a run of the qb64pe build hit the time limit; nothing blessed for it"
            fi
            {
                echo "# Written by scripts/oracle-programs.sh --bless from the qb64pe build; never edit by hand."
                echo "# qb64pe: $QVER"
                echo "# commit: $pin"
                echo "# host: $(uname -s) $(uname -m)"
                cat "$run.txt"
            } >"$exp/$entry.txt"
            RESULT[$id]=blessed
            DETAIL[$id]="$(grep -c '^== run ' "$run.txt") runs"
            if [ -f "$run/poll-hashes.txt" ]; then
                { grep '^#' "$exp/$entry.txt"; tr -d '\r' <"$run/poll-hashes.txt"; } >"$exp/$entry.hashes.txt"
                DETAIL[$id]+=", $(grep -vc '^#' "$exp/$entry.hashes.txt") screen hashes"
            fi
        elif [ ! -f "$exp/$entry.txt" ]; then
            RESULT[$id]=differs
            DETAIL[$id]="no expected transcript; bless with scripts/dev.sh $0 --bless $name"
        else
            RESULT[$id]=pass
            DETAIL[$id]=$(hash_diff "$exp/$entry.hashes.txt" "$run/poll-hashes.txt")
            [ -z "${DETAIL[$id]}" ] || RESULT[$id]=differs
            if ! diff <(grep -v '^#' "$exp/$entry.txt") "$run.txt" >"$run.diff"; then
                RESULT[$id]=differs
                DETAIL[$id]+="${DETAIL[$id]:+; }first difference at line $(grep -m1 -E '^[0-9]' "$run.diff" | sed 's/[^0-9].*//') (diff in ${run#"$ROOT"/}.diff)"
            fi
        fi
    done < <(grep -v '^#' "$DATA/$name/runs.tsv")

    if [ "$inrepo" = 1 ]; then
        [ "in-repo sha256:$(tree_hash "$src")" = "$pin" ] || die "$name: the build or a run changed $src"
    else
        [ "$(git -C "$src" rev-parse HEAD)" = "$pin" ] && [ -z "$(git -C "$src" status --porcelain --untracked-files=all)" ] ||
            die "$name: the build or a run changed $src"
    fi
done

echo "Oracle programs ($BUILDER builds${QVER:+, $QVER})"
for id in "${ENTRIES[@]}"; do
    printf '  %-28s %-15s %s\n' "$id" "${RESULT[$id]}" "${DETAIL[$id]}"
done

case "$MODE" in
bless)
    echo "oracle-programs: blessed ${#ENTRIES[@]} entries"
    exit 0
    ;;
check)
    for id in "${ENTRIES[@]}"; do
        [ "${RESULT[$id]}" = pass ] || failed_check=1
    done
    [ "$failed_check" -eq 0 ] || { echo "oracle-programs: the qb64pe builds no longer give the expected transcripts"; exit 1; }
    echo "oracle-programs: the qb64pe builds give the expected transcripts"
    exit 0
    ;;
esac

mapfile -t listed < <(grep -v -e '^[[:space:]]*#' -e '^[[:space:]]*$' "$PASSING" 2>/dev/null | tr -d '\r')
declare -A IS_LISTED
for id in "${listed[@]}"; do IS_LISTED[$id]=1; done
bad=() newly=()
for id in "${listed[@]}"; do
    [ -n "${RESULT[$id]+x}" ] || continue
    [ "${RESULT[$id]}" = pass ] || bad+=("$id")
done
for id in "${ENTRIES[@]}"; do
    [ "${RESULT[$id]}" = pass ] && [ -z "${IS_LISTED[$id]:-}" ] && newly+=("$id")
done
[ ${#newly[@]} -eq 0 ] || echo "newly passing (add to ${PASSING#"$ROOT"/}): ${newly[*]}"
if [ ${#bad[@]} -gt 0 ]; then
    echo "oracle-programs: listed entries that do not pass: ${bad[*]}"
    exit 1
fi
pending=0
for id in "${ENTRIES[@]}"; do
    [ "${RESULT[$id]}" = pass ] || pending=$((pending + 1))
done
echo "oracle-programs: every listed entry passes (${#listed[@]} listed, ${#ENTRIES[@]} run, $pending not passing yet)"
exit 0
