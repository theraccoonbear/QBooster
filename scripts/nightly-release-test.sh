#!/usr/bin/env bash
# Tests of scripts/nightly-release.sh with fixture artifacts and a stub gh that keeps a release
# in a directory: no network. Covers the refusals (a run that is not a green one on main), a run that
# left out the tests,
# asset naming, the archives of tree artifacts, SHA256SUMS, skipping absent artifacts, the release
# notes template, and the publish sequence (a first release; replacing an existing one so that
# no staging asset is left, an asset no build made any more is removed, and the tag moves last),
# and bad answers of GitHub: each call in turn answers badly once (the run still ends with a
# complete release), or for good (the run names the call, and the next run repairs the release).
set -uo pipefail
export LC_ALL=C

ROOT=$(cd "$(dirname "$0")/.." && pwd -P)
SCRIPT=$ROOT/scripts/nightly-release.sh
export NIGHTLY_PAUSE=0
T=$(mktemp -d)
trap 'rm -rf "$T"' EXIT
fail=0
check() { if [ "$2" = "$3" ]; then :; else echo "nightly-release-test: $1: got '$2', want '$3'"; fail=1; fi; }
contains() { case $3 in *"$2"*) ;; *) echo "nightly-release-test: $1: missing '$2' in: $3"; fail=1 ;; esac; }
lacks() { case $3 in *"$2"*) echo "nightly-release-test: $1: unexpected '$2' in: $3"; fail=1 ;; *) ;; esac; }

SHA=0123456789abcdef0123456789abcdef01234567
OTHER=fedcba9876543210fedcba9876543210fedcba98
SSS=ee7b60bdf34079ef4d1aaea135f153a6d81f6e25
RA=69a4f0ea1e8aaf442ae4858f2e7f2b31a1776576

# the stub: fixtures in $FIX, the release in $REL (assets.tsv, tag, notes, exists, draft), calls in $REL/calls.log.
# $REL/fault makes calls answer badly: "CLASS N MODE" for the Nth call of a class (change: what alters
# the release; read: the rest), or "match 0 ERE" for every call whose arguments match.
cat >"$T/gh" <<'EOF'
#!/usr/bin/env bash
set -u
echo "$*" >>"$REL/calls.log"
args="$*"
next_id() { n=$(cat "$REL/nextid" 2>/dev/null || echo 100); echo $((n + 1)) >"$REL/nextid"; echo $((n + 1)); }
has_id() { grep -q "^$1	" "$REL/assets.tsv"; }
not_found() { echo '{"message":"Not Found","status":"404"}'; echo 'gh: Not Found (HTTP 404)' >&2; return 1; }
published() { [ -f "$REL/exists" ] && [ ! -f "$REL/draft" ]; }

