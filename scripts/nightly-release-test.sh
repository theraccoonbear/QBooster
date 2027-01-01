#!/usr/bin/env bash
# Tests of scripts/nightly-release.sh with fixture artifacts and a stub gh that keeps a release
# in a directory: no network. Covers the refusals (a run that is not a green one on main), a run that
# left out the tests,
# asset naming, the archives of tree artifacts, SHA256SUMS, skipping absent artifacts, the release
# notes template, and the publish sequence (a first release; replacing an existing one so that
# no staging asset is left, an asset no build made any more is removed, and the tag moves last),
# and bad answers of GitHub: every call of a run answers badly once (the run still ends with a
# complete release); the script is killed after each change in turn, and chosen calls fail for
# good or hang (the run names the call, and the next run repairs the release). The groups of
# these cases run side by side, each in its own directory.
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
# $REL/fault makes calls answer badly: "CLASS every MODE" fails each call of a class once (change:
# what alters the release but release create, which is tried once; read: the rest), "kill N" kills
# the script after the Nth change, "match MODE ERE" picks the calls whose arguments match, and
# "behind N ERE" lets the next N asset lists after such a call answer as they did before it. That
# list is $REL/before (kept when a case has written it), and $REL/behind is how often it is still
# given. $REL/lookup is the list in which `upload --clobber` finds the names it deletes.
cat >"$T/gh" <<'EOF'
#!/usr/bin/env bash
# bash 3.2, as on macOS: no mapfile, and no set -u beside arrays that may be empty
args="$*"
echo "$args" >>"$REL/calls.log"
not_found() { echo '{"message":"Not Found","status":"404"}'; echo 'gh: Not Found (HTTP 404)' >&2; return 1; }
load() { local l; assets=(); while IFS= read -r l; do assets+=("$l"); done <"$REL/assets.tsv"; }
store() { : >"$REL/assets.tsv"; [ ${#assets[@]} -eq 0 ] || printf '%s\n' "${assets[@]}" >"$REL/assets.tsv"; }
find_id() { for i in "${!assets[@]}"; do [ "${assets[i]%%$'\t'*}" != "$1" ] || return 0; done; return 1; }
find_name() { for i in "${!assets[@]}"; do [ "${assets[i]#*$'\t'}" != "$1" ] || return 0; done; return 1; }
cat_file() { local l; while IFS= read -r l || [ -n "$l" ]; do printf '%s\n' "$l"; done <"$1"; }

serve() {
    case $args in
        "api repos/"*"/actions/workflows/ci.yml/runs?"*) cat_file "$FIX/latest" ;;
        "api --paginate repos/"*"/actions/runs/"*"/artifacts"*) for f in "$FIX/artifacts"/*; do [ ! -e "$f" ] || echo "${f##*/}"; done ;;
        "api --paginate repos/"*"/actions/runs/"*"/jobs?"*)
            id=${args#*/actions/runs/}; id=${id%%/*}
            if [ -f "$FIX/reused.$id" ]; then echo skipped; else echo success; fi ;;
        "api repos/"*"/compare/nightly..."*) cat_file "$FIX/order" ;;
        "api repos/"*"/actions/runs/"*) cat_file "$FIX/runinfo" ;;
        "api repos/"*"/contents/sss.ref?"*) cat_file "$FIX/sss.ref" ;;
        "api repos/"*"/contents/tools/switch/retroarch.ref?"*) cat_file "$FIX/retroarch.ref" ;;
        "api repos/"*"/releases/tags/nightly"*)
            [ -f "$REL/exists" ] && [ ! -f "$REL/draft" ] || { not_found; return; }
            echo 1 ;;
        "api repos/"*"/releases/1 "*)
            [ -f "$REL/exists" ] || { not_found; return; }
            n=0; [ ! -f "$REL/behind" ] || read -r n <"$REL/behind"
            if [ "$n" -gt 0 ]; then echo $((n - 1)) >"$REL/behind"; cat_file "$REL/before"; else cat_file "$REL/assets.tsv"; fi ;;
        "api repos/"*"/releases/assets/"*)
            id=${args#*/releases/assets/}; load; find_id "${id%% *}" || { not_found; return; }
            echo "${assets[i]#*$'\t'}" ;;
        "api --paginate repos/"*"/releases?per_page="*)
            if [ -f "$REL/draft" ]; then printf '1\ttrue\n'; elif [ -f "$REL/exists" ]; then printf '1\tfalse\n'; fi ;;
        "api -X DELETE repos/"*"/releases/assets/"*)
            load; find_id "${args##*/}" || { not_found; return; }
            unset 'assets[i]'; store ;;
        "api -X PATCH repos/"*"/releases/assets/"*" -f name="*)
            id=${args%% -f *}; id=${id##*/}; name=${args##*-f name=}
            load
            if find_name "$name" && [ "${assets[i]%%$'\t'*}" != "$id" ]; then
                echo 'gh: Validation Failed: already_exists (HTTP 422)' >&2; return 1
            fi
            find_id "$id" || { not_found; return; }
            assets[i]=$id$'\t'$name; store ;;
        "api -X PATCH repos/"*"/git/refs/tags/nightly -f sha="*) v=${args##*-f sha=}; echo "${v%% *}" >"$REL/tag" ;;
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
            [ ! -f "$REL/exists" ] || : >"$REL/duplicate"
            : >"$REL/exists"; : >>"$REL/assets.tsv"
            case $args in *--draft*) : >"$REL/draft" ;; esac
            f=${args##*--notes-file }; cp "${f%% *}" "$REL/notes" ;;
        "release upload "*)
            [ -f "$REL/exists" ] || { not_found; return; }
            set -- $args
            name=${6##*/}
            load
            if [ -f "$REL/lookup" ]; then
                while IFS=$'\t' read -r id old; do
                    if [ "$old" = "$name" ] && find_id "$id"; then unset 'assets[i]'; fi
                done <"$REL/lookup"
            fi
            if find_name "$name"; then
                [ "${7:-}" = --clobber ] || { echo 'gh: already_exists (HTTP 422)' >&2; return 1; }
                unset 'assets[i]'
            fi
            n=100; [ ! -f "$REL/nextid" ] || read -r n <"$REL/nextid"
            echo $((n + 1)) >"$REL/nextid"
            assets+=("$((n + 1))"$'\t'"$name"); store ;;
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

case $args in "release create "*) class=create ;; "release "* | "api -X "*) class=change ;; *) class=read ;; esac
mode=''
if [ -f "$REL/fault" ]; then
    read -r f_kind f_n f_arg <"$REL/fault"
    if [ "$f_kind" = behind ]; then
        if [[ $args =~ $f_arg ]]; then
            [ -f "$REL/before" ] || cp "$REL/assets.tsv" "$REL/before"
            echo "$f_n" >"$REL/behind"
        fi
    elif [ "$f_kind" = match ]; then
        if [[ $args =~ $f_arg ]]; then mode=$f_n; fi
    elif [ "$f_kind" = kill ]; then
        if [ "$class" != read ]; then
            n=0; [ ! -f "$REL/count" ] || read -r n <"$REL/count"
            echo $((n + 1)) >"$REL/count"
            [ $((n + 1)) -ne "$f_n" ] || mode=kill
        fi
    elif [ "$f_kind" = "$class" ]; then
        last=''; [ ! -f "$REL/last" ] || read -r last <"$REL/last"
        if [ "$last" = "$args" ]; then rm -f "$REL/last"; else echo "$args" >"$REL/last"; mode=$f_arg; echo >>"$REL/fired"; fi
    fi
