#!/usr/bin/env bash
# Tests of scripts/pages-deploy.sh (docs/adr/1767-*.md), run by make test. Everything happens in
# repositories made here, with a stand-in for gh; no network.
#
# usage: scripts/pages-deploy-test.sh
set -uo pipefail

ROOT=$(cd "$(dirname "$0")/.." && pwd -P)
if ! command -v jq >/dev/null; then
    echo "skip pages-deploy tests: jq is not installed"
    exit 0
fi
mkdir -p "$ROOT/build" || exit 2
T=$(mktemp -d "$ROOT/build/pages-deploy-test.XXXXXX") || exit 2
trap 'rm -rf "$T"' EXIT
export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1 LC_ALL=C
export GIT_AUTHOR_NAME=t GIT_AUTHOR_EMAIL=t@example.org GIT_COMMITTER_NAME=t GIT_COMMITTER_EMAIL=t@example.org
unset GITHUB_SHA GITHUB_REF GITHUB_EVENT_NAME GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE

fail=0
ok() { # NAME STATUS
    if [ "$2" -eq 0 ]; then echo "ok   $1"; else echo "FAIL $1"; tail -n 5 "$T/out" 2>/dev/null; fail=$((fail + 1)); fi
}
sums() { if command -v sha256sum >/dev/null 2>&1; then sha256sum; else shasum -a 256; fi; }
sha() { sums | cut -c 1-64; }

# gh: the open pull requests of $T/open and how two commits compare in $T/order, or a failure while there is
# no such file
mkdir "$T/bin" || exit 2
printf '#!/bin/sh\n[ "$1" != api ] || { echo "$2" >"%s/asked"; exec cat "%s/order"; }\nexec cat "%s/open"\n' "$T" "$T" "$T" >"$T/bin/gh" && chmod +x "$T/bin/gh" || exit 2
echo 7 >"$T/open"

git init -q --bare "$T/remote.git" && git -C "$T/remote.git" config uploadpack.allowFilter true || exit 2
git init -q "$T/work" && git -C "$T/work" commit -q --allow-empty -m start &&
    git -C "$T/work" remote add origin "file://$T/remote.git" || exit 2

deploy() { # ARGS...: 0 when it deployed or had nothing to do
    (cd "$T/work" && PATH=$T/bin:$PATH timeout 120 "$ROOT/scripts/pages-deploy.sh" "$@") </dev/null >"$T/out" 2>&1
}
R() { git -C "$T/remote.git" "$@"; }
head_() { R rev-parse -q --verify refs/heads/gh-pages; }
has() { R cat-file -e "gh-pages:$1" 2>/dev/null; }
no() { ! has "$1"; }
files() { R ls-tree -r --name-only gh-pages; }
pool() { R ls-tree --name-only gh-pages:ide/files | wc -l | tr -d ' '; }