serve() {
    case $args in
        "api repos/"*"/actions/workflows/ci.yml/runs?"*) cat "$FIX/latest" ;;
        "api --paginate repos/"*"/actions/runs/"*"/artifacts"*) ls "$FIX/artifacts" ;;
        "api --paginate repos/"*"/actions/runs/"*"/jobs?"*)
            id=${args#*/actions/runs/}; id=${id%%/*}
            if [ -f "$FIX/reused.$id" ]; then echo skipped; else echo success; fi ;;
        "api repos/"*"/compare/nightly..."*) cat "$FIX/order" ;;
        "api repos/"*"/actions/runs/"*) cat "$FIX/runinfo" ;;
        "api repos/"*"/contents/sss.ref?"*) cat "$FIX/sss.ref" ;;
        "api repos/"*"/contents/tools/switch/retroarch.ref?"*) cat "$FIX/retroarch.ref" ;;
        "api repos/"*"/releases/tags/nightly"*)
            published || { not_found; return; }
            case $args in *assets*) cat "$REL/assets.tsv" ;; *) echo 1 ;; esac ;;
        "api repos/"*"/releases/1 "*) [ -f "$REL/exists" ] || { not_found; return; }; cat "$REL/assets.tsv" ;;
        "api --paginate repos/"*"/releases?per_page="*)
            if [ -f "$REL/exists" ]; then printf '1\t%s\n' "$([ -f "$REL/draft" ] && echo true || echo false)"; fi ;;
        "api -X DELETE repos/"*"/releases/assets/"*)
            id=${args##*/}
            has_id "$id" || { not_found; return; }
            grep -v "^$id	" "$REL/assets.tsv" >"$REL/assets.new"; mv "$REL/assets.new" "$REL/assets.tsv" ;;
        "api -X DELETE repos/"*"/releases/1")
            [ -f "$REL/exists" ] || { not_found; return; }
            rm -f "$REL/exists" "$REL/draft"; : >"$REL/assets.tsv" ;;
        "api -X PATCH repos/"*"/releases/assets/"*" -f name="*)
            id=${args%% -f *}; id=${id##*/}; name=${args##*-f name=}
            has_id "$id" || { not_found; return; }
            if awk -F'\t' -v id="$id" -v name="$name" '$1 != id && $2 == name { f = 1 } END { exit !f }' "$REL/assets.tsv"; then
                echo 'gh: Validation Failed: already_exists (HTTP 422)' >&2; return 1
            fi
            awk -F'\t' -v id="$id" -v name="$name" 'BEGIN { OFS = "\t" } $1 == id { $2 = name } { print }' \
                "$REL/assets.tsv" >"$REL/assets.new"; mv "$REL/assets.new" "$REL/assets.tsv" ;;
        "api -X PATCH repos/"*"/git/refs/tags/nightly -f sha="*) echo "${args##*-f sha=}" | cut -d' ' -f1 >"$REL/tag" ;;
        "run download "*)
            set -- $args
            name='' dir=''
            while [ $# -gt 0 ]; do
                case $1 in -n) name=$2; shift ;; -D) dir=$2; shift ;; esac
                shift
            done
            [ -d "$FIX/artifacts/$name" ] || { echo "no such artifact $name" >&2; return 1; }
            cp -r "$FIX/artifacts/$name/." "$dir/" ;;
        "release create "*)
            [ ! -f "$REL/exists" ] || touch "$REL/duplicate"
            touch "$REL/exists"; : >>"$REL/assets.tsv"
            case $args in *--draft*) touch "$REL/draft" ;; esac
            f=${args##*--notes-file }; cp "${f%% *}" "$REL/notes" ;;
        "release upload "*)
            [ -f "$REL/exists" ] || { not_found; return; }
            set -- $args
            name=$(basename "$6")
            if cut -f2 "$REL/assets.tsv" | grep -qxF "$name"; then
                [ "${7:-}" = --clobber ] || { echo 'gh: already_exists (HTTP 422)' >&2; return 1; }
                awk -F'\t' -v name="$name" '$2 != name' "$REL/assets.tsv" >"$REL/assets.new"; mv "$REL/assets.new" "$REL/assets.tsv"
            fi
            printf '%s\t%s\n' "$(next_id)" "$name" >>"$REL/assets.tsv" ;;
        "release edit "*)
            [ -f "$REL/exists" ] || { not_found; return; }
            case $args in *--draft=false*) rm -f "$REL/draft" ;; esac
            case $args in *--notes-file*) f=${args##*--notes-file }; cp "${f%% *}" "$REL/notes" ;; esac ;;
        *) echo "stub gh: unexpected: $args" >&2; exit 99 ;;
    esac
}
# a jq filter that ends with "end" prints that line
answer() { serve || return; case $args in *'"end"'*) echo end ;; esac; }

server_error() { echo 'gh: Server Error (HTTP 500)' >&2; exit 1; }
lost() { echo 'unexpected end of JSON input' >&2; exit 1; }

case $args in "release "* | "api -X "*) class=change ;; *) class=read ;; esac
[ ! -f "$REL/down" ] || server_error
if [ -f "$REL/stuck" ] && grep -qxF -- "$args" "$REL/stuck"; then server_error; fi
mode=''
if [ -f "$REL/fault" ]; then
    read -r f_class f_n f_mode <"$REL/fault"
    if [ "$f_class" = match ]; then
        if grep -qE -- "$f_mode" <<<"$args"; then touch "$REL/fired"; server_error; fi
    elif [ "$f_class" = "$class" ]; then
        n=$(($(cat "$REL/count" 2>/dev/null || echo 0) + 1))
        echo "$n" >"$REL/count"
        if [ "$n" -eq "$f_n" ]; then mode=$f_mode; touch "$REL/fired"; fi
    fi
