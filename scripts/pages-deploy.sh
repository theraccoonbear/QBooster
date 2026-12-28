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
#                         "SHA256  PATH", sorted, of its files. Its run/files.json names the ide/files it needs:
#                         .files[].sha256
# A name that is there already is left alone, so a deploy of a version that is there adds nothing. A name
# that does not fit its content stops the deploy, and a preview removes nothing outside pr-N/: so it cannot
# change what main's page loads.
#
# An apps/ide/index.html names its version in <meta name="ide-version" content="VERSION">. With main's site
# goes, in the same commit, what nothing needs any more:
#   - versions that neither the root's index.html nor a preview's names. One that the root's named stays
#     two days longer, for pages that are open or cached; one that a preview named does not;
#   - ide/files that no version left needs;
#   - pr-N/ of pull requests that are not open. The list comes from gh (GH_TOKEN); without it they stay.
#
# The branch only ever gets commits on top: no history is rewritten, nothing is force-pushed. When another
# push came first, all is done again on top of that; and so it is when something on the branch could not be
# read. A run of main that ends after a newer one's deploy changes nothing, unless a person started it
# (GITHUB_EVENT_NAME is workflow_dispatch). Needs git, jq and perl.
set -uo pipefail
export LC_ALL=C

die() { echo "pages-deploy: $*" >&2; exit 1; }
usage() { echo "usage: scripts/pages-deploy.sh SITE [PR_NUMBER]" >&2; exit 2; }
[ $# -eq 1 ] || [ $# -eq 2 ] || usage
SITE=$1 PR=${2:-}
[ $# -eq 1 ] || [[ $PR =~ ^[1-9][0-9]*$ ]] || usage
[ -f "$SITE/index.html" ] && [ -n "$(find "$SITE/apps" -type f 2>/dev/null | head -n 1)" ] || die "$SITE is not a site (no index.html or nothing in apps/)"
# only main's site has its place at the root
[ -n "$PR" ] || [ "${GITHUB_REF:-refs/heads/main}" = refs/heads/main ] || die "no pull request's number, and $GITHUB_REF is not main"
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
! grep -qiE '^pr-|(^|/)\.git' "$T/paths" || die "$SITE has $(grep -m 1 -iE '^pr-|(^|/)\.git' "$T/paths")"
sed "s|^|$SITE/|" "$T/paths" | git hash-object -w --no-filters --stdin-paths >"$T/blobs" || die "cannot store the files"
paste -d ' ' "$T/blobs" "$T/paths" >"$T/all" || exit 1
grep ' ide/' "$T/all" >"$T/shared"
grep -v ' ide/' "$T/all" | awk -v to="${PR:+pr-$PR/}" '{ print "100644 " $1 "\t" to $2 }' >"$T/own" || exit 1

# The shared names must fit their content. A file is one gzip member and nothing else: gzip -d takes more
# than that, a browser's DecompressionStream does not
unpacked() { # FILE: the SHA-256 of its content; fails when it is not one whole member, or has more after it
    perl -MCompress::Raw::Zlib -MDigest::SHA -e '
        open my $f, "<:raw", $ARGV[0] or exit 1;
        my $z = Compress::Raw::Zlib::Inflate->new(-WindowBits => WANT_GZIP) or exit 1;
        my ($h, $end) = (Digest::SHA->new(256), 0);
        while (read $f, my $in, 1 << 20) {
            exit 1 if $end;
            my $status = $z->inflate($in, my $out);
            $h->add($out);
            $end = $status == Z_STREAM_END;
            exit 1 if !$end && $status != Z_OK && $status != Z_BUF_ERROR || $end && length $in;
        }
        exit 1 if !$end;
        print $h->hexdigest' "$1" 2>/dev/null
}
other=$(grep -v " ide/files/$HEX\.gz\$" "$T/shared" | grep -v -m 1 " ide/v/$HEX/." | cut -d ' ' -f 2)
[ -z "$other" ] || die "$other: not a name that ide/ can have"
for f in "$SITE"/ide/files/*; do
    [ -e "$f" ] || continue
    name=$(basename "$f" .gz)
    [ "$(unpacked "$f")" = "$name" ] || die "ide/files/$name.gz is not the file its name says"
done
for d in "$SITE"/ide/v/*; do
    [ -e "$d" ] || continue
    (cd "$d" && find . -type f | sed 's|^\./||' | LC_ALL=C sort | while IFS= read -r f; do printf '%s  %s\n' "$(sums <"$f" | cut -c 1-64)" "$f"; done) >"$T/list"
    [ "$(sums <"$T/list" | cut -c 1-64)" = "$(basename "$d")" ] || die "ide/v/$(basename "$d") is not the version its name says"
done

versions() { # stdin: blobs of apps/ide/index.html; adds the version that each names to $T/used
    local blob
    while IFS= read -r blob; do
        git cat-file blob "$blob" </dev/null >"$T/page" || return 1
        # not knowing the version, the deploy would remove it
        [ "$(grep -c '<meta name="ide-version"' "$T/page")" = 1 ] &&
            sed -n "s/.*<meta name=\"ide-version\" content=\"\($HEX\)\">.*/\1/p" "$T/page" | grep . >>"$T/used" ||
            die "an apps/ide/index.html (blob $blob) does not name one version"
    done
}
paths() { git ls-files -- "$@"; }
remove() { # stdin: paths to take off the index
    git update-index --force-remove --stdin
}

BRANCH=refs/heads/gh-pages BASE=refs/pages-deploy/base
prepare() { # the index, from the branch as it is now; sets parent
    parent=
    rm -f "$GIT_INDEX_FILE" "$T/trees"
    : >"$T/trees"
    git update-ref -d "$BASE" 2>/dev/null
    if git ls-remote --exit-code origin "$BRANCH" >/dev/null; then
        # every commit and directory, and of the files only those read below
        git fetch -q --no-tags --filter=blob:none origin "+$BRANCH:$BASE" || return 1
        parent=$(git rev-parse --verify "$BASE") || return 1
        git read-tree "$parent" || return 1
    else
        [ $? -eq 2 ] || return 1
    fi

    # a run that ended late does not put an older site back
    if [ -z "$PR" ] && [ -n "$parent" ] && [ -n "${GITHUB_SHA:-}" ] && [ "${GITHUB_EVENT_NAME:-}" != workflow_dispatch ]; then
        last=$(git log -1 --format=%s --extended-regexp --grep='^deploy: [0-9a-f]{40}$' "$parent" | cut -d ' ' -f 2) || return 1
        if [ -n "$last" ] && [ "$last" != "$GITHUB_SHA" ]; then
            order=$(gh api "repos/{owner}/{repo}/compare/$last...$GITHUB_SHA" --jq .status) || order=unknown
            case $order in
                behind) echo "pages-deploy: the site is that of $last, which is newer: nothing changes"; exit 0 ;;
                ahead | diverged) ;;
                *) echo "pages-deploy: cannot compare with $last, whose site it is now" >&2 ;;
            esac
        fi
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
    paths ide | sort >"$T/there" || return 1
    while read -r blob path; do
        grep -qxF "$path" "$T/there" || printf '100644 %s\t%s\n' "$blob" "$path"
    done <"$T/shared" >"$T/new"
    git update-index --add --index-info <"$T/new" || return 1
    paths ide | sort >"$T/there" || return 1

    # the versions in use: those an index.html names now, and those the root's named until KEEP ago
    : >"$T/used"
    git ls-files -s | awk -F '\t' -v pr="$PR" '$2 ~ (pr ? "^pr-" pr "/apps/ide/index[.]html$" : "^(pr-[0-9]+/)?apps/ide/index[.]html$") { split($1, f, " "); print f[2] }' >"$T/pages" || return 1
    if [ -z "$PR" ] && [ -n "$parent" ]; then
        # each commit that is young enough ended what its parent had; the new commit ends the parent's
        git log --first-parent --since="$(($(date +%s) - KEEP))" --format='%P' "$parent" >"$T/commits" || return 1
        echo "$parent" >>"$T/commits"
        while read -r c _; do
            [ -z "$c" ] || git ls-tree "$c" apps/ide/index.html >>"$T/trees" || return 1
        done <"$T/commits"
        awk '{ print $3 }' "$T/trees" >>"$T/pages" || return 1
    fi
    sort -u -o "$T/pages" "$T/pages" && versions <"$T/pages" && sort -u -o "$T/used" "$T/used" || return 1
    while IFS= read -r v; do
        [ -n "$(paths "ide/v/$v/run/files.json")" ] || die "a page names the version $v, which is not in ide/v or has no run/files.json"
        git cat-file blob ":ide/v/$v/run/files.json" >"$T/list" || return 1
        jq -r '.files[] | "ide/files/\(.sha256).gz"' "$T/list" | sort -u >"$T/needs" && [ -s "$T/needs" ] || die "ide/v/$v/run/files.json names no files"
        missing=$(comm -23 "$T/needs" "$T/there" | head -n 1)
        [ -z "$missing" ] || die "the version $v needs $missing, which is not there"
        cat "$T/needs"
        paths "ide/v/$v" || return 1
    done <"$T/used" >"$T/keep"
    [ -z "$PR" ] || return 0
    sort -u -o "$T/keep" "$T/keep" || return 1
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
