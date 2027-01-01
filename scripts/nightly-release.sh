#!/usr/bin/env bash
# Updates the public pre-release tagged `nightly` with the single-file downloads of one
# fully green CI run on main (docs/adr/1506-*.md). Run by .github/workflows/nightly.yml only;
# it is the one place that moves the `nightly` tag.
#
# usage: scripts/nightly-release.sh [--repo OWNER/REPO] (--run-id N | --latest)
#                                   [--require-newer] [--work DIR] [--no-publish]
#
#   --run-id N      the CI run whose artifacts are published
#   --latest        the latest successful run of ci.yml on main that ran every job
#   --require-newer do nothing when the release is from a later commit than the run's
#   --work DIR      keep the downloads, the assets (DIR/out) and the notes (DIR/notes.md) there
#   --no-publish    build the assets and the notes and stop before touching the release
#
# The run must be a completed, successful push, daily or manual run on main; anything else is
# refused before anything is downloaded. A run that left out the tests, because another one had
# passed them with the same files, has not built the downloads, and nothing is done
# (docs/adr/1802-*.md): the job build-test tells the two apart. Artifacts that the run did not
# upload are skipped; an artifact that does not hold what the table below expects is an
# error, and nothing is published. GH names the gh command (the test's stub), ROOT the
# checkout holding tools/nightly/notes.md.in.
#
# The release is replaced so that a reader never sees a half-updated set: the new assets are
# uploaded under names of this run alone, staging-DIGITS-NAME, first, then each is swapped in (the old asset is renamed to old-,
# the new one renamed to its name, the old one deleted), then assets that no build produced any
# more are removed. SHA256SUMS is swapped last.
#
# A gh call gets NIGHTLY_CALL_TIMEOUT seconds (default 300) and is tried 5 times, NIGHTLY_PAUSE
# seconds (default 10) times the attempt apart; `release create` is tried once. After a failed
# change of an asset the list is read again, and a change that is in effect counts as done. A
# failed read is an error, never an empty answer; only HTTP 404 means there is no published
# release. A run that gave up names the call: run the failed job again. The next run that
# publishes (one that left out the tests does nothing) gives old- assets whose name is missing
# their name back and removes other old- and staging- assets. A draft tagged nightly with no
# published release, as an interrupted first release leaves, is never deleted: the run stops.
# A list may lag behind the changes: what a run expects in it is read again, and a leftover
# staging- asset is read by its id before it is deleted.
set -euo pipefail

ROOT=${ROOT:-$(cd "$(dirname "$0")/.." && pwd -P)}
GH=${GH:-gh}
TAG=nightly
NOTES_TEMPLATE=$ROOT/tools/nightly/notes.md.in

die() { echo "nightly-release: $*" >&2; exit 1; }

CALL_TIMEOUT=${NIGHTLY_CALL_TIMEOUT:-300}
command -v timeout >/dev/null 2>&1 || die "the command timeout (GNU coreutils) is missing"
ghc() { timeout -k 10 "$CALL_TIMEOUT" "$GH" "$@"; }
AGAIN='run the failed job again (only a run that publishes repairs the release)'
# this run's own staging names: `upload --clobber` and the check of the uploads look names up in a
# list that may be behind, and must not find an asset of an earlier run or attempt
STAGING=staging-$(date +%s)$RANDOM-

PAUSE=${NIGHTLY_PAUSE:-10}
TRIES=5

# CHECK is a function and its arguments that reads whether a failed change took effect all the
# same, or `false` for a call that is simply repeated
attempt() { # WHAT CHECK COMMAND...
    local what=$1 check=$2 n
    shift 2
    for ((n = 1; ; n++)); do
        if "$@"; then return 0; fi
        echo "nightly-release: $what: bad answer (attempt $n of $TRIES)" >&2
        # shellcheck disable=SC2086
        if $check; then return 0; fi
        if [ "$n" -ge "$TRIES" ]; then
            echo "nightly-release: $what failed $TRIES times: $AGAIN" >&2
            return 1
        fi
        sleep "$((PAUSE * n))"
    done
}

