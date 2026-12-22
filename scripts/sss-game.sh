#!/usr/bin/env bash
# Build SSS's game (sss.bas) and its image comparer (tools/imgdiff.bas) from the
# SSS checkout pinned by sss.ref, with qbooster or, for the oracle, with qb64pe.
#
# usage: scripts/sss-game.sh [--qb64pe | --qb64pe-o2] [FILE.bas ...]   (default: sss.bas tools/imgdiff.bas)
#        scripts/sss-game.sh --root-only | --translate-only [FILE.bas ...]
#
#   qbooster (default)  build/sss-game/NAME (build/sss-game/sss, build/sss-game/imgdiff).
#                       The generated C must compile with no compiler output at all
#                       (the project flags, -Wall -Wextra). qbooster splits a large
#                       program into parts (ADR-1309), which scripts/cc-program.sh
#                       compiles in parallel (QBOOSTER_JOBS at a time, default: the
#                       number of CPUs). The C compile is skipped
#                       when the generated C, the runtime library and the flags are
#                       unchanged since the last build. After building sss, its
#                       --version and --help output (scripts/sss-cli.sh) must equal
#                       the qb64pe build's, recorded in conformance/sss-game/cli.txt
#                       by scripts/sss-game-oracle.sh --bless.
#   --qb64pe            build/sss-game/qb64pe/NAME, built as SSS's tools/buildqb builds
#                       it: qb64pe -w -x, on Linux with tools/curl-link-stub's linker
#                       flag. Needs qb64pe and libcurl's development files: run it in
#                       the dev container (scripts/dev.sh scripts/sss-game.sh --qb64pe).
#                       qb64pe compiles the generated C++ without optimisation unless
#                       its OptimizeCppProgram setting is on (off by default, and in
#                       the dev image).
#   --qb64pe-o2         build/sss-game/qb64pe-o2/NAME, the same with
#                       -f:OptimizeCppProgram=true (qb64pe then adds -O2), for
#                       scripts/sss-bench.sh.
#   --translate-only    translate with qbooster into SSS_GAME_OUT and stop, with no C compile: the
#                       generated C of one artifact whose lines of assets/.env (below) differ from
#                       the others', e.g. SSS_GAME_OUT=$PWD/build/sss-game-native.
#   --root-only         only make root/ (below) and stop, for builds of other kinds
#                       (scripts/sss-web.sh).
#
# The SSS tree is never written. Both builds run from build/sss-game/root, a
# directory of symlinks to the entries of the SSS root (but .git and builds/), in
# which src/, src/sys/ and assets/ are real directories of symlinks, because SSS's
# pre-build steps write there:
#   - tools/make-version.sh writes src/sys/version.bas. It runs from root/ with
#     GIT_DIR and GIT_WORK_TREE naming the checkout, so the version names the
#     checkout's commit (0.1.0-dev+<sha>, "-dirty" if it has local changes) as a
#     build inside the checkout does;
#   - assets/.env is written by scripts/app-build-vars.sh --platform from SSS_DB_URL and SSS_DB_KEY
#     and from the platform scripts/build-platform.sh resolves (BUILD_OS, BUILD_ARCH, BUILD_TARGET,
#     BUILD_CC; QBOOSTER_BUILD_TARGET names the artifact, default host; the qb64pe builds keep
#     those lines empty), per tools/apps/sss/build-vars (ADR-1486). The secrets are empty when
#     unset, as in every build without credentials ($EMBED needs the file).
# tools/bake_speech_dict, tools/buildqb's other pre-build step, is not run: it
# regenerates assets/speech_dict.txt, which SSS commits, so at a pinned commit it is
# already current, and running it would write into the checkout.
#
# qbooster runs with root/ as its working directory ($EMBED paths without "./" are
# relative to it, ADR-0015). qb64pe resolves them against its install directory,
# so the qb64pe build links <install>/assets to root/assets under the install lock
# (scripts/with-qb64pe-lock.sh) and removes the link afterwards; an install whose
# assets entry points elsewhere is left alone and the build fails (use the dev
# container, whose install is a private copy).
#
# The qbooster build links what `make --no-print-directory -s print-libs` names, so BACKEND=sdl2 in
# the environment builds the game with a window (scripts/sss-play.sh). It compiles
# with `make --no-print-directory -s print-cc`, so under make TARGET=wasm (docs/adr/1064-*.md) the
# game and imgdiff are built with emcc: NAME is JavaScript that node runs (it
# starts with #!/usr/bin/env node, so SSS's runners execute it as they would a
# native binary), with NAME.wasm beside it. Under WASM=asyncify qbooster writes
# NAME.only and scripts/asyncify-link.sh links with it. Under make TARGET=wiiu-linux
# (docs/adr/1431-*.md) NAME.ppc is the static 32-bit PowerPC executable and NAME a
# two-line launcher that runs it under build/qemu/qemu-ppc.
#
# Environment: SSS_DIR (default: scripts/fetch-sss.sh), CC, QB64PE,
# QBOOSTER_COMPILE_TIMEOUT (seconds per compile, default 900),
# SSS_GAME_OUT (default build/sss-game: the binaries and root/), BACKEND.
set -uo pipefail