fi
# gh does not report success for a download that left nothing or half a file
case "$mode $args" in "empty run download "* | "cut run download "*) mode=err ;; esac
case $mode in
    '') answer ;;
    err) server_error ;;
    stuck) echo "$args" >"$REL/stuck"; server_error ;;
    down) touch "$REL/down"; server_error ;;
    lost) answer >/dev/null; lost ;;
    empty) exit 0 ;;
    cut)
        out=$(answer) || exit
        printf '%s\n' "${out%??}"
        # without an "end" line nothing but the exit status can tell
        case $args in *'"end"'*) exit 0 ;; *) lost ;; esac ;;
esac
EOF
chmod +x "$T/gh"

# fixtures: every artifact of ci.yml that the release knows, except the ones a case removes
mkfix() { # DIR
    local f=$1
    rm -rf "$f"; mkdir -p "$f/artifacts"
    printf '%s\tmain\tcompleted\tsuccess\tpush\t2026-12-23T04:05:06Z\n' "$SHA" >"$f/runinfo"
    echo ahead >"$f/order"
    printf '4244\n4242\n4240\n' >"$f/latest"
    touch "$f/reused.4244"
    printf '%s\n' "$SSS" >"$f/sss.ref"
    printf '# RetroArch v1.22.2 (github.com/libretro/RetroArch), the commit its tag names.\n# more.\n%s\n' "$RA" >"$f/retroarch.ref"
    a=$f/artifacts
    mkdir -p "$a/sss-macos" "$a/sss-linux-x86_64" "$a/sss-windows-x86_64" "$a/sss-apk" "$a/sss-ios-unsigned-ipa" \
        "$a/sss-switch-native" "$a/sss-vita-native" "$a/sss-switch/switch/sss/assets" "$a/sss-vita/data/sss" "$a/sss-wiiu/sd/wiiu/apps/sss"
    echo mac >"$a/sss-macos/sss-macos-arm64.zip"
    echo linux >"$a/sss-linux-x86_64/sss-linux-x86_64.tar.gz"
    echo win >"$a/sss-windows-x86_64/sss-windows-x86_64.zip"
    echo apk >"$a/sss-apk/sss.apk"
    echo ipa >"$a/sss-ios-unsigned-ipa/sss-unsigned.ipa"
    echo nro >"$a/sss-switch-native/sss.nro"
    echo vpk >"$a/sss-vita-native/sss.vpk"
    echo nro2 >"$a/sss-switch/switch/sss.nro"
    echo args >"$a/sss-switch/switch/sss/sss.args"
    echo data >"$a/sss-switch/switch/sss/assets/a.txt"
    echo vpk2 >"$a/sss-vita/sss.vpk"
    echo data >"$a/sss-vita/data/sss/b.txt"
    echo rpx >"$a/sss-wiiu/sd/wiiu/apps/sss/sss.rpx"
    echo fma >"$a/sss-wiiu/fma.txt"
}
FIX=$T/fix
mkfix "$FIX"
export FIX GH=$T/gh

newrel() { REL=$T/rel$1; rm -rf "$REL"; mkdir -p "$REL"; : >"$REL/calls.log"; export REL; }
run() { timeout 60 "$SCRIPT" "$@" </dev/null 2>&1; }

# refusals: each exits 1 with a message and calls nothing that changes a release
newrel 0
for args in "" "--latest --run-id 5" "--run-id x" "--bogus" "--repo nope --run-id 5" "--run-id 5 --work"; do
    # shellcheck disable=SC2086
    out=$(run $args); st=$?
    check "args '$args' exit" "$st" 1
    contains "args '$args'" "nightly-release:" "$out"
done
refuse() { # NAME RUNINFO-LINE EXPECTED-TEXT
    printf '%b\n' "$2" >"$FIX/runinfo"
    out=$(run --run-id 7 --work "$T/w-refuse"); st=$?
    check "$1 exit" "$st" 1
    contains "$1" "$3" "$out"
    check "$1 release calls" "$(grep -c -E '^(release|api -X)' "$REL/calls.log")" 0
}
refuse "pull_request run" "$SHA\tmain\tcompleted\tsuccess\tpull_request\t2026-12-23T04:05:06Z" "only push, schedule and workflow_dispatch"
refuse "other branch" "$SHA\tfeat/x\tcompleted\tsuccess\tpush\t2026-12-23T04:05:06Z" "not main"
refuse "failed run" "$SHA\tmain\tcompleted\tfailure\tpush\t2026-12-23T04:05:06Z" "not success"
refuse "running run" "$SHA\tmain\tin_progress\t\tpush\t2026-12-23T04:05:06Z" "not completed"
refuse "short commit" "abc123\tmain\tcompleted\tsuccess\tpush\t2026-12-23T04:05:06Z" "not 40 hex"
mkfix "$FIX"