# every --jq filter below ends its answer with the line "end": an answer without it is cut or empty
read_once() { # API-ARGS...
    local out
    out=$(ghc api "$@") || return 1
    [ "${out##*$'\n'}" = end ] || return 1
    sed '/^end$/d' <<<"$out"
}
get() { # WHAT API-ARGS...
    attempt "$1" false read_once "${@:2}" || exit 1
}

# artifact | asset | kind: file = the artifact's one file, tree = a tar.gz of its files (zip is not in every image)
TABLE='sss-macos|sss-macos-arm64.zip|file
sss-linux-x86_64|sss-linux-x86_64.tar.gz|file
sss-windows-x86_64|sss-windows-x86_64.zip|file
sss-apk|sss-android.apk|file
sss-ios-unsigned-ipa|sss-ios-unsigned.ipa|file
sss-switch-native|sss-switch-native.nro|file
sss-switch|sss-switch.tar.gz|tree
sss-vita-native|sss-vita-native.vpk|file
sss-vita|sss-vita.tar.gz|tree
sss-wiiu|sss-wiiu.tar.gz|tree'

sha256_of() {
    if command -v sha256sum >/dev/null 2>&1; then sha256sum "$@"; else shasum -a 256 "$@"; fi
}

repo=theraccoonbear/QBooster run='' latest='' require_newer='' work='' publish=1
while [ $# -gt 0 ]; do
    case $1 in
        --repo) [ $# -ge 2 ] || die "--repo needs a value"; repo=$2; shift ;;
        --run-id) [ $# -ge 2 ] || die "--run-id needs a value"; run=$2; shift ;;
        --latest) latest=1 ;;
        --require-newer) require_newer=1 ;;
        --work) [ $# -ge 2 ] || die "--work needs a value"; work=$2; shift ;;
        --no-publish) publish='' ;;
        *) die "unknown argument '$1' (see the header of $0)" ;;
    esac
    shift
