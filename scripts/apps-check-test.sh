#!/usr/bin/env bash
# Tests of the apps manifest and the site assembly: scripts/apps-check.sh,
# scripts/web-site.sh and scripts/web-runtime-link.sh, on fixtures, plus the
# repository's own manifest (docs/adr/1550-*.md). No network, no build.
set -uo pipefail

ROOT=$(cd "$(dirname "$0")/.." && pwd -P)
if ! command -v jq >/dev/null; then
    echo "skip apps-check tests: jq is not installed"
    exit 0
fi
mkdir -p "$ROOT/build" || exit 2
T=$(mktemp -d "$ROOT/build/apps-check-test.XXXXXX") || exit 2
trap 'rm -rf "$T"' EXIT
fail=0
check() { # NAME WANTED-STATUS COMMAND ARGS...
    local name=$1 want=$2 got=0
    shift 2
    "$@" </dev/null >"$T/out" 2>&1 || got=$?
    if [ "$got" -eq "$want" ]; then echo "ok   $name"; else echo "FAIL $name (status $got, wanted $want)"; head -n 5 "$T/out"; fail=$((fail + 1)); fi
}
CHK=$ROOT/scripts/apps-check.sh
SITE=$ROOT/scripts/web-site.sh

check "the repository's manifest" 0 "$CHK"

# a manifest of two apps, one publishable; sources that exist in this repository
manifest() { # PUBLISHABLE-OF-APP-B LICENCE-TEXT LICENCE-URL
    cat <<EOF
{ "apps": [
  { "name": "a", "title": "A", "description": "first", "featured": true, "issue": "https://example.org/1",
    "publishable": true, "licence": { "text": "MIT License", "url": "https://example.org/LICENSE" },
    "source": { "kind": "in-repo", "path": "README.md" }, "size_budget_mb": 1, "storage_key_up": 2 },
  { "name": "b", "title": "B", "description": "second", "issue": "https://example.org/2",
    "publishable": $1, "licence": { "text": "$2", "url": "$3" },
    "source": { "kind": "in-repo", "path": "README.md" }, "size_budget_mb": 1 }
] }
EOF
}
manifest false "" "" >"$T/m.json"
check "manifest: one publishable, one not" 0 "$CHK" --manifest "$T/m.json"
manifest true "" "" >"$T/m-nolicence.json"
check "manifest: publishable without a licence quote" 1 "$CHK" --manifest "$T/m-nolicence.json"
manifest true "GPL" "http://example.org" >"$T/m-http.json"
check "manifest: licence address not https" 1 "$CHK" --manifest "$T/m-http.json"
manifest true "GPL" "https://example.org/L" >"$T/m-two.json"
check "manifest: both publishable with licences" 0 "$CHK" --manifest "$T/m-two.json"
sed 's/"name": "b"/"name": "a"/' "$T/m.json" >"$T/m-dup.json"
check "manifest: duplicate name" 1 "$CHK" --manifest "$T/m-dup.json"
sed 's/"name": "b"/"name": "Bad Name"/' "$T/m.json" >"$T/m-name.json"
check "manifest: bad name" 1 "$CHK" --manifest "$T/m-name.json"
sed 's/"path": "README.md"/"path": "no-such-file"/' "$T/m.json" >"$T/m-path.json"
check "manifest: in-repo path missing" 1 "$CHK" --manifest "$T/m-path.json"
sed 's/"kind": "in-repo", "path": "README.md"/"kind": "reusable", "workflow": "sss-web.yml", "ref_file": "README.md"/' "$T/m.json" >"$T/m-ref.json"
check "manifest: ref file without a SHA" 1 "$CHK" --manifest "$T/m-ref.json"
sed 's/"kind": "in-repo", "path": "README.md"/"kind": "pin", "ref_file": "sss.ref", "fetch": "scripts\/fetch-sss.sh"/' "$T/m.json" >"$T/m-pin.json"
check "manifest: pinned source with a SHA" 0 "$CHK" --manifest "$T/m-pin.json"
sed 's/"size_budget_mb": 1 }/"size_budget_mb": 0 }/' "$T/m.json" >"$T/m-budget.json"
check "manifest: zero size budget" 1 "$CHK" --manifest "$T/m-budget.json"
echo '{ "apps": [] }' >"$T/m-empty.json"
check "manifest: no apps" 1 "$CHK" --manifest "$T/m-empty.json"
echo 'not json' >"$T/m-bad.json"
check "manifest: not JSON" 1 "$CHK" --manifest "$T/m-bad.json"
check "usage" 2 "$CHK" --bogus