# all artifacts, nothing published: names, zips, sums, notes
W=$T/w-all
out=$(run --run-id 7 --no-publish --work "$W"); st=$?
check "all: exit" "$st" 0
check "all: assets" "$(ls "$W/out" | tr '\n' ' ')" \
    "SHA256SUMS sss-android.apk sss-ios-unsigned.ipa sss-linux-x86_64.tar.gz sss-macos-arm64.zip sss-switch-native.nro sss-switch.tar.gz sss-vita-native.vpk sss-vita.tar.gz sss-wiiu.tar.gz sss-windows-x86_64.zip "
check "all: SHA256SUMS lines" "$(wc -l <"$W/out/SHA256SUMS" | tr -d ' ')" 10
check "all: SHA256SUMS verify" "$(cd "$W/out" && sha256sum -c SHA256SUMS 2>&1 | grep -c ': OK$')" 10
check "all: file asset content" "$(cat "$W/out/sss-android.apk")" apk
check "all: switch tree" "$(tar -tzf "$W/out/sss-switch.tar.gz" | tr '\n' ' ')" "./switch/sss.nro ./switch/sss/assets/a.txt ./switch/sss/sss.args "
check "all: vita tree" "$(tar -tzf "$W/out/sss-vita.tar.gz" | tr '\n' ' ')" "./data/sss/b.txt ./sss.vpk "
check "all: wiiu tree" "$(tar -tzf "$W/out/sss-wiiu.tar.gz" | tr '\n' ' ')" "./fma.txt ./sd/wiiu/apps/sss/sss.rpx "
lacks "all: no skip" "skip:" "$out"
notes=$(cat "$W/notes.md")
contains "notes" "[\`0123456789ab\`](https://github.com/theraccoonbear/QBooster/commit/$SHA)" "$notes"
contains "notes" "[\`ee7b60bdf340\`]" "$notes"
contains "notes" "Super-Spaceguy-Shooter/commit/$SSS" "$notes"
contains "notes" "Built: 2026-12-23 04:05:06 UTC, by [CI run 7](https://github.com/theraccoonbear/QBooster/actions/runs/7)" "$notes"
contains "notes" "RetroArch v1.22.2, commit [\`$RA\`]" "$notes"
contains "notes" "https://theraccoonbear.github.io/QBooster/" "$notes"
contains "notes" "THIRD_PARTY_NOTICES.md" "$notes"
contains "notes" "GPL-3.0" "$notes"
contains "notes" "Right-click" "$notes"
contains "notes" "**Windows**" "$notes"
contains "notes" "**Wii U, in RetroArch**" "$notes"
lacks "notes" "[[" "$notes"

# absent artifacts are skipped, with their lines of the notes
for gone in sss-windows-x86_64 sss-vita-native sss-wiiu sss-switch sss-vita sss-linux-x86_64 sss-switch-native sss-ios-unsigned-ipa; do rm -rf "${FIX:?}/artifacts/$gone"; done
W=$T/w-some
out=$(run --run-id 7 --no-publish --work "$W"); st=$?
check "some: exit" "$st" 0
check "some: assets" "$(ls "$W/out" | tr '\n' ' ')" "SHA256SUMS sss-android.apk sss-macos-arm64.zip "
check "some: SHA256SUMS" "$(cut -c 67- "$W/out/SHA256SUMS" | tr '\n' ' ')" "sss-macos-arm64.zip sss-android.apk "
contains "some: skip" "skip: sss-windows-x86_64" "$out"
contains "some: skip" "skip: sss-wiiu" "$out"
notes=$(cat "$W/notes.md")
contains "some notes" "**macOS (Apple silicon)**" "$notes"
contains "some notes" "**Android**" "$notes"
lacks "some notes" "**Windows**" "$notes"
lacks "some notes" "**PS Vita" "$notes"
lacks "some notes" "**iOS**" "$notes"