done
case $repo in */*) ;; *) die "--repo must be OWNER/REPO" ;; esac
if [ -n "$latest" ] && [ -n "$run" ]; then die "--run-id and --latest are exclusive"; fi
if [ -z "$latest" ] && [ -z "$run" ]; then die "one of --run-id and --latest is required"; fi
[ -f "$NOTES_TEMPLATE" ] || die "missing $NOTES_TEMPLATE"

ran_tests() { # RUN
    local result
    result=$(get "read the jobs of run $1" --paginate "repos/$repo/actions/runs/$1/jobs?per_page=100" \
        --jq '(.jobs[] | select(.name == "build-test") | .conclusion), "end"') || exit 1
    [ "$result" = success ]
}
if [ -n "$latest" ]; then
    runs=$(get "list ci runs" "repos/$repo/actions/workflows/ci.yml/runs?branch=main&status=success&per_page=50" \
        --jq '(.workflow_runs[] | select(.event == "push" or .event == "schedule" or .event == "workflow_dispatch") | .id), "end"') || exit 1
    for id in $runs; do
        if ran_tests "$id"; then run=$id; break; fi
    done
    [ -n "$run" ] || die "none of the latest successful runs of ci.yml on main ran every job"
fi
case $run in ''|*[!0-9]*) die "run id '$run' is not a number" ;; esac

# the run: what it built, and that it is the kind this release may publish
info=$(get "read run $run" "repos/$repo/actions/runs/$run" \
    --jq '([.head_sha, .head_branch, .status, .conclusion, .event, .created_at] | @tsv), "end"') || exit 1
IFS=$'\t' read -r sha branch status conclusion event created <<<"$info"
case $sha in *[!0-9a-f]*|'') die "run $run: no commit in '$info'" ;; esac
[ ${#sha} -eq 40 ] || die "run $run: commit '$sha' is not 40 hex digits"
[ "$branch" = main ] || die "run $run is on branch '$branch', not main"
[ "$status" = completed ] || die "run $run is '$status', not completed"
[ "$conclusion" = success ] || die "run $run concluded '$conclusion', not success"
case $event in push|schedule|workflow_dispatch) ;; *) die "run $run is a '$event' run; only push, schedule and workflow_dispatch runs publish" ;; esac
if ! ran_tests "$run"; then
    echo "nightly-release: run $run left out the tests and has not built the downloads: a complete run publishes them; nothing to do"
    exit 0
fi

# the id of the published release, or nothing when GitHub answers 404
published_once() {
    local out
    if out=$(ghc api "repos/$repo/releases/tags/$TAG" --jq '.id, "end"' 2>&1); then
        [[ $out =~ ^([0-9]+)$'\n'end$ ]] || return 1
        echo "${BASH_REMATCH[1]}"
    else
        case $out in *'(HTTP 404)'*) return 0 ;; esac
        echo "$out" >&2
        return 1
    fi
}
published_release() { attempt "read the release $TAG" false published_once; }

if [ -n "$require_newer" ]; then
    rid=$(published_release) || exit 1
    if [ -n "$rid" ]; then
        order=$(get "compare $sha with the release" "repos/$repo/compare/$TAG...$sha?per_page=1" --jq '.status, "end"') || exit 1
        case $order in
            ahead|identical) ;;
            *) echo "nightly-release: the release is not from an earlier commit than run $run ($sha is $order); nothing to do"; exit 0 ;;
        esac
    fi
fi

if [ -z "$work" ]; then
    work=$(mktemp -d)
    trap 'rm -rf "$work"' EXIT
fi
rm -rf "${work:?}/dl" "${work:?}/out"
mkdir -p "$work/dl" "$work/out"

present=$(get "list the artifacts of run $run" --paginate "repos/$repo/actions/runs/$run/artifacts" \
    --jq '(.artifacts[] | select(.expired == false) | .name), "end"') || exit 1

download_once() { # ARTIFACT DIR
    rm -rf "$2"
    mkdir -p "$2"
    ghc run download "$run" -R "$repo" -n "$1" -D "$2"
}

assets=()
while IFS='|' read -r art asset kind; do
    if ! grep -qxF "$art" <<<"$present"; then
        echo "skip: $art (the run has no such artifact)"
        continue
    fi
    dir=$work/dl/$art
    attempt "download artifact $art" false download_once "$art" "$dir" || exit 1
    case $kind in
        file)
            n=$(find "$dir" -type f | wc -l)
            [ "$n" -eq 1 ] || die "artifact $art holds $n files, expected exactly one"
            cp "$(find "$dir" -type f)" "$work/out/$asset"
            ;;
        tree)
            [ "$(find "$dir" -type f | wc -l)" -ge 1 ] || die "artifact $art holds no files"
            (cd "$dir" && find . -type f | LC_ALL=C sort >"$work/$art.list" && tar -czf "$work/out/$asset" -T "$work/$art.list") \
                || die "cannot archive artifact $art"
            ;;
        *) die "bad table kind '$kind'" ;;
    esac
    assets+=("$asset")
    echo "asset: $asset (from $art)"
done <<<"$TABLE"
[ ${#assets[@]} -gt 0 ] || die "run $run uploaded none of the artifacts this release publishes; the release is left as it is"

(cd "$work/out" && sha256_of "${assets[@]}" >SHA256SUMS) || die "cannot write SHA256SUMS"
assets+=(SHA256SUMS)

# release notes: the template with its @NAME@ fields filled in, and only the lines of assets present
raw_once() { # PATH
    local out
    out=$(ghc api "repos/$repo/contents/$1?ref=$sha" -H 'Accept: application/vnd.github.raw') || return 1
    [ -n "$out" ] || return 1
    printf '%s\n' "$out"
}
raw() { attempt "read $1 at $sha" false raw_once "$1"; }
sss_file=$(raw sss.ref) || exit 1
sss=$(grep -v '^#' <<<"$sss_file" | tr -d '[:space:]') || die "cannot read sss.ref at $sha"
case $sss in *[!0-9a-f]*|'') die "sss.ref at $sha holds '$sss'" ;; esac
ra_file=$(raw tools/switch/retroarch.ref) || exit 1
ra_commit=$(grep -v '^#' <<<"$ra_file" | tr -d '[:space:]')
ra_tag=$(grep -o -E 'RetroArch v[0-9][0-9.]*' <<<"$ra_file" | head -n 1 | cut -d' ' -f2 || true)
[ -n "$ra_tag" ] || ra_tag='(see tools/switch/retroarch.ref)'
built=${created/T/ }
built=${built%Z}' UTC'

{
    while IFS= read -r line || [ -n "$line" ]; do
        case $line in
            '[['*']]'*)
                key=${line#'[['}
                key=${key%%']]'*}
                rest=${line#*']]'}
                keep=''
                for a in "${assets[@]}"; do [ "$a" = "$key" ] && keep=1; done
                [ -n "$keep" ] || continue
                line=$rest
                ;;
        esac
        line=${line//@QB_COMMIT@/$sha}
        line=${line//@QB_SHORT@/${sha:0:12}}
        line=${line//@SSS_COMMIT@/$sss}
        line=${line//@SSS_SHORT@/${sss:0:12}}
        line=${line//@RETROARCH_TAG@/$ra_tag}
        line=${line//@RETROARCH_COMMIT@/$ra_commit}
        line=${line//@BUILT@/$built}
        line=${line//@RUN@/$run}
        line=${line//@REPO@/$repo}
        printf '%s\n' "$line"
    done <"$NOTES_TEMPLATE"
} >"$work/notes.md"
if grep -q '@[A-Z_]*@' "$work/notes.md"; then die "release notes still hold a field: $(grep -o '@[A-Z_]*@' "$work/notes.md" | head -n 1)"; fi

if [ -z "$publish" ]; then
    echo "no-publish: assets in $work/out, notes in $work/notes.md"
    exit 0
fi

# publish
releases_once() { # lines of ID, DRAFT
    read_once --paginate "repos/$repo/releases?per_page=100" \
        --jq "(.[] | select(.tag_name == \"$TAG\") | [.id, .draft] | @tsv), \"end\""
}
releases_of_tag() { attempt "list the releases" false releases_once; }

asset_list_once() {
    read_once "repos/$repo/releases/$rid" --jq '(.assets[] | [.id, .name] | @tsv), "end"'
}
asset_list() { attempt "list the assets of $TAG" false asset_list_once; }
asset_id() { awk -F'\t' -v n="$2" '$2 == n { print $1; exit }' <<<"$1"; }
asset_gone() { local l; l=$(asset_list_once) && ! grep -q "^$1"$'\t' <<<"$l"; }
asset_named() { local l; l=$(asset_list_once) && grep -qxF "$1"$'\t'"$2" <<<"$l"; }

delete_asset() { # ID NAME
    attempt "delete asset $1 ($2)" "asset_gone $1" ghc api -X DELETE "repos/$repo/releases/assets/$1" || exit 1
}
asset_name_once() { # ID; nothing when GitHub answers 404
    local out
    if out=$(ghc api "repos/$repo/releases/assets/$1" --jq '.name, "end"' 2>&1); then
        [ "${out##*$'\n'}" = end ] || return 1
        sed '/^end$/d' <<<"$out"
    else
        case $out in *'(HTTP 404)'*) return 0 ;; esac
        echo "$out" >&2
        return 1
    fi
}
# the list, once it shows every upload
staged_once() {
    local l a
    l=$(asset_list_once) || return 1
    for a in "${assets[@]}"; do
        [ -n "$(asset_id "$l" "$STAGING$a")" ] || { echo "nightly-release: $STAGING$a was not uploaded" >&2; return 1; }
    done
    printf '%s\n' "$l"
}
updated_once() {
    local l a
    l=$(asset_list_once) || return 1
    for a in "${assets[@]}"; do
        [ -n "$(asset_id "$l" "$a")" ] || { echo "nightly-release: asset $a is missing after the update" >&2; return 1; }
    done
    if grep -q -E $'\t(staging|old)-' <<<"$l"; then
        echo "nightly-release: a staging or old asset is left after the update" >&2
        return 1
    fi
}
rename_asset() { # ID FROM TO; returns the failure, for the caller to undo what came before
    attempt "rename asset $1 ($2) to $3" "asset_named $1 $3" \
        ghc api -X PATCH "repos/$repo/releases/assets/$1" -f "name=$3" >/dev/null
}
# --clobber: a repeated upload replaces what the failed one left under that name
upload() { # FILE
    attempt "upload ${1##*/}" false ghc release upload "$TAG" -R "$repo" "$1" --clobber || exit 1
}

