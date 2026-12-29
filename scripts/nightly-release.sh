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
# uploaded under staging- names first, then each is swapped in for the old asset of its name
# (a delete and a rename, two calls apart), then assets that no build produced any more are
# removed. SHA256SUMS is swapped last.
set -euo pipefail

ROOT=${ROOT:-$(cd "$(dirname "$0")/.." && pwd -P)}
GH=${GH:-gh}
TAG=nightly
NOTES_TEMPLATE=$ROOT/tools/nightly/notes.md.in

die() { echo "nightly-release: $*" >&2; exit 1; }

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
    result=$("$GH" api --paginate "repos/$repo/actions/runs/$1/jobs?per_page=100" \
        --jq '.jobs[] | select(.name == "build-test") | .conclusion') || die "cannot read the jobs of run $1"
    [ "$result" = success ]
}
if [ -n "$latest" ]; then
    runs=$("$GH" api "repos/$repo/actions/workflows/ci.yml/runs?branch=main&status=success&per_page=50" \
        --jq '.workflow_runs[] | select(.event == "push" or .event == "schedule" or .event == "workflow_dispatch") | .id') || die "cannot list ci runs"
    for id in $runs; do
        if ran_tests "$id"; then run=$id; break; fi
    done
    [ -n "$run" ] || die "none of the latest successful runs of ci.yml on main ran every job"
fi
case $run in ''|*[!0-9]*) die "run id '$run' is not a number" ;; esac

# the run: what it built, and that it is the kind this release may publish
info=$("$GH" api "repos/$repo/actions/runs/$run" \
    --jq '[.head_sha, .head_branch, .status, .conclusion, .event, .created_at] | @tsv') \
    || die "cannot read run $run"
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

if [ -n "$require_newer" ] && "$GH" api "repos/$repo/releases/tags/$TAG" --jq .id >/dev/null 2>&1; then
    order=$("$GH" api "repos/$repo/compare/$TAG...$sha?per_page=1" --jq .status) || die "cannot compare $sha with the release"
    case $order in
        ahead|identical) ;;
        *) echo "nightly-release: the release is not from an earlier commit than run $run ($sha is $order); nothing to do"; exit 0 ;;
    esac
fi

if [ -z "$work" ]; then
    work=$(mktemp -d)
    trap 'rm -rf "$work"' EXIT
fi
rm -rf "${work:?}/dl" "${work:?}/out"
mkdir -p "$work/dl" "$work/out"

present=$("$GH" api --paginate "repos/$repo/actions/runs/$run/artifacts" \
    --jq '.artifacts[] | select(.expired == false) | .name') || die "cannot list the artifacts of run $run"

assets=()
while IFS='|' read -r art asset kind; do
    if ! grep -qxF "$art" <<<"$present"; then
        echo "skip: $art (the run has no such artifact)"
        continue
    fi
    dir=$work/dl/$art
    mkdir -p "$dir"
    "$GH" run download "$run" -R "$repo" -n "$art" -D "$dir" || die "cannot download artifact $art"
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
raw() { "$GH" api "repos/$repo/contents/$1?ref=$sha" -H 'Accept: application/vnd.github.raw'; }
sss=$(raw sss.ref | grep -v '^#' | tr -d '[:space:]') || die "cannot read sss.ref at $sha"
case $sss in *[!0-9a-f]*|'') die "sss.ref at $sha holds '$sss'" ;; esac
ra_file=$(raw tools/switch/retroarch.ref) || die "cannot read tools/switch/retroarch.ref at $sha"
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
asset_list() { "$GH" api "repos/$repo/releases/tags/$TAG" --jq '.assets[] | [.id, .name] | @tsv'; }
asset_id() { awk -F'\t' -v n="$2" '$2 == n { print $1; exit }' <<<"$1"; }

if ! "$GH" api "repos/$repo/releases/tags/$TAG" --jq .id >/dev/null 2>&1; then
    # the first release: a draft is invisible until it holds every asset
    "$GH" release create "$TAG" -R "$repo" --draft --prerelease --target "$sha" \
        --title "Nightly" --notes-file "$work/notes.md"
    for a in "${assets[@]}"; do "$GH" release upload "$TAG" -R "$repo" "$work/out/$a"; done
    "$GH" release edit "$TAG" -R "$repo" --draft=false --prerelease
    echo "created release $TAG at $sha"
    exit 0
fi

old=$(asset_list) || die "cannot list the assets of $TAG"
# leftovers of an interrupted run
while IFS=$'\t' read -r id name; do
    case $name in staging-*) "$GH" api -X DELETE "repos/$repo/releases/assets/$id" ;; esac
done <<<"$old"

mkdir -p "$work/stage"
for a in "${assets[@]}"; do
    cp "$work/out/$a" "$work/stage/staging-$a"
    "$GH" release upload "$TAG" -R "$repo" "$work/stage/staging-$a"
done
new=$(asset_list) || die "cannot list the assets of $TAG"

# swap in: SHA256SUMS last, so the sums name the files that are there by then
swap=()
for a in "${assets[@]}"; do [ "$a" = SHA256SUMS ] || swap+=("$a"); done
swap+=(SHA256SUMS)
for a in "${swap[@]}"; do
    sid=$(asset_id "$new" "staging-$a")
    [ -n "$sid" ] || die "staging-$a was not uploaded"
    oid=$(asset_id "$old" "$a")
    if [ -n "$oid" ]; then "$GH" api -X DELETE "repos/$repo/releases/assets/$oid"; fi
    "$GH" api -X PATCH "repos/$repo/releases/assets/$sid" -f "name=$a" >/dev/null
done

# assets no build of this run produced
while IFS=$'\t' read -r id name; do
    [ -n "$name" ] || continue
    case $name in staging-*) continue ;; esac
    keep=''
    for a in "${assets[@]}"; do [ "$a" = "$name" ] && keep=1; done
    if [ -z "$keep" ]; then "$GH" api -X DELETE "repos/$repo/releases/assets/$id"; fi
done <<<"$old"

# the tag moves to the run's commit; the notes follow
"$GH" api -X PATCH "repos/$repo/git/refs/tags/$TAG" -f "sha=$sha" -F force=true >/dev/null
"$GH" release edit "$TAG" -R "$repo" --prerelease --title "Nightly" --notes-file "$work/notes.md"

final=$(asset_list) || die "cannot list the assets of $TAG"
for a in "${assets[@]}"; do
    [ -n "$(asset_id "$final" "$a")" ] || die "asset $a is missing after the update"
done
if grep -q $'\tstaging-' <<<"$final"; then die "a staging asset is left after the update"; fi
echo "updated release $TAG to $sha (${#assets[@]} assets)"
