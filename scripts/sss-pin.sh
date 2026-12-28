#!/usr/bin/env bash
# Move the SSS pin (sss.ref) to a new commit and redo everything the pin ties to
# it, as the pin-bump pull requests did by hand (#484, #491, #495, #497):
#
#   1. checks that SHA is a 40-digit commit present upstream
#   2. writes sss.ref
#   3. fetches SSS at SHA (container, network on: scripts/fetch-sss.sh)
#   4. re-blesses every pin-tied file from qb64pe in the container:
#      scripts/sss-audio-oracle.sh --bless (conformance/sss-audio/expected.txt) and
#      scripts/sss-game-oracle.sh --bless (conformance/sss-game/: cli.txt, imgdiff.txt,
#      render-baseline.txt, milestones/*.log)
#   5. moves the SHA citations: THIRD_PARTY_NOTICES.md (the SSS row), apps/apps.json (the
#      address of SSS's licence), ADR-1056 ("at pinned commit") and ADR-1062 ("git grep
#      at"); each must match exactly once.
#      History lines that name older pins and measurements are left as they are; a
#      new "Re-bless for the pin" line is added to ADR-1049 and ADR-1053
#   6. runs the container checks (make, make test, make rt-test, make sss-test,
#      make sss-game, sss-render, sss-playthrough, sss-audio-test, the web build and
#      web-test), each logged in build/sss-pin/NAME.log, unless --no-check
#   7. prints a summary: the files changed, the re-bless messages, the check results,
#      the tests and scenes that newly pass or fail against the ratchets, and a PR
#      body paragraph
#
# It never edits conformance/sss-passing.txt or conformance/sss-render-passing.txt:
# which tests and scenes join or leave them is a decision for a person. While #485
# is open, slingshot2 and slingshot2_dive stay out of the render ratchet.
#
# usage: scripts/sss-pin.sh [--no-check] [--note TEXT] [--issue N] SHA
#   --no-check   stop after the re-bless and the citations
#   --note TEXT  what the new pin changes, for the re-bless lines of ADR-1049 and
#                ADR-1053 (default: "pin bump")
#   --issue N    the pin-bump issue, cited in those lines
#
# Runs on the host; the container (scripts/dev.sh) is used where it is needed. Exits
# non-zero on any failure and leaves the tree as it is for inspection. Every command
# runs under a wall-clock limit with stdin from /dev/null.
#
# Environment:
#   SSS_URL   upstream repository (default as scripts/fetch-sss.sh)
#
# scripts/sss-pin-test.sh sources this file and tests the citation functions.
set -euo pipefail