rid=$(published_release) || exit 1
if [ -z "$rid" ]; then
    entries=$(releases_of_tag) || exit 1
    rid=$(awk -F'\t' '$2 == "false" { print $1; exit }' <<<"$entries")
fi

if [ -z "$rid" ]; then
    # the first release: a draft is invisible until it holds every asset. A draft that is there
    # already may be a release that a person hid, so it is left alone.
    draft=$(awk -F'\t' '{ print $1; exit }' <<<"$entries")
    [ -z "$draft" ] || die "a draft release tagged $TAG exists (id $draft) and no published one: publish or delete it at https://github.com/$repo/releases, then run the failed job again"
    # once only: after a lost answer the list may not show the draft yet, and a second call makes a second one
    ghc release create "$TAG" -R "$repo" --draft --prerelease --target "$sha" --title "Nightly" --notes-file "$work/notes.md" \
        || die "create the release $TAG failed and is not repeated: delete a draft tagged $TAG at https://github.com/$repo/releases if there is one, then run the failed job again"
    for a in "${assets[@]}"; do upload "$work/out/$a"; done
    attempt "publish the release $TAG" false ghc release edit "$TAG" -R "$repo" --draft=false --prerelease || exit 1
    echo "created release $TAG at $sha"
    exit 0
fi