fi
# gh does not report success for a download that left nothing or half a file
case "$mode $args" in "empty run download "* | "cut run download "*) mode=err ;; esac
case $mode in
    '') answer ;;
    err) server_error ;;
    404) not_found ;;
    hang) sleep 3 && answer ;;
    kill)
        answer >/dev/null; : >"$REL/fired"; kill -9 "$SCRIPT_PID"
        # a signal delivered late must not leave the script a failed call to act on
        for ((i = 0; i < 500; i++)); do kill -0 "$SCRIPT_PID" 2>/dev/null || break; sleep 0.01; done
        exit 1 ;;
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
run() { timeout 60 "$BASH" -c 'export SCRIPT_PID=$$; exec "$0" "$@"' "$SCRIPT" "$@" </dev/null 2>&1; }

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
[ "$(grep -n 'DELETE repos/.*/releases/assets/4$' "$REL/calls.log" | cut -d: -f1)" -lt "$(grep -n '^release upload' "$REL/calls.log" | head -n 1 | cut -d: -f1)" ] \
    || { echo "nightly-release-test: update: the leftover staging asset was not removed before the uploads"; fail=1; }
check "update: stale asset removed" "$(grep -c 'sss-old-platform' "$REL/assets.tsv")" 0
check "update: leftover staging removed" "$(grep -c 'staging-' "$REL/assets.tsv")" 0