# an artifact that is not what the table expects: an error, and the release is untouched
mkfix "$FIX"
echo extra >"$FIX/artifacts/sss-apk/other.txt"
newrel 1
out=$(run --run-id 7 --work "$T/w-bad"); st=$?
check "two files: exit" "$st" 1
contains "two files" "sss-apk holds 2 files" "$out"
check "two files: release calls" "$(grep -c -E '^(release|api -X)' "$REL/calls.log")" 0

# no artifact at all: an error, and the release is untouched
rm -rf "$FIX/artifacts"; mkdir "$FIX/artifacts"
out=$(run --run-id 7 --work "$T/w-none"); st=$?
check "none: exit" "$st" 1
contains "none" "uploaded none of the artifacts" "$out"
check "none: release calls" "$(grep -c -E '^(release|api -X)' "$REL/calls.log")" 0
mkfix "$FIX"

# --require-newer: the release is from a later commit, so nothing is downloaded or published
newrel 2
touch "$REL/exists"
for order in behind diverged; do
    echo "$order" >"$FIX/order"
    out=$(run --run-id 7 --require-newer --work "$T/w-head"); st=$?
    check "superseded, $order: exit" "$st" 0
    contains "superseded, $order" "nothing to do" "$out"
    check "superseded, $order: downloads" "$(grep -c '^run download' "$REL/calls.log")" 0
done
echo ahead >"$FIX/order"
out=$(run --run-id 7 --require-newer --no-publish --work "$T/w-head"); st=$?
check "newer: exit" "$st" 0
check "newer: downloads" "$(grep -c '^run download' "$REL/calls.log")" 10

# a run that left out the tests has no downloads: the release stays as it is, also when some artifact is there
newrel 5
touch "$REL/exists" "$FIX/reused.8"
for event in push schedule; do
    printf '%s\tmain\tcompleted\tsuccess\t%s\t2026-12-23T04:05:06Z\n' "$SHA" "$event" >"$FIX/runinfo"
    out=$(run --run-id 8 --require-newer --work "$T/w-reused"); st=$?
    check "reused, $event: exit" "$st" 0
    contains "reused, $event" "left out the tests" "$out"
    check "reused, $event: downloads and release calls" "$(grep -c -E '^(run download|release|api -X)' "$REL/calls.log")" 0
done
out=$(run --run-id 7 --no-publish --work "$T/w-daily"); st=$?
check "daily: a complete daily run publishes" "$st" 0
mkfix "$FIX"

# a first release: a draft that gets every asset, then is published as a pre-release
newrel 3
out=$(run --latest --require-newer --work "$T/w-first"); st=$?
check "first: exit" "$st" 0
contains "first" "created release nightly at $SHA" "$out"
check "first: the latest run with the tests" "$(grep -c 'actions/runs/4242/artifacts' "$REL/calls.log")" 1
calls=$(cat "$REL/calls.log")
contains "first: draft" "release create nightly -R theraccoonbear/QBooster --draft --prerelease --target $SHA" "$calls"
check "first: uploads" "$(grep -c '^release upload' "$REL/calls.log")" 11
check "first: published after the uploads" "$(grep -n -E '^release (upload|edit)' "$REL/calls.log" | tail -n 1 | cut -d: -f2- | cut -c 1-12)" "release edit"
check "first: no longer a draft" "$([ -f "$REL/draft" ] && echo draft || echo published)" published
check "first: assets" "$(cut -f2 "$REL/assets.tsv" | sort | tr '\n' ' ')" \
    "SHA256SUMS sss-android.apk sss-ios-unsigned.ipa sss-linux-x86_64.tar.gz sss-macos-arm64.zip sss-switch-native.nro sss-switch.tar.gz sss-vita-native.vpk sss-vita.tar.gz sss-wiiu.tar.gz sss-windows-x86_64.zip "

# replacing a release: old assets swapped one by one, a platform no longer built removed, the tag last
newrel 4
printf '%s\n' 1 >"$REL/exists"
printf '1\tsss-macos-arm64.zip\n2\tsss-old-platform.zip\n3\tSHA256SUMS\n4\tstaging-sss-android.apk\n' >"$REL/assets.tsv"
printf '%s\n' "$OTHER" >"$REL/tag"
echo old-notes >"$REL/notes"
echo 100 >"$REL/nextid"
rm -rf "${FIX:?}/artifacts/sss-windows-x86_64"
out=$(run --run-id 7 --work "$T/w-update"); st=$?
check "update: exit" "$st" 0
contains "update" "updated release nightly to $SHA" "$out"
check "update: assets" "$(cut -f2 "$REL/assets.tsv" | sort | tr '\n' ' ')" \
    "SHA256SUMS sss-android.apk sss-ios-unsigned.ipa sss-linux-x86_64.tar.gz sss-macos-arm64.zip sss-switch-native.nro sss-switch.tar.gz sss-vita-native.vpk sss-vita.tar.gz sss-wiiu.tar.gz "