ROOT=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd -P)
SSS_URL=${SSS_URL:-https://github.com/theraccoonbear/Super-Spaceguy-Shooter}

die() { echo "sss-pin: $*" >&2; exit 2; }

# every citation of the current pin outside the history lines: "FILE-GLOB|TEXT",
# the pin written as @
CITATIONS=(
    'THIRD_PARTY_NOTICES.md|pinned by `sss.ref` (`@`)'
    'apps/apps.json|/Super-Spaceguy-Shooter/blob/@/LICENSE'
    'docs/adr/1056-*.md|at pinned commit `@`'
    'docs/adr/1062-*.md|`git grep` at `@`'
)

file_of() {
    local g matches
    # shellcheck disable=SC2206
    matches=($ROOT/$1)
    [ "${#matches[@]}" -eq 1 ] && [ -f "${matches[0]}" ] || die "$1 does not name exactly one file"
    printf '%s\n' "${matches[0]}"
}

# replace_once FILE FROM TO: FROM must occur exactly once
replace_once() {
    local f=$1 from=$2 to=$3 content rest
    content=$(cat "$f"; printf x)
    content=${content%x}
    [[ $content == *"$from"* ]] || die "$f: no occurrence of: $from"
    rest=${content#*"$from"}
    [[ $rest != *"$from"* ]] || die "$f: more than one occurrence of: $from"
    printf '%s' "${content/"$from"/"$to"}" >"$f"
}

# move_citations OLD NEW: sss.ref and the citations of CITATIONS
move_citations() {
    local old=$1 new=$2 c f text
    replace_once "$ROOT/sss.ref" "$old" "$new"
    for c in "${CITATIONS[@]}"; do
        f=$(file_of "${c%%|*}")
        text=${c#*|}
        replace_once "$f" "${text//@/$old}" "${text//@/$new}"
    done
}

# add_history_line FILE LINE: after the last "- Re-bless for the pin" line
add_history_line() {
    local f=$1 line=$2
    grep -q '^- Re-bless for the pin ' "$f" || die "$f: no \"Re-bless for the pin\" line to follow"
    LINE=$line awk '
        { a[NR] = $0 }
        /^- Re-bless for the pin / { last = NR }
        END { for (i = 1; i <= NR; i++) { print a[i]; if (i == last) print ENVIRON["LINE"] } }
    ' "$f" >"$f.new"
    mv "$f.new" "$f"
}

# changed_lines FILE: changed lines of a file against HEAD, the "# sss:" header excepted
changed_lines() {
    git -C "$ROOT" diff -U0 --no-color HEAD -- "$1" | awk '
        /^(\+\+\+|---)/ { next }
        /^[+-]# sss: / { next }
        /^[+-]/ { n++ }
        END { print n + 0 }'
}

# render_counts: "SCENES_PASS SCENES FRAMES_MATCH FRAMES" of render-baseline.txt
render_counts() {
    awk -F'\t' '!/^#/ && NF >= 3 {
        s++; if ($3 == "pass") p++
        n = split($4, t, " "); for (i = 1; i <= n; i++) { f++; if (t[i] ~ /:match$/) m++ }
    } END { print p + 0, s + 0, m + 0, f + 0 }' "$ROOT/conformance/sss-game/render-baseline.txt"
}

LOGDIR=$ROOT/build/sss-pin
declare -a RESULTS=()
FAILED=0

# run_step NAME CMD...: run, log to LOGDIR/NAME.log, record the result
run_step() {
    local name=$1 st=0
    shift
    echo "sss-pin: $name: $*"
    timeout 4000 "$@" </dev/null >"$LOGDIR/$name.log" 2>&1 || st=$?
    if [ "$st" -eq 0 ]; then
        RESULTS+=("pass  $name")
    else
        RESULTS+=("FAIL  $name (exit $st; $LOGDIR/$name.log)")
        FAILED=1
        tail -n 15 "$LOGDIR/$name.log" | cut -c1-300
    fi
    return 0
}

verify_upstream() {
    local sha=$1 d=$LOGDIR/verify
    rm -rf "$d"
    mkdir -p "$d"
    git -C "$d" init -q
    timeout 300 git -C "$d" fetch -q --depth 1 "$SSS_URL" "$sha" </dev/null ||
        die "$sha is not fetchable from $SSS_URL"
    [ "$(git -C "$d" rev-parse FETCH_HEAD)" = "$sha" ] || die "$SSS_URL gave another commit for $sha"
    [ "$(git -C "$d" cat-file -t FETCH_HEAD)" = commit ] || die "$sha is not a commit"
    rm -rf "$d"
}

main() {
    local nocheck=0 note='pin bump' issue='' sha=''
    while [ $# -gt 0 ]; do
        case $1 in
        --no-check) nocheck=1 ;;
        --note) [ $# -ge 2 ] || die "--note needs a text"; note=$2; shift ;;
        --issue) [ $# -ge 2 ] || die "--issue needs a number"; issue=$2; shift ;;
        -h | --help) sed -n '2,/^set -euo/p' "${BASH_SOURCE[0]}" | sed '$d'; exit 0 ;;
        -*) die "unknown option $1 (usage: scripts/sss-pin.sh [--no-check] [--note TEXT] [--issue N] SHA)" ;;
        *) [ -z "$sha" ] || die "more than one SHA"; sha=$1 ;;
        esac
        shift
    done
    [ -n "$sha" ] || die "usage: scripts/sss-pin.sh [--no-check] [--note TEXT] [--issue N] SHA"
    [[ $sha =~ ^[0-9a-f]{40}$ ]] || die "SHA must be 40 lowercase hex digits, got: $sha"
    [ -z "$issue" ] || [[ $issue =~ ^[0-9]+$ ]] || die "--issue must be a number, got: $issue"

    local old
    old=$(grep -v '^#' "$ROOT/sss.ref" | tr -d '[:space:]')
    [[ $old =~ ^[0-9a-f]{40}$ ]] || die "sss.ref does not hold a 40-digit SHA"
    [ "$old" != "$sha" ] || die "sss.ref already pins $sha"
    if [ -n "$(git -C "$ROOT" status --porcelain --untracked-files=no)" ]; then
        die "the working tree has uncommitted changes to tracked files; start from a clean branch"
    fi

    mkdir -p "$LOGDIR"
    echo "sss-pin: checking that $sha exists upstream"
    verify_upstream "$sha"

    echo "sss-pin: sss.ref and citations: $old -> $sha"
    move_citations "$old" "$sha"

    local dev=$ROOT/scripts/dev.sh
    run_step fetch env QBOOSTER_DEV_NET=1 "$dev" scripts/fetch-sss.sh
    [ "$FAILED" -eq 0 ] || summary_and_exit "$sha" "$old" "$note" "$issue"
    run_step build "$dev" make WERROR=1
    [ "$FAILED" -eq 0 ] || summary_and_exit "$sha" "$old" "$note" "$issue"
    run_step bless-audio "$dev" scripts/sss-audio-oracle.sh --bless
    run_step bless-game "$dev" scripts/sss-game-oracle.sh --bless
    [ "$FAILED" -eq 0 ] || summary_and_exit "$sha" "$old" "$note" "$issue"

    local audio_msg game_msg qver
    audio_msg=$(grep -h '^sss-audio-oracle: blessed ' "$LOGDIR/bless-audio.log" | tail -n 1)
    game_msg=$(grep -h '^sss-game-oracle: blessed ' "$LOGDIR/bless-game.log" | tail -n 1)
    [ -n "$audio_msg" ] && [ -n "$game_msg" ] || { RESULTS+=("FAIL  bless message missing in the logs"); FAILED=1; summary_and_exit "$sha" "$old" "$note" "$issue"; }
    audio_msg=${audio_msg#*: }
    game_msg=${game_msg#*: }
    qver=$(sed -n 's/^# qb64pe: //p' "$ROOT/conformance/sss-game/cli.txt")

    local cite=${issue:+; #$issue} sums_changed game_files='' f counts
    sums_changed=$(changed_lines conformance/sss-audio/expected.txt)
    for f in "$ROOT"/conformance/sss-game/{cli.txt,imgdiff.txt,render-baseline.txt,milestones/*.log}; do
        f=${f#"$ROOT"/conformance/sss-game/}
        if [ "$(changed_lines "conformance/sss-game/$f")" -ne 0 ]; then
            game_files+="${game_files:+,} $f"
        fi
    done
    counts=$(render_counts)
    set -- $counts
    local game_line audio_line
    game_line="- Re-bless for the pin $sha ($note$cite), in the container: \"$game_msg\"; the qb64pe build passes $1 of $2 scenes ($3 of $4 frames) in render-baseline.txt. "
    if [ -n "$game_files" ]; then
        game_line+="Besides the SHA header lines, these files changed:$game_files."
    else
        game_line+="Only the SHA header lines changed."
    fi
    if [ "$sums_changed" -eq 0 ]; then
        audio_line="- Re-bless for the pin $sha (${issue:+#$issue}${issue:+, }$note), in the container: \"$audio_msg\"; only the header line changed, the recorded sums are the same."
    else
        audio_line="- Re-bless for the pin $sha (${issue:+#$issue}${issue:+, }$note), in the container: \"$audio_msg\"; $sums_changed recorded lines changed besides the header line."
    fi
    add_history_line "$(file_of 'docs/adr/1049-*.md')" "$game_line"
    add_history_line "$(file_of 'docs/adr/1053-*.md')" "$audio_line"

    if [ "$nocheck" -eq 0 ]; then
        local jobs web=(env QBOOSTER_DEV_TARGET=emscripten "$dev")
        jobs=$(nproc)
        run_step check-test "$dev" make test JOBS="$jobs"
        run_step check-rt-test "$dev" make rt-test
        run_step check-sss-test "$dev" make sss-test JOBS="$jobs"
        run_step check-sss-game "$dev" make sss-game
        run_step check-sss-render "$dev" make sss-render JOBS="$jobs"
        run_step check-sss-playthrough "$dev" make sss-playthrough
        run_step check-sss-audio-test "$dev" make sss-audio-test
        run_step check-web-jspi "${web[@]}" make TARGET=wasm BACKEND=browser WASM=jspi WERROR=1
        run_step check-web-asyncify "${web[@]}" make TARGET=wasm BACKEND=browser WASM=asyncify WERROR=1
        run_step check-web-test "${web[@]}" make TARGET=wasm web-test
    fi
    summary_and_exit "$sha" "$old" "$note" "$issue" "$qver"
}

summary_and_exit() {
    local sha=$1 old=$2 note=$3 issue=$4 qver=${5:-} r l
    echo
    echo "== sss-pin summary: $old -> $sha =="
    echo "files changed:"
    git -C "$ROOT" status --porcelain --untracked-files=no | sed 's/^/  /'
    echo "steps:"
    for r in "${RESULTS[@]}"; do echo "  $r"; done
    echo "ratchets (conformance/sss-passing.txt and sss-render-passing.txt are not edited by this script):"
    for l in "$LOGDIR"/check-sss-test.log "$LOGDIR"/check-sss-render.log; do
        [ -f "$l" ] || continue
        grep -E '^(newly passing|sss-tests: required|sss-render: ratcheted|qb64pe baseline scenes not passing)' "$l" | sed "s|^|  $(basename "$l" .log): |" | cut -c1-600 || true
    done
    echo "  slingshot2 and slingshot2_dive stay out of the render ratchet while #485 is open."
    if [ "$FAILED" -ne 0 ]; then
        echo "sss-pin: FAILED; the tree is left as it is for inspection (logs in $LOGDIR)" >&2
        exit 1
    fi
    cat <<EOF

PR body paragraph:

Moves sss.ref to $sha ($note${issue:+; #$issue}). The re-bless of conformance/sss-audio/expected.txt and conformance/sss-game/ from ${qver:-qb64pe} in the container is legitimate because the pinned input changed, not to make a failing case pass; the SHA citations in THIRD_PARTY_NOTICES.md, apps/apps.json, ADR-1056 and ADR-1062 move with the pin, and ADR-1049 and ADR-1053 gain a re-bless line each. The ratchet files are changed by hand from the sss-test and sss-render results.
EOF
    exit 0
}

if [ "${BASH_SOURCE[0]}" = "$0" ]; then
    main "$@"
fi