# bad answers, on a release of two platforms
rm -rf "${FIX:?}/artifacts"
mkfix "$FIX"
rm -rf "${FIX:?}"/artifacts/sss-{linux-x86_64,windows-x86_64,ios-unsigned-ipa,switch-native,vita-native,switch,vita,wiiu}
echo identical >"$FIX/order"

# an old release with every kind of leftover; a clean one; none at all; or a draft only
setup() { # update|plain|first|draft
    newrel 9
    case $1 in
        update) : >"$REL/exists"
            printf '1\tsss-macos-arm64.zip\n2\tsss-old-platform.zip\n3\tSHA256SUMS\n4\tstaging-sss-macos-arm64.zip\n5\told-sss-android.apk\n6\told-SHA256SUMS\n' >"$REL/assets.tsv" ;;
        plain) : >"$REL/exists"
            printf '1\tsss-macos-arm64.zip\n2\tsss-old-platform.zip\n3\tSHA256SUMS\n5\tsss-android.apk\n' >"$REL/assets.tsv" ;;
        draft) : >"$REL/exists"; : >"$REL/draft"; printf '1\tsss-macos-arm64.zip\n' >"$REL/assets.tsv" ;;
    esac
    case $1 in update | plain) echo "$OTHER" >"$REL/tag" ;; esac
}
names() { cut -f2 "$REL/assets.tsv" 2>/dev/null | sort | tr '\n' ' '; }
changes() { grep -c -E '^(release|api -X)' "$REL/calls.log"; }
has() { check "$1: asset $2 is $3" "$(grep -c -x -F "$2"$'\t'"$3" "$REL/assets.tsv")" 1; }
complete() { # NAME
    check "$1: assets" "$(names)" "SHA256SUMS sss-android.apk sss-macos-arm64.zip "
    check "$1: old files left" "$(grep -c -E $'^[0-9]{1,2}\t' "$REL/assets.tsv")" 0
    # a first release has its tag from the target of the release
    [ ! -f "$REL/tag" ] || check "$1: tag" "$(cat "$REL/tag")" "$SHA"
    check "$1: notes" "$(grep -c "Built: 2026-12-23" "$REL/notes" 2>/dev/null)" 1
    check "$1: published once" "$([ -f "$REL/exists" ] && echo exists)$([ -f "$REL/draft" ] && echo draft)$([ -f "$REL/duplicate" ] && echo duplicate)" exists
}
go() { run --run-id 7 --require-newer --work "$T/w-fault"; }
# a draft that is left stops the next run until a person has dealt with it
draft_left() { # NAME
    local before
    before=$(changes)
    out=$(go); st=$?
    check "$1, draft: exit" "$st" 1
    contains "$1, draft" "a draft release tagged nightly exists (id 1)" "$out"
    contains "$1, draft" "publish or delete it at https://github.com/theraccoonbear/QBooster/releases" "$out"
    check "$1, draft: changes" "$(changes)" "$before"
    newrel 9
}
repaired=''
repair() { # NAME
    local key
    rm -f "$REL/fault"
    key=$(cat "$REL/assets.tsv" "$REL/tag" 2>/dev/null; cd "$REL" && ls -d exists draft 2>/dev/null)
    case $repaired in *"<$key>"*) return ;; esac
    repaired="$repaired<$key>"
    [ ! -f "$REL/draft" ] || draft_left "$1"
    out=$(go); st=$?
    check "$1, next run: exit" "$st" 0
    complete "$1, next run"
}