check "update: tag" "$(cat "$REL/tag")" "$SHA"
check "update: notes" "$(grep -c "Built: 2026-12-23" "$REL/notes")" 1
check "update: no draft" "$([ -f "$REL/draft" ] && echo draft || echo none)" none
# order: every staging upload, then the swaps (SHA256SUMS last of them), the removal of the old platform, then the tag, then the notes
order=$(grep -n -E '^(release upload|api -X (DELETE|PATCH))|^release edit' "$REL/calls.log" | cut -d: -f1 | tr '\n' ' ')
last_upload=$(grep -n '^release upload' "$REL/calls.log" | tail -n 1 | cut -d: -f1)
first_patch=$(grep -n 'PATCH repos/.*/releases/assets/' "$REL/calls.log" | head -n 1 | cut -d: -f1)
tag_line=$(grep -n 'git/refs/tags/nightly' "$REL/calls.log" | cut -d: -f1)
last_patch=$(grep -n 'PATCH repos/.*/releases/assets/' "$REL/calls.log" | tail -n 1 | cut -d: -f1)
edit_line=$(grep -n '^release edit' "$REL/calls.log" | cut -d: -f1)
[ "$last_upload" -lt "$first_patch" ] || { echo "nightly-release-test: update: an upload follows a swap ($order)"; fail=1; }
[ "$last_patch" -lt "$tag_line" ] || { echo "nightly-release-test: update: the tag moved before the swaps ($order)"; fail=1; }
[ "$tag_line" -lt "$edit_line" ] || { echo "nightly-release-test: update: the notes came before the tag ($order)"; fail=1; }
check "update: SHA256SUMS swapped last" "$(grep 'PATCH repos/.*/releases/assets/' "$REL/calls.log" | tail -n 1 | grep -c 'name=SHA256SUMS')" 1
check "update: stale asset removed" "$(grep -c 'sss-old-platform' "$REL/assets.tsv")" 0
check "update: leftover staging removed" "$(grep -c 'staging-' "$REL/assets.tsv")" 0

# bad answers, on a release of two platforms
rm -rf "${FIX:?}/artifacts"
mkfix "$FIX"
find "$FIX/artifacts" -mindepth 1 -maxdepth 1 ! -name sss-apk ! -name sss-macos -exec rm -rf {} +
echo identical >"$FIX/order"

# an old release with every kind of leftover; or none at all; or the draft of an interrupted first release
setup() { # update|first|draft|plain
    newrel 9
    case $1 in
        update) printf '%s\n' 1 >"$REL/exists"
            printf '1\tsss-macos-arm64.zip\n2\tsss-old-platform.zip\n3\tSHA256SUMS\n4\tstaging-sss-macos-arm64.zip\n5\told-sss-android.apk\n6\told-SHA256SUMS\n' >"$REL/assets.tsv" ;;
        plain) touch "$REL/exists"
            printf '1\tsss-macos-arm64.zip\n2\tsss-old-platform.zip\n3\tSHA256SUMS\n5\tsss-android.apk\n' >"$REL/assets.tsv" ;;
        draft) touch "$REL/exists" "$REL/draft"; printf '1\tsss-macos-arm64.zip\n2\tsss-old-platform.zip\n' >"$REL/assets.tsv" ;;
    esac
    [ "$1" = first ] || [ "$1" = draft ] || printf '%s\n' "$OTHER" >"$REL/tag"
}
complete() { # NAME
    check "$1: assets" "$(cut -f2 "$REL/assets.tsv" 2>/dev/null | sort | tr '\n' ' ')" "SHA256SUMS sss-android.apk sss-macos-arm64.zip "
    check "$1: old files left" "$(awk -F'\t' '$1 < 100' "$REL/assets.tsv" 2>/dev/null | wc -l | tr -d ' ')" 0
    # a first release has its tag from the target of the release
    [ ! -f "$REL/tag" ] || check "$1: tag" "$(cat "$REL/tag")" "$SHA"
    check "$1: notes" "$(grep -c "Built: 2026-12-23" "$REL/notes" 2>/dev/null)" 1
    check "$1: published once" "$([ -f "$REL/exists" ] && echo exists)$([ -f "$REL/draft" ] && echo draft)$([ -f "$REL/duplicate" ] && echo duplicate)" exists
}
go() { run --run-id 7 --require-newer --work "$T/w-fault"; }
repair() { # NAME
    rm -f "$REL/fault" "$REL/stuck" "$REL/down"
    out=$(go); st=$?
    check "$1, next run: exit" "$st" 0
    complete "$1, next run"
}