# a page directory as scripts/web-build.sh makes it
page() { # DIR
    mkdir -p "$1/jspi" "$1/asyncify" || exit 2
    cp "$ROOT/runtime/backends/browser/index.html" "$ROOT/runtime/backends/browser/page.js" "$1/" || exit 2
    printf '// written by scripts/web-build.sh\nvar qbrtConfig = {\n  "name": "a"\n};\n' >"$1/config.js"
    echo x >"$1/jspi/a.wasm"
    printf '1 asyncify\n1 config.js\n1 index.html\n1 jspi/a.wasm\n1 page.js\n' >"$1/sizes.txt"
}
page "$T/page-a"
page "$T/page-b"

# the link alone
cp -r "$T/page-a" "$T/linked" || exit 2
check "link: ok" 0 "$ROOT/scripts/web-runtime-link.sh" --storage-up 2 "$T/linked" ../../runtime
grep -q '<script src="../../runtime/page.js"></script>' "$T/linked/index.html" && [ ! -e "$T/linked/page.js" ] &&
    ! grep -q ' page.js$' "$T/linked/sizes.txt" && tail -n 1 "$T/linked/config.js" | grep -qx 'qbrtConfig.storageUp = 2;'
check "link: index, page.js, sizes and config changed" 0 test $? -eq 0
check "link: already linked" 2 "$ROOT/scripts/web-runtime-link.sh" "$T/linked" ../../runtime
check "link: absolute URL refused" 2 "$ROOT/scripts/web-runtime-link.sh" "$T/page-b" https://example.org/runtime

# the site
check "site: publishable app assembled, the other left out" 0 "$SITE" --out "$T/site" --manifest "$T/m.json" "a=$T/page-a" "b=$T/page-b"
check "site: check" 0 "$CHK" --manifest "$T/m.json" --site "$T/site"
[ -f "$T/site/apps/a/index.html" ] && [ ! -e "$T/site/apps/b" ] && [ ! -e "$T/site/apps/a/page.js" ] && [ -s "$T/site/runtime/page.js" ] &&
    [ "$(jq -r '[.apps[].name] | join(",")' "$T/site/apps.json")" = a ] && grep -q 'storageUp = 2' "$T/site/apps/a/config.js"
check "site: layout, apps.json lists only the publishable app, storage setting" 0 test $? -eq 0
check "site: the built page directory is untouched" 0 test -f "$T/page-a/page.js"
mkdir -p "$T/pages" && cp -r "$T/page-a" "$T/pages/web-app-a" || exit 2
check "site: --pages takes the artifacts' directories" 0 "$SITE" --out "$T/site3" --manifest "$T/m.json" --pages "$T/pages"
[ -f "$T/site3/apps/a/index.html" ] && [ ! -e "$T/site3/apps/b" ]
check "site: --pages layout" 0 test $? -eq 0
check "site: --pages directory missing" 2 "$SITE" --out "$T/site3" --manifest "$T/m.json" --pages "$T/no-pages"
check "web-app: the in-repo apps as a matrix" 0 test "$("$ROOT/scripts/web-app.sh" --list)" = 'matrix=["deepcable"]'
check "web-app: an app that is not in-repo" 2 "$ROOT/scripts/web-app.sh" sss
check "web-app: an unknown app" 2 "$ROOT/scripts/web-app.sh" no-such-app
check "site: no page for a publishable app" 2 "$SITE" --out "$T/site2" --manifest "$T/m.json"
check "site: unknown app" 2 "$SITE" --out "$T/site2" --manifest "$T/m.json" "a=$T/page-a" "zz=$T/page-b"
echo '// another page.js' >>"$T/page-b/page.js"
check "site: page.js not this checkout's" 2 "$SITE" --out "$T/site2" --manifest "$T/m.json" "a=$T/page-b"

# the checks on a site
cp -r "$T/site" "$T/bad" || exit 2
mkdir "$T/bad/apps/b" || exit 2
check "site check: a non-publishable app present" 1 "$CHK" --manifest "$T/m.json" --site "$T/bad"
rm -r "$T/bad/apps/b"
dd if=/dev/zero of="$T/bad/apps/a/big.bin" bs=1048576 count=2 2>/dev/null
check "site check: over the app's budget" 1 "$CHK" --manifest "$T/m.json" --site "$T/bad"
rm "$T/bad/apps/a/big.bin"
echo '{"apps":[{"name":"a"},{"name":"b"}]}' >"$T/bad/apps.json"
check "site check: apps.json lists a non-publishable app" 1 "$CHK" --manifest "$T/m.json" --site "$T/bad"
cp "$T/site/apps.json" "$T/bad/apps.json"
cp "$ROOT/runtime/backends/browser/page.js" "$T/bad/apps/a/page.js"
check "site check: an app with its own page.js" 1 "$CHK" --manifest "$T/m.json" --site "$T/bad"
rm "$T/bad/apps/a/page.js"
check "site check: total over the bound" 1 env SITE_MAX_MB=0 "$CHK" --manifest "$T/m.json" --site "$T/bad"

[ "$fail" -eq 0 ] || { echo "apps-check-test: $fail failed" >&2; exit 1; }
echo "apps-check-test: ok"
