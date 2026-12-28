#!/usr/bin/env bash
# Put the assembled site on the gh-pages branch (docs/adr/1066-*.md, docs/adr/1767-*.md), in one
# commit. Run by the pages job of .github/workflows/ci.yml in a checkout whose origin can be pushed to
# (contents: write). The checkout's files are not touched; its remote origin becomes a partial clone's.
#
# usage: scripts/pages-deploy.sh SITE              main's site, at the root of the branch
#        scripts/pages-deploy.sh SITE PR_NUMBER    a preview, in pr-N/
#
# SITE is scripts/web-site.sh's output. At the root its apps/ and runtime/ take the place of those there,
# its other files are added or replaced, and nothing else changes; a preview takes the place of the whole
# pr-N/. Its directory ide/ is not part of either: it holds what the site and every preview share, at the
# root of the branch, each thing once under a name made from its content:
#   ide/files/SHA256.gz   a file compressed with gzip, named by the SHA-256 of its unpacked content
#   ide/v/VERSION/...     a version of the browser IDE. VERSION is the SHA-256 of the lines
#                         "SHA256  PATH", sorted, of its files. Its files.json names the ide/files it needs:
#                         .files[].sha256
# A name that is there already is left alone, so a deploy of a version that is there adds nothing. A name
# that does not fit its content stops the deploy, and a preview removes nothing outside pr-N/: so it cannot
# change what main's page loads.
#
# An apps/ide/index.html names its version in <meta name="ide-version" content="VERSION">. With main's site
# goes, in the same commit, what nothing needs any more:
#   - versions that neither the root's index.html nor a preview's names. One that the root's named stays
#     two days longer, for pages that are open or cached;
#   - ide/files that no version left needs;
#   - pr-N/ of pull requests that are not open. The list comes from gh (GH_TOKEN); without it they stay.
#
# The branch only ever gets commits on top: no history is rewritten, nothing is force-pushed. When another
# push came first, all is done again on top of that. Needs git, jq and gzip.
set -uo pipefail
export LC_ALL=C