ROOT=$(cd "$(dirname "$0")/.." && pwd -P)
COMPILE_TIMEOUT=${QBOOSTER_COMPILE_TIMEOUT:-900}
OUT=${SSS_GAME_OUT:-$ROOT/build/sss-game}
SHADOW="$OUT/root"

die() { echo "sss-game: $*" >&2; exit 2; }

# Internal: --qb64pe-build SRC EXE [LINKFLAG], run by the qb64pe build under the install lock.
if [ "${1:-}" = --qb64pe-build ]; then
    src=$2 exe=$3 link=${4:-}
    qdir=$(dirname "$(realpath "$QB64PE")")
    made=
    if [ -L "$qdir/assets" ] || [ -e "$qdir/assets" ]; then
        [ "$(realpath "$qdir/assets" 2>/dev/null)" = "$(realpath "$SHADOW/assets")" ] ||
            die "$qdir/assets exists and is not a link to $SHADOW/assets; run in the dev container (scripts/dev.sh $0 --qb64pe)"
    else
        ln -s "$SHADOW/assets" "$qdir/assets" || die "cannot link $qdir/assets"
        made=1
    fi
    args=(-w -x "$SHADOW/$src" -o "$exe")
    [ -z "$link" ] || args+=("-f:ExtraLinkerFlags=$link")
    [ "${SSS_GAME_QB64PE_O2:-}" != 1 ] || args+=(-f:OptimizeCppProgram=true)
    (cd "$SHADOW" && timeout "$COMPILE_TIMEOUT" "$QB64PE" "${args[@]}" </dev/null)
    status=$?
    [ -z "$made" ] || rm -f "$qdir/assets"
    exit "$status"
fi

BUILDER=qbooster
TRANSLATE_ONLY=0
QBDIR=qb64pe
case "${1:-}" in
--qb64pe) BUILDER=qb64pe; shift ;;
--qb64pe-o2) BUILDER=qb64pe; QBDIR=qb64pe-o2; export SSS_GAME_QB64PE_O2=1; shift ;;
--root-only) BUILDER=none; shift ;;
--translate-only) TRANSLATE_ONLY=1; shift ;;
esac
case "${1:-}" in -*) die "usage: $0 [--qb64pe | --qb64pe-o2 | --root-only | --translate-only] [FILE.bas ...]" ;; esac
[ $# -gt 0 ] || set -- sss.bas tools/imgdiff.bas

cd "$ROOT" || exit 2
SSS=${SSS_DIR:+$(SSS_DIR=$SSS_DIR scripts/fetch-sss.sh | tail -n 1)}
[ -n "$SSS" ] || SSS=$(scripts/fetch-sss.sh | tail -n 1)
[ -f "$SSS/sss.bas" ] || die "no sss.bas in $SSS"
SSS=$(cd "$SSS" && pwd -P)

# link every entry of directory $1 (dot files included) into directory $2, but the names $3...
link_entries() {
    local from=$1 to=$2 e name skip
    shift 2
    mkdir -p "$to"
    for e in "$from"/* "$from"/.[!.]*; do
        [ -e "$e" ] || [ -L "$e" ] || continue
        name=${e##*/}
        for skip in "$@"; do [ "$name" = "$skip" ] && continue 2; done
        ln -s "$e" "$to/$name"
    done
}

