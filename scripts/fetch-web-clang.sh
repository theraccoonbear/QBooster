#!/usr/bin/env bash
# Put the interim C compiler of the page that builds programs (scripts/web-run.sh,
# docs/adr/1728-*.md) in build/web-clang: Clang and LLD as WebAssembly, from the
# npm package @yowasp/clang, checked against the SHA-256 pinned below. build/ is
# gitignored; the files are never committed. They are published only as a part of the browser IDE
# (docs/adr/1767-*.md).
#
# usage: scripts/fetch-web-clang.sh
#
# build/web-clang gets:
#   llvm.core*.wasm   the tools, one program for both
#   clang.mjs         the package's loader, with one line added that also exports
#                     the pieces scripts/web-run.sh's worker starts a tool with
#   include/          the compiler's own headers for C (the kit's belong to the
#                     kit's LLVM version)
#   licenses/         the notices of what is in the package, which has none itself
#                     (tools/web-run/clang-licenses/), and SOURCE.txt, what it is; the credits of
#                     the IDE's page are made from these. A new VERSION needs a look at them
#   package.tgz.sha256  the checksum of the package these came from
#
# Runs on the host or a CI runner, with network: curl, sha256sum and tar. Nothing
# is run from the package. Does nothing when build/web-clang is already the pinned one.
set -euo pipefail

VERSION=22.0.0-git20695-13
SHA256=1fb5582be2ef27b0d2452ea5972b59bbc64b6cbbf99c33c4ac3510c60f3f56d6
URL=${QBOOSTER_WEB_CLANG_URL:-https://registry.npmjs.org/@yowasp/clang/-/clang-$VERSION.tgz}

ROOT=$(cd "$(dirname "$0")/.." && pwd -P)
OUT=$ROOT/build/web-clang
die() { echo "fetch-web-clang: $*" >&2; exit 1; }
[ $# -eq 0 ] || die "usage: $0"

grep -qF "@yowasp/clang, version $VERSION," "$ROOT/tools/web-run/clang-licenses/SOURCE.txt" || die "tools/web-run/clang-licenses is not that of $VERSION"
if [ "$(cat "$OUT/package.tgz.sha256" 2>/dev/null)" = "$SHA256" ]; then
    rm -rf "$OUT/licenses"
    cp -r "$ROOT/tools/web-run/clang-licenses" "$OUT/licenses"
    echo "$OUT"
    exit 0
fi
WORK=$OUT.part
rm -rf "$WORK" "$OUT"
mkdir -p "$WORK/package" "$WORK/resources" "$WORK/out/include"
trap 'rm -rf "$WORK"' EXIT
timeout 900 curl -fsSL --retry 6 --retry-connrefused --connect-timeout 30 -o "$WORK/package.tgz" "$URL" </dev/null || die "cannot download $URL"
got=$(sha256sum "$WORK/package.tgz" | cut -d' ' -f1)
[ "$got" = "$SHA256" ] || die "$URL has the SHA-256 $got, not the pinned $SHA256"

tar -xzf "$WORK/package.tgz" -C "$WORK/package" package/gen
gen=$WORK/package/package/gen
tar -xf "$gen/llvm-resources.tar" -C "$WORK/resources" --wildcards --no-wildcards-match-slash \
    'include/std*.h' 'include/__std*.h' 'include/float.h' 'include/__float*.h' 'include/limits.h'
mv "$WORK"/resources/include/*.h "$WORK/out/include/"
mv "$gen"/llvm.core*.wasm "$WORK/out/"
# the package's own functions load its files themselves, one after the other and in every worker
for name in instantiate Environment directoryFromTree; do
    grep -qE "^(function|var) $name\b" "$gen/bundle.js" || die "the package's bundle.js has no $name"
done
{ cat "$gen/bundle.js"; printf '\nexport { instantiate, Environment, directoryFromTree };\n'; } >"$WORK/out/clang.mjs"
cp -r "$ROOT/tools/web-run/clang-licenses" "$WORK/out/licenses"
echo "$SHA256" >"$WORK/out/package.tgz.sha256"
mv "$WORK/out" "$OUT"
echo "$OUT"