die() { echo "pages-deploy: $*" >&2; exit 1; }
usage() { echo "usage: scripts/pages-deploy.sh SITE [PR_NUMBER]" >&2; exit 2; }
[ $# -eq 1 ] || [ $# -eq 2 ] || usage
SITE=$1 PR=${2:-}
[ $# -eq 1 ] || [[ $PR =~ ^[1-9][0-9]*$ ]] || usage
[ -f "$SITE/index.html" ] && [ -d "$SITE/apps" ] || die "$SITE is not a site (no index.html or no apps/)"
SITE=$(cd "$SITE" && pwd -P) || exit 1
KEEP=$((2 * 24 * 3600)) # seconds a version stays after the root's index.html has left it
HEX='[0-9a-f]\{64\}'

T=$(mktemp -d) || exit 1
trap 'rm -rf "$T"' EXIT
export GIT_INDEX_FILE=$T/index
sums() { if command -v sha256sum >/dev/null 2>&1; then sha256sum; else shasum -a 256; fi; }

# What there is to add, as lines for git update-index --index-info; the blobs are written once
[ -z "$(cd "$SITE" && find . ! -type d ! -type f)" ] || die "$SITE has something that is neither a file nor a directory"
(cd "$SITE" && find . -type f | sed 's|^\./||' | LC_ALL=C sort) >"$T/paths" || exit 1
! grep -q '[^A-Za-z0-9._/@+-]' "$T/paths" || die "a file name with other characters than letters, digits and ._/@+-: $(grep -m 1 '[^A-Za-z0-9._/@+-]' "$T/paths")"
! grep -qE '^(pr-|\.git)' "$T/paths" || die "$SITE has $(grep -m 1 -E '^(pr-|\.git)' "$T/paths")"
sed "s|^|$SITE/|" "$T/paths" | git hash-object -w --no-filters --stdin-paths >"$T/blobs" || die "cannot store the files"
paste -d ' ' "$T/blobs" "$T/paths" >"$T/all" || exit 1
grep ' ide/' "$T/all" >"$T/shared"
grep -v ' ide/' "$T/all" | awk -v to="${PR:+pr-$PR/}" '{ print "100644 " $1 "\t" to $2 }' >"$T/own" || exit 1

# The shared names must fit their content
other=$(grep -v " ide/files/$HEX\.gz\$" "$T/shared" | grep -v -m 1 " ide/v/$HEX/." | cut -d ' ' -f 2)
[ -z "$other" ] || die "$other: not a name that ide/ can have"
for f in "$SITE"/ide/files/*; do
    [ -e "$f" ] || continue
    name=$(basename "$f" .gz)
    [ "$(gzip -dc "$f" 2>/dev/null | sums | cut -c 1-64)" = "$name" ] || die "ide/files/$name.gz is not the file its name says"
done
for d in "$SITE"/ide/v/*; do
    [ -e "$d" ] || continue
    (cd "$d" && find . -type f | sed 's|^\./||' | LC_ALL=C sort | while IFS= read -r f; do printf '%s  %s\n' "$(sums <"$f" | cut -c 1-64)" "$f"; done) >"$T/list"
    [ "$(sums <"$T/list" | cut -c 1-64)" = "$(basename "$d")" ] || die "ide/v/$(basename "$d") is not the version its name says"
done

named() { # stdin: an index.html; the version it names
    sed -n "s/.*<meta name=\"ide-version\" content=\"\($HEX\)\">.*/\1/p" | head -n 1
}
paths() { git ls-files -- "$@"; }
remove() { # stdin: paths to take off the index
    git update-index --force-remove --stdin
}

BRANCH=refs/heads/gh-pages BASE=refs/pages-deploy/base
prepare() { # the index, from the branch as it is now; sets parent
    parent=
    rm -f "$GIT_INDEX_FILE"
    git update-ref -d "$BASE" 2>/dev/null
    if git ls-remote --exit-code origin "$BRANCH" >/dev/null; then
        # every commit and directory, and of the files only those read below
        git fetch -q --no-tags --filter=blob:none origin "+$BRANCH:$BASE" || return 1
        parent=$(git rev-parse --verify "$BASE") || return 1
        git read-tree "$parent" || return 1
    else
        [ $? -eq 2 ] || return 1
    fi

    # the list is asked for after the fetch: a preview that is there belongs to a pull request opened before
    paths | sed -n 's|^pr-\([0-9]*\)/.*|\1|p' | sort -u >"$T/previews"
    if [ -n "$PR" ]; then
        :
    elif open=$(gh pr list --state open --limit 1000 --json number --jq '.[].number') && ! grep -qv '^[0-9]*$' <<<"$open"; then
        while IFS= read -r n; do
            grep -qx "$n" <<<"$open" || {
                echo "pages-deploy: #$n is not open: its preview goes"
                paths "pr-$n" | remove || return 1
            }
        done <"$T/previews"
    else
        echo "pages-deploy: no list of the open pull requests: every preview stays" >&2
    fi

    if [ -n "$PR" ]; then paths "pr-$PR" | remove; else paths apps runtime | remove; fi || return 1
    git update-index --add --index-info <"$T/own" || return 1
    [ -n "$(paths .nojekyll)" ] || printf '100644 %s\t.nojekyll\n' "$(git hash-object -w --stdin </dev/null)" | git update-index --add --index-info || return 1

    # the shared names that are not there yet
    paths ide | sort >"$T/there"
    while read -r blob path; do
        grep -qxF "$path" "$T/there" || printf '100644 %s\t%s\n' "$blob" "$path"
    done <"$T/shared" >"$T/new"
    git update-index --add --index-info <"$T/new" || return 1
    paths ide | sort >"$T/there"

    # the versions in use: those an index.html names now, and those the root's named until KEEP ago
    if [ -n "$PR" ]; then paths "pr-$PR/apps/ide/index.html"; else paths | grep -E '^(pr-[0-9]+/)?apps/ide/index\.html$'; fi | while IFS= read -r p; do
        git cat-file blob ":$p" | named
    done >"$T/used"
    if [ -z "$PR" ] && [ -n "$parent" ]; then
        # each commit that is young enough ended what its parent had; the new commit ends the parent's
        now=$(date +%s)
        {
            echo "$parent"
            git log --first-parent --since="$((now - KEEP))" --format='%P' "$parent" | cut -d ' ' -f 1
        } | sed '/^$/d' | while IFS= read -r c; do git ls-tree "$c" apps/ide/index.html; done | awk '{ print $3 }' | sort -u |
            while IFS= read -r blob; do git cat-file blob "$blob" | named; done >>"$T/used"
    fi
    sort -u -o "$T/used" "$T/used"
    while IFS= read -r v; do
        [ -n "$(paths "ide/v/$v/files.json")" ] || die "a page names the version $v, which is not in ide/v or has no files.json"
        git cat-file blob ":ide/v/$v/files.json" | jq -r '.files[] | "ide/files/\(.sha256).gz"' | sort -u >"$T/needs"
        [ -s "$T/needs" ] || die "ide/v/$v/files.json names no files"
        missing=$(comm -23 "$T/needs" "$T/there" | head -n 1)
        [ -z "$missing" ] || die "the version $v needs $missing, which is not there"
        cat "$T/needs"
        paths "ide/v/$v"
    done <"$T/used" >"$T/keep"
    [ -z "$PR" ] || return 0
    sort -u -o "$T/keep" "$T/keep"
    comm -23 "$T/there" "$T/keep" | remove
}

for try in 1 2 3 4 5; do
    # die in here ends the script, as prepare runs in no subshell
    prepare || { echo "pages-deploy: try $try: cannot read the branch" >&2; continue; }
    tree=$(git write-tree --missing-ok) || exit 1
    if [ -n "$parent" ] && [ "$tree" = "$(git rev-parse "$parent^{tree}")" ]; then
        echo "pages-deploy: nothing changes"
        exit 0
    fi
    commit=$(git -c user.name='github-actions[bot]' -c user.email='41898282+github-actions[bot]@users.noreply.github.com' \
        commit-tree ${parent:+-p "$parent"} -m "deploy: ${GITHUB_SHA:-$(git rev-parse HEAD)}${PR:+ to pr-$PR}" "$tree") || exit 1
    # no + and no --force: refused when the branch has moved on
    if git push -q origin "$commit:$BRANCH"; then
        echo "pages-deploy: $commit, ${PR:+pr-$PR/, }$(git ls-files | wc -l | tr -d ' ') files, $(paths ide | wc -l | tr -d ' ') of them shared"
        exit 0
    fi
    echo "pages-deploy: try $try: the push was refused" >&2
done
die "not deployed after 5 tries"