rm -rf "$SHADOW"
link_entries "$SSS" "$SHADOW" .git builds src assets
link_entries "$SSS/src" "$SHADOW/src" sys
link_entries "$SSS/src/sys" "$SHADOW/src/sys" version.bas
link_entries "$SSS/assets" "$SHADOW/assets" .env
PLATFORM=--platform
if [ "$BUILDER" = qb64pe ]; then
    # the oracle builds keep the lines empty, whatever target the environment names
    PLATFORM=
    unset QBOOSTER_BUILD_OS QBOOSTER_BUILD_ARCH QBOOSTER_BUILD_TARGET QBOOSTER_BUILD_CC
fi
scripts/app-build-vars.sh ${PLATFORM:+"$PLATFORM"} tools/apps/sss/build-vars "$SHADOW" || die "scripts/app-build-vars.sh failed"
# the platform lines are not secrets: logged, so a build's values can be read from its log
[ -z "$PLATFORM" ] || echo "sss-game: $(grep '^BUILD_' "$SHADOW/assets/.env" | tr '\n' ' ')"
# tools/make-version.sh finds the repository root from its own path, here root/
(cd "$SHADOW" && GIT_DIR="$SSS/.git" GIT_WORK_TREE="$SSS" timeout 60 tools/make-version.sh </dev/null) \
    >"$OUT/version.log" 2>&1 || { cat "$OUT/version.log" >&2; die "tools/make-version.sh failed"; }
[ -f "$SHADOW/src/sys/version.bas" ] && [ ! -L "$SHADOW/src/sys/version.bas" ] || die "make-version.sh wrote no root/src/sys/version.bas"
[ "$BUILDER" != none ] || exit 0

if [ "$BUILDER" = qbooster ]; then
    timeout 600 make --no-print-directory -s all >/dev/null 2>&1 || die "make failed"
    CC=$(make --no-print-directory -s print-cc)
    TARGET=$(make --no-print-directory -s print-target)
    CFLAGS=$(make --no-print-directory -s print-cflags)
    LIBS=$(make --no-print-directory -s print-libs)
    BIN="$OUT"
else
    QB64PE=${QB64PE:-$(command -v qb64pe || true)}
    [ -n "$QB64PE" ] && [ -x "$QB64PE" ] || die "qb64pe not found; set QB64PE=/path/to/qb64pe"
    export QB64PE
    BIN="$OUT/$QBDIR"
fi
mkdir -p "$BIN"

