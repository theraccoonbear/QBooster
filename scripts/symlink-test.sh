#!/usr/bin/env bash
# Tests that scripts reached through a symlinked repository path (Fedora Atomic
# and Bazzite: /home -> var/home) hand the dev container physical paths, the only
# ones scripts/dev.sh mounts. No container, display or network is used: a stub
# scripts/dev.sh records its arguments.
set -uo pipefail

ROOT=$(cd "$(dirname "$0")/.." && pwd -P)
T=$(mktemp -d)
trap 'rm -rf "$T"' EXIT
fail=0
check() { # NAME CONDITION-EXIT-STATUS
    if [ "$2" -eq 0 ]; then echo "ok   $1"; else echo "FAIL $1"; fail=$((fail + 1)); fi
}

# No script computes a directory with a logical `pwd`.
logical=$(grep -n 'pwd)' "$ROOT"/scripts/*.sh | grep -v 'pwd -P)')
[ -z "$logical" ]; check "every directory computed in scripts/ uses pwd -P" $?
[ -z "$logical" ] || echo "$logical" | head -n 10

# A repository copy reached through a symlink: sss-play.sh hands dev.sh physical paths.
mkdir -p "$T/real/scripts" "$T/real/build/sss"
cp "$ROOT/scripts/sss-play.sh" "$ROOT/scripts/fetch-sss.sh" "$T/real/scripts/"
cp "$ROOT/sss.ref" "$T/real/"
printf '#!/usr/bin/env bash\nprintf "%%s\\n" "$@" >"%s/dev-args"\nexit 1\n' "$T" >"$T/real/scripts/dev.sh"
chmod +x "$T/real/scripts/dev.sh"
ln -s real "$T/link"
real=$(cd "$T/real" && pwd -P)

(cd "$T/link" && SSS_DIR="$T/link/build/sss" timeout 60 scripts/sss-play.sh --check </dev/null >"$T/play.log" 2>&1)
[ -f "$T/dev-args" ]; check "sss-play.sh reaches scripts/dev.sh through the symlink" $?
grep -qx "SSS_DIR=$real/build/sss" "$T/dev-args"; check "sss-play.sh passes the physical SSS_DIR" $?
grep -qx "SSS_GAME_OUT=$real/build/sss-play" "$T/dev-args"; check "sss-play.sh passes the physical SSS_GAME_OUT" $?
if grep -q "$T/link" "$T/dev-args" 2>/dev/null; then false; else true; fi
check "no logical path reaches scripts/dev.sh" $?
[ "$fail" -eq 0 ] || { head -n 20 "$T/play.log"; exit 1; }
echo "all symlink tests passed"
