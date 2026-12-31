#!/usr/bin/env bash
# The browser IDE as the site has it, in headless Chrome (docs/adr/1767-*.md). Called by scripts/web-site-test.sh.
#
# usage: scripts/web-ide-site-test.sh CHROME SITE OUT
#   SITE  the assembled site (scripts/web-site.sh); OUT  a directory that this script makes, for its files
#
# scripts/pages-deploy.sh puts the site and a second version of the IDE on a branch of a local repository, and the
# files of that branch are served with what GitHub Pages says about keeping them. Then:
#   - the site: what the page says, F5, the notices, no help file, an address that gives arguments
#   - a preview of the other version: that one only, from the root's ide/
#   - a page that was open when the site got the other version, and with it another compiler: still the old one
#     only, whose files are all there
#   - the next visit: the new one
#   - a saved program, which is there with another version too
#   - the phone's keyboard: a program typed, run, saved and opened again by touch alone (docs/adr/1779-*.md)
#   - each file of the page that does not come, in each way (scripts/web-load-test.mjs)
# Needs node, python3, git, jq and perl.
set -uo pipefail

ROOT=$(cd "$(dirname "$0")/.." && pwd -P)
die() { echo "web-ide-site-test: $*" >&2; exit 2; }
[ $# -eq 3 ] || die "usage: $0 CHROME SITE OUT"
CHROME=$1 SITE=$2 T=$3
rm -rf -- "$T" && mkdir -p "$T/bin" && T=$(cd "$T" && pwd -P) || exit 2
export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1
export GIT_AUTHOR_NAME=t GIT_AUTHOR_EMAIL=t@example.org GIT_COMMITTER_NAME=t GIT_COMMITTER_EMAIL=t@example.org
unset GITHUB_SHA GITHUB_REF GITHUB_EVENT_NAME GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE
cd "$ROOT" || exit 2

A=$(ls "$SITE/ide/v") || die "$SITE has no ide/v"
# the other version: one script differs, and one file of the compiler
o=$T/other/ide/files list=$T/other/ide/v/$A/run/files.json
cp -r "$SITE" "$T/other" && echo '// another version' >>"$T/other/ide/v/$A/web-ide/panel.mjs" && was=$(jq -r '.files["clang/clang.mjs"].sha256' "$list") &&
    gzip -dc "$o/$was.gz" >"$T/clang.mjs" && echo '// another compiler' >>"$T/clang.mjs" && now=$(sha256sum <"$T/clang.mjs" | cut -c 1-64) &&
    gzip -9n <"$T/clang.mjs" >"$o/$now.gz" && rm "$o/$was.gz" "$T/clang.mjs" &&
    jq --arg now "$now" --argjson packed "$(stat -c %s "$o/$now.gz")" '.id = $now | .files["clang/clang.mjs"] |= (.sha256 = $now | .url = "../../../files/" + $now + ".gz" | .packed = $packed | .size += 20)' "$list" >"$T/list" &&
    mv "$T/list" "$list" || exit 2
B=$(cd "$T/other/ide/v/$A" && find . -type f | sed 's|^\./||' | LC_ALL=C sort | xargs sha256sum | sha256sum | cut -c 1-64)
mv "$T/other/ide/v/$A" "$T/other/ide/v/$B" && sed -i "s/$A/$B/" "$T/other/apps/ide/index.html" "$T/other/apps.json" || exit 2

printf '#!/bin/sh\necho 7\n' >"$T/bin/gh" && chmod +x "$T/bin/gh" || exit 2
git init -q --bare "$T/remote.git" && git -C "$T/remote.git" config uploadpack.allowFilter true && git init -q "$T/work" &&
    git -C "$T/work" commit -q --allow-empty -m start && git -C "$T/work" remote add origin "file://$T/remote.git" || exit 2
cat >"$T/deploy" <<EOF
#!/usr/bin/env bash
# usage: deploy SITE [PR]: and the served files follow
cd "$T/work" && PATH="$T/bin:\$PATH" timeout 100 "$ROOT/scripts/pages-deploy.sh" "\$@" </dev/null >"$T/deploy.log" 2>&1 || { tail -n 5 "$T/deploy.log"; exit 1; }
git -C "$T/www" pull -q --ff-only </dev/null >>"$T/deploy.log" 2>&1 || { [ ! -e "$T/www" ] && git clone -q --branch gh-pages "file://$T/remote.git" "$T/www"; }
EOF
printf '#!/bin/sh\nexec "%s/deploy" "%s/other"\n' "$T" "$T" >"$T/update"
printf '#!/bin/sh\nexec "%s/deploy" "%s"\n' "$T" "$SITE" >"$T/back"
chmod +x "$T/deploy" "$T/update" "$T/back"
"$T/deploy" "$SITE" || die "cannot deploy the site"
"$T/deploy" "$T/other" 7 || die "cannot deploy a preview"

server=
trap 'kill $server 2>/dev/null; rm -rf "$T/other" "$T/work" "$T/remote.git" "$T/www"' EXIT
python3 scripts/web-serve.py --port 0 --max-age 600 "$T/www" >"$T/server.txt" 2>"$T/server.err" </dev/null &
server=$!
for _ in $(seq 100); do
    [ -s "$T/server.txt" ] && break
    sleep 0.1
done
base=$(head -n 1 "$T/server.txt")
case "$base" in http://127.0.0.1:*) ;; *) die "the server did not start: $(cat "$T/server.txt" "$T/server.err")" ;; esac

failed=0
check() { # NAME ARGS...
    echo "web-ide-site-test: $1"
    shift
    timeout 600 node scripts/web-ide-test.mjs --chrome "$CHROME" --site 1 "$@" </dev/null || failed=1
}
check "the site" --url "${base}apps/ide/" --version "$A" site link help
check "a preview of another version" --url "${base}pr-7/apps/ide/" --version "$B" site
check "a page that was open when the other version came" --url "${base}apps/ide/" --version "$A" --between "$T/update" site
check "the next visit" --url "${base}apps/ide/" --version "$B" site
check "a saved program and another version" --url "${base}apps/ide/" --update "$T/back" saved
check "a saved program in a preview" --url "${base}pr-7/apps/ide/" saved
check "a phone, in a preview" --url "${base}pr-7/apps/ide/" phone phonesaved
timeout 120 node scripts/web-test.mjs --chrome "$CHROME" --url "${base}pr-7/" --wasm jspi --check gallery </dev/null || failed=1
timeout 900 node scripts/web-load-test.mjs --chrome "$CHROME" --url "$base" --path apps/ide/ --name "the IDE" --want 14 </dev/null || failed=1
[ "$(ls "$T/www/ide/v" | wc -l)" = 2 ] || { echo "web-ide-site-test: FAIL the site does not have both versions"; failed=1; }
exit $failed