# every call of a class fails once, in one run
every() { # RELEASE CLASS MODE MIN [ARGS...]
    local name="$1 release, every $2, $3"
    setup "$1"; echo "$2 every $3" >"$REL/fault"
    if [ $# -gt 4 ]; then out=$(run "${@:5}" --work "$T/w-fault"); else out=$(go); fi
    st=$?
    check "$name: exit" "$st" 0
    complete "$name"
    [ "$1" != update ] || [ "$(grep -n -m 1 "DELETE .*/releases/assets/4\$" "$REL/calls.log" | cut -d: -f1)" -lt "$(grep -n -m 1 "^release upload" "$REL/calls.log" | cut -d: -f1)" ] \
        || { echo "nightly-release-test: $name: the leftover staging asset was not removed before the uploads"; fail=1; }
    [ "$(wc -l <"$REL/fired")" -ge "$4" ] || { echo "nightly-release-test: $name: too few calls"; fail=1; }
}
every_all() {
    every update change err 15
    every update change lost 15
    every first change err 4
    every first change lost 4
    every update read err 12
    every update read empty 12
    every update read cut 12
    every first read err 10 --latest
}

# the script is killed after its Nth change, for every Nth
kill_sweep() { # RELEASE FIRST STEP
    local n=$2
    while :; do
        setup "$1"
        echo "kill $n" >"$REL/fault"
        out=$(go); st=$?
        [ -f "$REL/fired" ] || break
        check "$1 release, killed after change $n: exit" "$st" 137
        repair "$1 release, killed after change $n"
        [ "$fail" -eq 0 ] || return
        n=$((n + $3))
    done
    [ "$n" -gt 4 ] || { echo "nightly-release-test: kill sweep $*: only up to $n"; fail=1; }
}

# a call that fails for good is named, with what to do
failing() { # NAME RELEASE ARGUMENTS-ERE MESSAGE-ERE
    setup "$2"
    echo "match err $3" >"$REL/fault"
    out=$(go); st=$?
    check "stuck $1: exit" "$st" 1
    check "stuck $1: message" "$(grep -c -E "^nightly-release: $4" <<<"$out")" 1
}
again='failed 5 times: run the failed job again \(only a run that publishes repairs the release\)$'
stuck() { # NAME ARGUMENTS-ERE MESSAGE-ERE
    failing "$1" plain "$2" "$3 $again"
    for a in SHA256SUMS sss-android.apk sss-macos-arm64.zip; do
        check "stuck $1: $a still there" "$(cut -f2 "$REL/assets.tsv" | grep -c -x -F "$a")" 1
    done
    repair "stuck $1"
}
stuck_all() {
    stuck "upload" 'upload .*staging-[0-9]+-sss-android' 'upload staging-[0-9]+-sss-android\.apk'
    stuck "rename away" 'name=old-sss-macos' 'rename asset 1 \(sss-macos-arm64\.zip\) to old-sss-macos-arm64\.zip'
    stuck "rename in" '/assets/1[0-9][0-9] -f name=sss-android' 'rename asset 1[0-9][0-9] \(staging-[0-9]+-sss-android\.apk\) to sss-android\.apk'
    stuck "delete old" 'DELETE .*/assets/1$' 'delete asset 1 \(old-sss-macos-arm64\.zip\)'
    stuck "delete stale" 'DELETE .*/assets/2$' 'delete asset 2 \(sss-old-platform\.zip\)'
    stuck "tag" 'git/refs/tags' 'move the tag nightly'
    stuck "notes" '^release edit' 'edit the release notes'

    # the new file cannot get the name and the old one cannot get it back: the old file is kept
    failing "both renames" plain '-f name=sss-android\.apk$' "rename asset 5 \(old-sss-android\.apk\) to sss-android\.apk $again"
    has "stuck both renames" 5 old-sss-android.apk
    repair "stuck both renames"

    # an old- file whose name is missing gets it back before anything is uploaded
    failing "first upload" update 'upload ' "upload staging-[0-9]+-sss-macos-arm64\.zip $again"
    has "stuck first upload" 5 sss-android.apk
    repair "stuck first upload"

}
stuck_first() {
    failing "create" first '^release create' 'create the release nightly failed and is not repeated: delete a draft tagged nightly'
    check "stuck create: calls" "$(changes)" 1
    repair "stuck create"
    setup first; echo "match lost ^release create" >"$REL/fault"
    out=$(go); st=$?
    check "lost create: exit" "$st" 1
    check "lost create: calls" "$(changes)" 1
    rm -f "$REL/fault"; draft_left "lost create"
    failing "first release upload" first '^release upload .*sss-android' "upload sss-android\.apk $again"
    repair "stuck first release upload"
    failing "first release publish" first '^release edit' "publish the release nightly $again"
    repair "stuck first release publish"
    setup draft; draft_left "a draft of someone else"

    # the tag lookup says 404 while the list shows the published release: that one is updated
    setup plain; echo "match 404 releases/tags/" >"$REL/fault"
    out=$(go); st=$?
    check "404 with a listed release: exit" "$st" 0
    complete "404 with a listed release"
    check "404 with a listed release: no second one" "$(grep -c '^release create' "$REL/calls.log")" 0

    # a failed read of the release is not "no release yet": nothing is created, and --require-newer does not pass it by
    echo behind >"$FIX/order"
    for spec in 'err ' 'err --require-newer' 'cut '; do
        read -r mode newer <<<"$spec"
        setup plain
        echo "match $mode releases/tags/nightly" >"$REL/fault"
        # shellcheck disable=SC2086
        out=$(run --run-id 7 $newer --work "$T/w-fault"); st=$?
        check "unread release $spec: exit" "$st" 1
        contains "unread release $spec" "read the release nightly failed 5 times" "$out"
        check "unread release $spec: release calls" "$(changes)" 0
        if [ -n "$newer" ]; then check "unread release $spec: downloads" "$(grep -c '^run download' "$REL/calls.log")" 0; fi
    done
    echo identical >"$FIX/order"
}

other_all() {
    # lists that are behind: once costs nothing, above all no new asset after the last swap
    local call
    for call in 'name=SHA256SUMS' '^release upload .*staging-[0-9]+-SHA256SUMS'; do
        setup plain; echo "behind 1 $call" >"$REL/fault"
        out=$(go); st=$?
        check "list behind once after $call: exit" "$st" 0
        check "list behind once after $call: given" "$(cat "$REL/behind")" 0
        complete "list behind once after $call"
    done
    setup plain; echo "behind 9 name=SHA256SUMS" >"$REL/fault"
    out=$(go); st=$?
    check "list stays behind the swaps: exit" "$st" 1
    contains "list stays behind the swaps" "asset SHA256SUMS is missing after the update" "$out"
    contains "list stays behind the swaps" "check the assets of nightly failed 5 times" "$out"
    check "list stays behind the swaps: assets" "$(names)" "SHA256SUMS sss-android.apk sss-macos-arm64.zip "
    setup plain; echo "behind 9 ^release upload .*staging-[0-9]+-SHA256SUMS" >"$REL/fault"
    out=$(go); st=$?
    check "list stays behind the uploads: exit" "$st" 1
    contains "list stays behind the uploads" "list the uploads to nightly failed 5 times" "$out"

    # the first list still shows a live asset under its staging- name, and the uploads fail
    setup plain
    printf '5\tstaging-sss-android.apk\n' >"$REL/before"; echo 1 >"$REL/behind"
    echo "match err ^release upload" >"$REL/fault"
    out=$(go); st=$?
    check "live asset listed as staging: exit" "$st" 1
    has "live asset listed as staging" 5 sss-android.apk
    # the lookup of --clobber is behind and shows a live asset under an earlier staging name
    setup plain
    printf '5\tstaging-sss-android.apk\n' >"$REL/lookup"
    echo "match err ^release upload .*SHA256SUMS" >"$REL/fault"
    out=$(go); st=$?
    check "live asset in the upload's lookup: exit" "$st" 1
    has "live asset in the upload's lookup" 5 sss-android.apk
    # the list after the uploads still shows the leftovers of an earlier run instead
    setup plain
    printf '7\tstaging-sss-macos-arm64.zip\n8\tstaging-sss-android.apk\n9\tstaging-SHA256SUMS\n' >>"$REL/assets.tsv"
    cp "$REL/assets.tsv" "$REL/before"
    echo "behind 1 ^release upload .*SHA256SUMS" >"$REL/fault"
    out=$(go); st=$?
    check "leftovers listed after the uploads: exit" "$st" 0
    check "leftovers listed after the uploads: given" "$(cat "$REL/behind")" 0
    complete "leftovers listed after the uploads"
    # a leftover that is gone already, and one that cannot be read
    setup plain
    { cat "$REL/assets.tsv"; printf '9\tstaging-sss-gone\n'; } >"$REL/before"; echo 1 >"$REL/behind"
    out=$(go); st=$?
    check "listed leftover that is gone: exit" "$st" 0
    complete "listed leftover that is gone"
    setup update; echo "match err releases/assets/4 --jq" >"$REL/fault"
    out=$(go); st=$?
    check "unread leftover: exit" "$st" 1
    has "unread leftover" 4 staging-sss-macos-arm64.zip

    # the pause grows with the attempt
    mkdir -p "$T/bin"
    printf '#!/bin/sh\necho "$1" >>"$REL/pauses"\n' >"$T/bin/sleep"
    chmod +x "$T/bin/sleep"
    setup plain; echo "match err git/refs/tags" >"$REL/fault"
    out=$(PATH=$T/bin:$PATH NIGHTLY_PAUSE=3 go)
    check "pauses" "$(tr '\n' ' ' <"$REL/pauses")" "3 6 9 12 "

    # a rename whose answer is lost every time is seen in the list
    setup plain; echo "match lost name=old-sss-macos" >"$REL/fault"
    out=$(go); st=$?
    check "rename, answer always lost: exit" "$st" 0
    complete "rename, answer always lost"

    # a call that hangs is cut off
    setup plain; echo "match hang actions/runs/7 --jq" >"$REL/fault"
    out=$(NIGHTLY_CALL_TIMEOUT=0.3 run --run-id 7 --no-publish --work "$T/w-fault"); st=$?
    check "hang: exit" "$st" 1
    contains "hang" "read run 7 failed 5 times" "$out"
}

# the groups side by side, each with a release and a directory of its own
group() { # NAME COMMAND...
    (
        T=$T/$1
        mkdir "$T" && cp -r "$FIX" "$T/fix" || exit 1
        export FIX=$T/fix
        shift
        trap - EXIT
        "$@"
        exit "$fail"
    ) &
    pids+=($!)
}
firsts() { every_all; stuck_first; }
kills_a() { kill_sweep update 1 3; kill_sweep first 1 1; }
kills_b() { kill_sweep update 2 3; kill_sweep update 3 3; }
others() { stuck_all; other_all; }
pids=()
group every firsts
group kills-a kills_a
group kills-b kills_b
group others others
for p in "${pids[@]}"; do wait "$p" || fail=1; done

[ "$fail" -eq 0 ] && echo "nightly-release-test: ok"
exit "$fail"