put() { # SITE TEXT: TEXT as a file of SITE's ide/files; prints its hash
    local h
    h=$(printf '%s' "$2" | sha)
    mkdir -p "$1/ide/files" && printf '%s' "$2" | gzip -n >"$1/ide/files/$h.gz" && echo "$h"
}
site() { # DIR [MODULE FILE...]: a site; with MODULE the IDE too, a version that needs each FILE. Sets V
    local d=$1 v=$1/ide/new sep='' f
    rm -rf "$d" && mkdir -p "$d/apps/game" "$d/runtime" || exit 2
    echo gallery >"$d/index.html" && echo game >"$d/apps/game/index.html" && echo page >"$d/runtime/page.js" || exit 2
    V=
    [ $# -gt 1 ] || return 0
    mkdir -p "$v/jspi" "$v/run" "$d/apps/ide" && echo "$2" >"$v/jspi/ide.wasm" || exit 2
    shift 2
    {
        printf '{"files":{'
        for f in "$@"; do printf '%s"%s":{"sha256":"%s"}' "$sep" "$f" "$(put "$d" "$f")"; sep=,; done
        printf '}}\n'
    } >"$v/run/files.json"
    V=$(cd "$v" && printf '%s  jspi/ide.wasm\n%s  run/files.json\n' "$(sha <jspi/ide.wasm)" "$(sha <run/files.json)" | sha)
    mv "$v" "$d/ide/v/$V" 2>/dev/null || { mkdir -p "$d/ide/v" && mv "$v" "$d/ide/v/$V"; } || exit 2
    printf '<html>\n<meta name="ide-version" content="%s">\n</html>\n' "$V" >"$d/apps/ide/index.html"
}

site "$T/s0"
deploy "$T/s0" && has index.html && has apps/game/index.html && has .nojekyll && [ "$(R rev-list --count gh-pages)" = 1 ]
ok "a first deploy makes the branch" $?
at=$(head_)
deploy "$T/s0" && [ "$(head_)" = "$at" ]
ok "the same site again makes no commit" $?

site "$T/s1" one compiler kit1
V1=$V
deploy "$T/s1" && has "ide/v/$V1/run/files.json" && has "ide/v/$V1/jspi/ide.wasm" && [ "$(pool)" = 2 ] && [ "$(R rev-parse gh-pages^)" = "$at" ]
ok "a version and its files are at the root" $?
ide=$(R rev-parse gh-pages:ide)
deploy "$T/s1" 7 && has pr-7/apps/ide/index.html && no pr-7/ide && [ "$(R rev-parse gh-pages:ide)" = "$ide" ] && has apps/game/index.html
ok "a preview of the same version adds nothing to ide/" $?

# another gzip gives other bytes for the same content, here with a file name in the header
site "$T/s1b" one compiler kit1
f=$(printf compiler | sha)
printf compiler >"$T/compiler" && gzip -N -c "$T/compiler" >"$T/s1b/ide/files/$f.gz" && ! cmp -s "$T/s1/ide/files/$f.gz" "$T/s1b/ide/files/$f.gz" || exit 2
deploy "$T/s1b" 7 && [ "$(R rev-parse gh-pages:ide)" = "$ide" ]
ok "a file that is there is left alone, however it is compressed" $?

site "$T/s2" two compiler kit2
V2=$V
deploy "$T/s2" 7 && has "ide/v/$V2/run/files.json" && has "ide/v/$V1/run/files.json" && [ "$(pool)" = 3 ] &&
    R show gh-pages:apps/ide/index.html | grep -q "$V1" && R show gh-pages:pr-7/apps/ide/index.html | grep -q "$V2"
ok "a preview of another version shares the compiler and leaves main's page" $?
site "$T/s3" three compiler kit3
V3=$V
deploy "$T/s3" 7 && has "ide/v/$V3/run/files.json" && has "ide/v/$V2/run/files.json" && [ "$(R diff --name-only --diff-filter=D gh-pages^ gh-pages)" = "" ]
ok "a preview removes nothing in ide/" $?
echo x >"$T/s1/x.txt"
deploy "$T/s1" && no "ide/v/$V2" && no "ide/files/$(printf kit2 | sha).gz" && has "ide/v/$V3/run/files.json" && has "ide/files/$f.gz"
ok "main's deploy removes the version no page names, with the files only it needs" $?

deploy "$T/s2" && has "ide/v/$V1/jspi/ide.wasm" && has "ide/files/$(printf kit1 | sha).gz" && has "ide/v/$V2/run/files.json"
ok "the version main leaves stays" $?
site "$T/s4" four compiler kit4
V4=$V
deploy "$T/s4" && has "ide/v/$V1/run/files.json" && has "ide/v/$V2/run/files.json" && has "ide/v/$V4/run/files.json"
ok "and stays for the deploys after that" $?

age() { # HOURS: the same history, so much older
    local c old=
    for c in $(R rev-list --reverse gh-pages); do
        old=$(GIT_COMMITTER_DATE="$(($(R log -1 --format=%ct "$c") - $1 * 3600)) +0000" R commit-tree ${old:+-p "$old"} -m old "$c^{tree}") || exit 2
    done
    R update-ref refs/heads/gh-pages "$old" || exit 2
}
age 47
echo x >"$T/s4/x.txt"
deploy "$T/s4" && has "ide/v/$V1/run/files.json" && has "ide/v/$V2/run/files.json" && has "ide/files/$(printf kit1 | sha).gz"
ok "a version stays 47 hours after main has left it" $?
age 2
site "$T/s5" five compiler kit5
V5=$V
deploy "$T/s5" && no "ide/v/$V1" && no "ide/v/$V2" && has "ide/v/$V4/run/files.json" && has "ide/v/$V5/run/files.json" &&
    has "ide/v/$V3/run/files.json" && no "ide/files/$(printf kit1 | sha).gz" && has "ide/files/$f.gz"
ok "and goes after 49; the one main leaves now and a preview's stay" $?

# previews of closed pull requests
printf '7\n8\n' >"$T/open"
deploy "$T/s0" 8 && has pr-8/index.html && has pr-7/index.html
ok "a second preview" $?
mv "$T/open" "$T/closed"
echo again >"$T/s5/more.txt"
deploy "$T/s5" && has pr-7/index.html && has pr-8/index.html && has more.txt
ok "without a list of the open pull requests every preview stays" $?
echo 'error 502' >"$T/open"
echo again2 >"$T/s5/more.txt"
deploy "$T/s5" && has pr-7/index.html && has pr-8/index.html
ok "with something else than a list too" $?
echo 8 >"$T/open"
deploy "$T/s5" && no pr-7 && has pr-8/index.html && no "ide/v/$V3"
ok "a closed pull request's preview goes, and the version only it named" $?
echo 80 >"$T/open"
echo more >"$T/s0/more.txt"
deploy "$T/s0" 8 && has pr-8/more.txt && deploy "$T/s0" 9 && has pr-8/more.txt && has pr-9/more.txt
ok "a preview's deploy removes no preview, whatever the list says" $?
: >"$T/open"
deploy "$T/s5" && no pr-8 && no pr-9 && has apps/game/index.html
ok "no pull request is open" $?

# what a deploy replaces
echo 7 >"$T/open"
cp -r "$T/s5" "$T/s6" && mv "$T/s6/apps/game" "$T/s6/apps/other" && mv "$T/s6/runtime/page.js" "$T/s6/runtime/new.js" && rm "$T/s6/more.txt" || exit 2
deploy "$T/s6" 7 && deploy "$T/s6" && no apps/game && has apps/other/index.html && no runtime/page.js && has runtime/new.js && has more.txt
ok "apps/ and runtime/ are replaced as a whole, a file of the root stays" $?
rm -r "$T/s6/apps/other"
deploy "$T/s6" 7 && no pr-7/apps/other && has apps/other/index.html
ok "a preview is replaced as a whole and leaves the root" $?

# another push comes first, once
at=$(head_)
cat >"$T/work/.git/hooks/pre-push" <<EOF
#!/bin/sh
[ ! -e "$T/raced" ] || exit 0
: >"$T/raced"
unset GIT_INDEX_FILE GIT_DIR
c=\$(git -C "$T/remote.git" commit-tree -p gh-pages -m other gh-pages^{tree}) && git -C "$T/remote.git" update-ref refs/heads/gh-pages "\$c"
EOF
chmod +x "$T/work/.git/hooks/pre-push"
echo late >"$T/s6/late.txt"
deploy "$T/s6" && has late.txt && [ "$(R log --format=%s -1 gh-pages^)" = other ] && [ "$(R rev-parse gh-pages~2)" = "$at" ]
ok "a push that came first is kept" $?
rm "$T/work/.git/hooks/pre-push"

# git, with something before its COMMAND: once, or as long as $T/again is there
git=$(command -v git)
before() { # COMMAND SHELL-CODE
    rm -f "$T/did"
    printf '#!/bin/sh\nif [ "$1" = %s ] && { [ ! -e "%s/did" ] || [ -e "%s/again" ]; }; then : >"%s/did"\n%s\nfi\nexec "%s" "$@"\n' "$1" "$T" "$T" "$T" "$2" "$git" >"$T/bin/git" && chmod +x "$T/bin/git" || exit 2
}
# before the push has looked at the branch: a forced one would take the other's place
before push 'c=$(env -u GIT_INDEX_FILE "'"$git"'" -C "'"$T"'/remote.git" commit-tree -p gh-pages -m other2 "gh-pages^{tree}") && "'"$git"'" -C "'"$T"'/remote.git" update-ref refs/heads/gh-pages "$c"'
echo later >"$T/s6/later.txt"
at=$(head_)
deploy "$T/s6" && has later.txt && [ "$(R log --format=%s -1 gh-pages^)" = other2 ] && [ "$(R rev-parse gh-pages~2)" = "$at" ]
ok "nothing is forced over a push that came first" $?

# a file of the branch that cannot be read, in a checkout that does not have it yet
again() { # a new checkout
    rm -rf "$T/work" && git init -q "$T/work" && git -C "$T/work" commit -q --allow-empty -m start && git -C "$T/work" remote add origin "file://$T/remote.git" || exit 2
}
site "$T/s7" seven compiler kit7
V7=$V
rm -f "$T/bin/git"
deploy "$T/s7" 7 || exit 2
again
rm -f "$T/count"
touch "$T/again"
before cat-file 'echo x >>"'"$T"'/count"'
echo 0 >"$T/s6/later.txt"
deploy "$T/s6" || exit 2
reads=$(wc -l <"$T/count" | tr -d ' ')
# at least two pages and the files.json of the versions they name
[ "$reads" -ge 4 ]
ok "reads of the branch's files: $reads" $?
for n in $(seq "$reads"); do
    # the nth read fails
    again
    rm -f "$T/count"
    touch "$T/again"
    before cat-file 'echo x >>"'"$T"'/count"; [ "$(wc -l <"'"$T"'/count" | tr -d " ")" != '$n' ] || exit 128'
    echo "$n" >"$T/s6/later.txt"
    deploy "$T/s6" && grep -q "try 1: cannot read the branch" "$T/out" && has "ide/v/$V7/run/files.json" && has "ide/files/$(printf kit7 | sha).gz" &&
        has "ide/v/$V5/run/files.json" && [ "$(R show gh-pages:later.txt)" = "$n" ]
    ok "a file of the branch that cannot be read the first time (read $n of $reads)" $?
done
at=$(head_)
again
before cat-file 'exit 128'
echo never >"$T/s6/later.txt"
! deploy "$T/s6" && [ "$(head_)" = "$at" ]
ok "and that cannot be read at all: nothing changes" $?
rm -f "$T/again" "$T/bin/git"

# a run of an older commit that ends late
old=1111111111111111111111111111111111111111 new=2222222222222222222222222222222222222222
echo ahead >"$T/order"
echo new >"$T/s6/later.txt"
GITHUB_SHA=$new deploy "$T/s6" && [ "$(R show gh-pages:later.txt)" = new ] || exit 2
echo old >"$T/s6/later.txt"
echo behind >"$T/order"
at=$(head_)
GITHUB_SHA=$old deploy "$T/s6" && [ "$(head_)" = "$at" ] && grep -q "which is newer" "$T/out" && grep -q "compare/$new...$old\$" "$T/asked"
ok "an older commit's site does not take a newer one's place" $?
GITHUB_SHA=$old deploy "$T/s6" 7 && [ "$(R show gh-pages:pr-7/later.txt)" = old ]
ok "a preview is not compared" $?
GITHUB_SHA=$old GITHUB_EVENT_NAME=workflow_dispatch deploy "$T/s6" && [ "$(R show gh-pages:later.txt)" = old ]
ok "it does when a person started the run" $?
rm "$T/order"
echo new >"$T/s6/later.txt"
GITHUB_SHA=$new deploy "$T/s6" && [ "$(R show gh-pages:later.txt)" = new ]
ok "an order that cannot be had does not stop the deploy" $?

# refused, with the branch as it was
at=$(head_)
refuse() { # NAME WANTED-TEXT ARGS...
    local name=$1 want=$2
    shift 2
    ! deploy "$@" && grep -q -- "$want" "$T/out" && [ "$(head_)" = "$at" ]
    ok "refused: $name" $?
}
bad() { rm -rf "$T/bad" && cp -r "$T/s6" "$T/bad" || exit 2; }
bad; echo other | gzip >"$T/bad/ide/files/$f.gz"
refuse "a shared file with other content than its name says" "not the file its name says" "$T/bad" 7
for i in 1 2 3 4; do
    bad
    p=$T/bad/ide/files/$f.gz
    case $i in
        1) what="something after it" && printf JUNK >>"$p" ;;
        2) what="zeros after it" && head -c 16 /dev/zero >>"$p" ;;
        3) what="a second member" && printf '' | gzip -n >>"$p" ;;
        4) what="its end missing" && head -c $(($(wc -c <"$p") - 8)) "$p" >"$T/cut" && mv "$T/cut" "$p" ;;
    esac
    refuse "a shared file with $what" "not the file its name says" "$T/bad" 7