# every call in turn, until the run makes no further call of the class
sweep() { # RELEASE CLASS MODE
    local n=0 name
    while :; do
        n=$((n + 1))
        setup "$1"
        echo "$2 $n $3" >"$REL/fault"
        out=$(go); st=$?
        [ -f "$REL/fired" ] || break
        name="$1 release, $2 call $n, $3"
        case $3 in
            stuck | down)
                check "$name: exit" "$st" 1
                contains "$name" "failed 5 times" "$out"
                if [ "$1 $3" = "update stuck" ]; then
                    check "$name: names still there" "$(cut -f2 "$REL/assets.tsv" | grep -c -x -E 'SHA256SUMS|sss-macos-arm64.zip')" 2
                fi
                repair "$name" ;;
            *)
                check "$name: exit" "$st" 0
                complete "$name" ;;
        esac
        [ "$fail" -eq 0 ] || return
    done
    [ "$n" -gt 3 ] || { echo "nightly-release-test: sweep $*: only $((n - 1)) calls"; fail=1; }
}
for release in update first; do
    for mode in err lost stuck down; do sweep "$release" change "$mode"; done
done
for mode in err empty cut; do
    sweep update read "$mode"
done
for mode in lost stuck; do
    sweep draft change "$mode"
done

# a call that fails for good is named, and the next run finishes the release
stuck() { # NAME ARGUMENTS-ERE MESSAGE-ERE
    setup plain
    echo "match 0 $2" >"$REL/fault"
    out=$(go); st=$?
    check "stuck $1: exit" "$st" 1
    check "stuck $1: message" "$(grep -c -E "^nightly-release: $3 failed 5 times\$" <<<"$out")" 1
    for a in SHA256SUMS sss-android.apk sss-macos-arm64.zip; do
        check "stuck $1: $a still there" "$(cut -f2 "$REL/assets.tsv" | grep -c -x -F "$a")" 1
    done
    repair "stuck $1"
}
stuck "upload" 'upload .*staging-sss-android' 'upload staging-sss-android\.apk'
stuck "rename away" 'name=old-sss-macos' 'rename asset 1 \(sss-macos-arm64\.zip\) to old-sss-macos-arm64\.zip'
stuck "rename in" '/assets/1[0-9][0-9] -f name=sss-android' 'rename asset 1[0-9][0-9] \(staging-sss-android\.apk\) to sss-android\.apk'
stuck "delete old" 'DELETE .*/assets/1$' 'delete asset 1 \(old-sss-macos-arm64\.zip\)'
stuck "delete stale" 'DELETE .*/assets/2$' 'delete asset 2 \(sss-old-platform\.zip\)'
stuck "tag" 'git/refs/tags' 'move the tag nightly'
stuck "notes" '^release edit' 'edit the release notes'

# a failed read of the release is not "no release yet": nothing is created, and --require-newer does not pass it by
for newer in '' --require-newer; do
    setup plain
    echo behind >"$FIX/order"
    echo "match 0 releases/tags/nightly" >"$REL/fault"
    # shellcheck disable=SC2086
    out=$(run --run-id 7 $newer --work "$T/w-fault"); st=$?
    check "unread release $newer: exit" "$st" 1
    contains "unread release $newer" "read the release nightly failed 5 times" "$out"
    check "unread release $newer: release calls" "$(grep -c -E '^(release|api -X)' "$REL/calls.log")" 0
    if [ -n "$newer" ]; then check "unread release $newer: downloads" "$(grep -c '^run download' "$REL/calls.log")" 0; fi
done

[ "$fail" -eq 0 ] && echo "nightly-release-test: ok"
exit "$fail"