old=$(asset_list) || exit 1
# leftovers of an interrupted run: a name that is missing gets its old file back first
while IFS=$'\t' read -r id name; do
    case $name in
        old-*)
            if [ -z "$(asset_id "$old" "${name#old-}")" ]; then
                rename_asset "$id" "$name" "${name#old-}" || exit 1
            else
                delete_asset "$id" "$name"
            fi
            ;;
        staging-*)
            # by now it may be a live asset that a list behind still shows under this name
            now=$(attempt "read asset $id ($name)" false asset_name_once "$id") || exit 1
            case $now in staging-*) delete_asset "$id" "$now" ;; esac
            ;;
    esac
done <<<"$old"
old=$(asset_list) || exit 1

mkdir -p "$work/stage"
for a in "${assets[@]}"; do
    cp "$work/out/$a" "$work/stage/$STAGING$a"
    upload "$work/stage/$STAGING$a"
done
new=$(attempt "list the uploads to $TAG" false staged_once) || exit 1

# swap in: SHA256SUMS last, so the sums name the files that are there by then
swap=()
for a in "${assets[@]}"; do [ "$a" = SHA256SUMS ] || swap+=("$a"); done
swap+=(SHA256SUMS)
for a in "${swap[@]}"; do
    sid=$(asset_id "$new" "$STAGING$a")
    oid=$(asset_id "$old" "$a")
    # the old file is kept until the new one has its name
    if [ -n "$oid" ]; then rename_asset "$oid" "$a" "old-$a" || exit 1; fi
    if ! rename_asset "$sid" "$STAGING$a" "$a"; then
        # if this fails too, the next run gives the old file its name back
        if [ -n "$oid" ]; then rename_asset "$oid" "old-$a" "$a" || true; fi
        exit 1
    fi
    if [ -n "$oid" ]; then delete_asset "$oid" "old-$a"; fi
done

# assets no build of this run produced, from the list of before the uploads: a list read now may
# still show a new asset under its staging- name, and it would be deleted
while IFS=$'\t' read -r id name; do
    [ -n "$name" ] || continue
    keep=''
    for a in "${assets[@]}"; do [ "$a" = "$name" ] && keep=1; done
    if [ -z "$keep" ]; then delete_asset "$id" "$name"; fi
done <<<"$old"

# the tag moves to the run's commit; the notes follow
attempt "move the tag $TAG" false ghc api -X PATCH "repos/$repo/git/refs/tags/$TAG" -f "sha=$sha" -F force=true >/dev/null || exit 1
attempt "edit the release notes" false ghc release edit "$TAG" -R "$repo" --prerelease --title "Nightly" \
    --notes-file "$work/notes.md" || exit 1

attempt "check the assets of $TAG" false updated_once || exit 1
echo "updated release $TAG to $sha (${#assets[@]} assets)"