done
bad; echo other >"$T/bad/ide/v/$V5/jspi/ide.wasm"
refuse "a version with a changed file" "not the version its name says" "$T/bad" 7
bad; echo other >"$T/bad/ide/v/$V5/more.html"
refuse "a version with one file more" "not the version its name says" "$T/bad" 7
bad; echo x >"$T/bad/ide/qb64pe.bas"
refuse "another name in ide/" "not a name that ide/ can have" "$T/bad" 7
bad; echo x >"$T/bad/ide/files/$f"
refuse "a shared file that is not compressed" "not a name that ide/ can have" "$T/bad" 7
site "$T/bad" six compiler kit6; rm "$T/bad/ide/files/$(printf kit6 | sha).gz"
refuse "a version without one of its files" "which is not there" "$T/bad" 7
site "$T/bad" seven compiler; rm -r "$T/bad/ide/v"
refuse "a page whose version is missing" "which is not in ide/v" "$T/bad" 7
bad; sed 's/name="ide-version" \(content="[0-9a-f]*"\)/\1 name="ide-version"/' "$T/s6/apps/ide/index.html" >"$T/bad/apps/ide/index.html"
refuse "a page that names its version in another form" "does not name one version" "$T/bad"
refuse "such a preview" "does not name one version" "$T/bad" 7
bad; sed -n '2p' "$T/s2/apps/ide/index.html" >>"$T/bad/apps/ide/index.html"
refuse "a page that names two versions" "does not name one version" "$T/bad"
bad; rm -r "$T/bad/apps" && mkdir "$T/bad/apps"
refuse "a site with an empty apps/" "nothing in apps/" "$T/bad"
bad; mkdir -p "$T/bad/apps/x/.git" && echo x >"$T/bad/apps/x/.git/config"
refuse "a repository in the site" "has apps/x/.git/config" "$T/bad"
GITHUB_REF=refs/pull/7/merge refuse "the root from anything but main" "is not main" "$T/s6"
bad; mkdir "$T/bad/pr-9" && echo x >"$T/bad/pr-9/index.html"
refuse "a site with a preview in it" "has pr-9/index.html" "$T/bad"
bad; ln -s index.html "$T/bad/link.html"
refuse "a symbolic link" "neither a file nor a directory" "$T/bad"
bad; echo x >"$T/bad/a b.html"
refuse "a file name with a space" "other characters" "$T/bad"
refuse "a directory that is no site" "is not a site" "$T/bin"
refuse "a number that is none" "usage" "$T/s6" 7/x
# a checkout that never had the branch's files does not download them
git init -q "$T/new" && git -C "$T/new" commit -q --allow-empty -m start && git -C "$T/new" remote add origin "file://$T/remote.git" || exit 2
rm -rf "$T/work" && mv "$T/new" "$T/work" && rm "$T/s6/late.txt" && echo x >"$T/s6/x.txt" || exit 2
deploy "$T/s6" && has x.txt &&
    [ "$(git -C "$T/work" rev-list --objects --missing=print refs/pages-deploy/base | grep -c '^?')" -gt 10 ]
ok "the branch's files are not downloaded" $?

[ "$(R log --format=%P gh-pages | awk 'NF > 1' | wc -l | tr -d ' ')" = 0 ] && [ -z "$(cd "$T/work" && git status --porcelain)" ]
ok "one line of commits, and the checkout is as it was" $?

[ "$fail" -eq 0 ] || { echo "pages-deploy-test: $fail failed" >&2; exit 1; }
echo "pages-deploy-test: ok"