failed=0
for src in "$@"; do
    [ -f "$SHADOW/$src" ] || die "no $src in $SSS"
    name=$(basename "$src" .bas)
    exe="$BIN/$name"
    log="$BIN/$name.log"
    start=$SECONDS
    if [ "$BUILDER" = qbooster ]; then
        new="$BIN/new"
        rm -rf "$new" && mkdir -p "$new"
        LISTARG=()
        WRAP=()
        if [ "$TARGET" = wasm-asyncify ]; then
            LISTARG=(--asyncify-list "$new/$name.only")
            WRAP=(--wrap-link "$ROOT/scripts/asyncify-link.sh" --wrap-link "$BIN/$name.only")
        fi
        if ! (cd "$SHADOW" && timeout 120 "$ROOT/build/qbooster" ${LISTARG[@]+"${LISTARG[@]}"} "$src" -o "$new/$name.c") </dev/null >"$log" 2>&1; then
            head -n 5 "$log" >&2
            echo "sss-game: qbooster rejected $src" >&2
            failed=1
            continue
        fi
        if [ -s "$log" ]; then
            head -n 5 "$log" >&2
            echo "sss-game: qbooster printed diagnostics for $src" >&2
            failed=1
            continue
        fi
        if [ "$TRANSLATE_ONLY" = 1 ]; then
            rm -f "$BIN/$name.c" "$BIN/$name.h" "$BIN/$name".[0-9]*.c
            mv -f "$new"/* "$BIN"/ && rmdir "$new"
            echo "sss-game: translated $src to $BIN/$name.c"
            continue
        fi
        stamp="$CC $CFLAGS $LIBS $(cksum <"${LIBS%% *}")"
        same=1
        for f in "$new"/*; do
            cmp -s "$f" "$BIN/${f##*/}" || same=0
        done
        if [ -x "$exe" ] && [ "$same" = 1 ] && [ "$(cat "$exe.stamp" 2>/dev/null)" = "$stamp" ]; then
            rm -rf "$new"
            echo "sss-game: $exe is current"
            continue
        fi
        # the generated C: NAME.c, and for a program qbooster split, NAME.h and NAME.N.c (ADR-1309)
        rm -f "$BIN/$name.c" "$BIN/$name.h" "$BIN/$name".[0-9]*.c "$BIN/$name.o" "$BIN/$name".[0-9]*.o
        mv -f "$new"/* "$BIN"/ && rmdir "$new"
        rm -f "$exe" "$exe.stamp"
        # shellcheck disable=SC2086
        timeout "$COMPILE_TIMEOUT" scripts/cc-program.sh ${WRAP[@]+"${WRAP[@]}"} "$exe" "$BIN/$name.c" "$CC" $CFLAGS -Iruntime/core -- $LIBS \
            </dev/null >"$log" 2>&1
        status=$?
        if [ "$status" -ne 0 ] || [ -s "$log" ] || [ ! -x "$exe" ]; then
            head -n 20 "$log" >&2
            echo "sss-game: the C compile of $src failed or printed warnings (status $status)" >&2
            rm -f "$exe"
            failed=1
            continue
        fi
        if [ "$TARGET" = wiiu-linux ]; then
            # a ppc32 executable (docs/adr/1431-*.md): NAME runs NAME.ppc under the
            # qemu-ppc in build/qemu, so SSS's runners execute it as a native binary
            [ -x "$ROOT/build/qemu/qemu-ppc" ] || die "no build/qemu/qemu-ppc (scripts/fetch-qemu.sh tools/wiiu/qemu-ppc.ref)"
            mv -f "$exe" "$exe.ppc"
            printf '#!/bin/sh\nexec "%s" "%s" "$@"\n' "$ROOT/build/qemu/qemu-ppc" "$exe.ppc" >"$exe"
            chmod +x "$exe"
        fi
        printf '%s\n' "$stamp" >"$exe.stamp"
    else
        link=
        if [ "$(uname -s)" = Linux ]; then
            mkdir -p "$BIN/curl-stub"
            link=$("$SSS/tools/curl-link-stub" "$BIN/curl-stub" 2>>"$log") || { tail -n 5 "$log" >&2; die "tools/curl-link-stub failed"; }
        fi
        rm -f "$exe"
        "$ROOT/scripts/with-qb64pe-lock.sh" "$0" --qb64pe-build "$src" "$exe" "$link" >>"$log" 2>&1
        if [ ! -x "$exe" ] || grep -Eiq 'error|fatal' "$log"; then
            tail -n 20 "$log" >&2
            echo "sss-game: qb64pe failed for $src" >&2
            failed=1
            continue
        fi
    fi
    echo "sss-game: built $exe with $BUILDER in $((SECONDS - start)) s"
done

# The qbooster build's --version and --help against the qb64pe build's
if [ "$BUILDER" = qbooster ] && [ -x "$BIN/sss" ] && grep -qx sss.bas <<<"$(printf '%s\n' "$@")"; then
    CLI="$ROOT/conformance/sss-game/cli.txt"
    if [ ! -f "$CLI" ]; then
        echo "sss-game: no $CLI; record it with scripts/dev.sh scripts/sss-game-oracle.sh --bless" >&2
        failed=1
    elif scripts/sss-cli.sh "$BIN/sss" "$OUT/cli" >"$OUT/cli.txt" 2>&1 &&
        diff <(grep -v '^#' "$CLI") "$OUT/cli.txt" >"$OUT/cli.diff"; then
        echo "sss-game: sss --version and --help print what the qb64pe build prints"
    else
        echo "sss-game: sss --version or --help differs from the qb64pe build (< qb64pe, > qbooster):" >&2
        head -n 20 "$OUT/cli.diff" >&2
        failed=1
    fi
fi
exit "$failed"
