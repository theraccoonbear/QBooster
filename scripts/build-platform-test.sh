#!/usr/bin/env bash
# Tests of scripts/build-platform.sh and of the platform lines of SSS's assets/.env (ADR-1486):
# the exact lines for several artifacts and for a local build, the refusals, BUILD_CC from the
# commit and the working tree, and that the secrets behave as before (empty without credentials
# never silences the platform lines, and no secret value reaches stdout or stderr). No network
# is used.
set -uo pipefail

ROOT=$(cd "$(dirname "$0")/.." && pwd -P)
BP=$ROOT/scripts/build-platform.sh
AV=$ROOT/scripts/app-build-vars.sh
SSS_MANIFEST=$ROOT/tools/apps/sss/build-vars
T=$(mktemp -d)
trap 'rm -rf "$T"' EXIT
fail=0
check() { # NAME CONDITION-EXIT-STATUS
    if [ "$2" -eq 0 ]; then echo "ok   $1"; else echo "FAIL $1"; fail=$((fail + 1)); fi
}
CLEAN=(-u SSS_DB_URL -u SSS_DB_KEY -u QBOOSTER_BUILD_OS -u QBOOSTER_BUILD_ARCH -u QBOOSTER_BUILD_TARGET -u QBOOSTER_BUILD_CC)
run() { # ENV... -- CMD ARGS...: with a clean environment but the named variables
    local envs=()
    while [ "$1" != -- ]; do
        envs+=("$1")
        shift
    done
    shift
    env "${CLEAN[@]}" ${envs[@]+"${envs[@]}"} "$@" </dev/null >"$T/out" 2>"$T/err"
}
env_of() { # ENV... -- : the .env that scripts/app-build-vars.sh --platform writes, in $T/app/assets/.env
    rm -rf "$T/app" && mkdir -p "$T/app/assets"
    run "$@" "$AV" --platform "$SSS_MANIFEST" "$T/app"
}
want_env() { # DESCRIPTION OS ARCH TARGET CC: exactly the platform lines after the two secret lines
    printf 'DB_URL=\nDB_KEY=\nBUILD_OS=%s\nBUILD_ARCH=%s\nBUILD_TARGET=%s\nBUILD_CC=%s\n' "$2" "$3" "$4" "$5" >"$T/want"
    cmp -s "$T/want" "$T/app/assets/.env"
    check "$1" $?
}

CC1=qbooster-0123456789ab

# ---- the contract's values per artifact, as the build of each artifact asks for them -----------
env_of QBOOSTER_BUILD_CC=$CC1 QBOOSTER_BUILD_TARGET=sss-linux-x86_64 --
want_env "sss-linux-x86_64: steamdeck, x86_64" steamdeck x86_64 sss-linux-x86_64 $CC1

env_of QBOOSTER_BUILD_CC=$CC1 QBOOSTER_BUILD_TARGET=sss-apk QBOOSTER_BUILD_ARCH=arm64 --
want_env "sss-apk arm64-v8a: android, arm64" android arm64 sss-apk $CC1

env_of QBOOSTER_BUILD_CC=$CC1 QBOOSTER_BUILD_TARGET=sss-apk QBOOSTER_BUILD_ARCH=x86_64 --
want_env "sss-apk x86_64: android, x86_64" android x86_64 sss-apk $CC1

env_of QBOOSTER_BUILD_CC=$CC1 QBOOSTER_BUILD_TARGET=web-jspi --
want_env "web-jspi: web, wasm32" web wasm32 web-jspi $CC1

env_of QBOOSTER_BUILD_CC=$CC1 QBOOSTER_BUILD_TARGET=web-asyncify --
want_env "web-asyncify: web, wasm32" web wasm32 web-asyncify $CC1

env_of QBOOSTER_BUILD_CC=$CC1 QBOOSTER_BUILD_TARGET=sss-switch --
want_env "sss-switch: switch, arm64" switch arm64 sss-switch $CC1

env_of QBOOSTER_BUILD_CC=$CC1 QBOOSTER_BUILD_TARGET=sss-switch-native --
want_env "sss-switch-native: switch, arm64" switch arm64 sss-switch-native $CC1

env_of QBOOSTER_BUILD_CC=$CC1 QBOOSTER_BUILD_TARGET=sss-vita --
want_env "sss-vita: vita, armv7" vita armv7 sss-vita $CC1

env_of QBOOSTER_BUILD_CC=$CC1 QBOOSTER_BUILD_TARGET=sss-wiiu --
want_env "sss-wiiu: wiiu, ppc" wiiu ppc sss-wiiu $CC1

env_of QBOOSTER_BUILD_CC=$CC1 QBOOSTER_BUILD_TARGET=sss-ios --
want_env "sss-ios: ios, arm64" ios arm64 sss-ios $CC1

env_of QBOOSTER_BUILD_CC=$CC1 QBOOSTER_BUILD_TARGET=sss-windows-x86_64 --
want_env "sss-windows-x86_64: windows, x86_64" windows x86_64 sss-windows-x86_64 $CC1

env_of QBOOSTER_BUILD_CC=$CC1 QBOOSTER_BUILD_TARGET=sss-macos QBOOSTER_BUILD_ARCH=arm64 --
want_env "sss-macos on arm64: macos, arm64" macos arm64 sss-macos $CC1

# ---- a local build with no target information ---------------------------------------------------
case "$(uname -s)" in
Linux) host_os=linux ;;
Darwin) host_os=macos ;;
MINGW* | MSYS* | CYGWIN*) host_os=windows ;;
*) host_os=unknown ;;
esac
case "$(uname -m)" in
x86_64 | amd64) host_arch=x86_64 ;;
arm64 | aarch64) host_arch=arm64 ;;
i[3-6]86) host_arch=x86 ;;
armv7*) host_arch=armv7 ;;
ppc | powerpc | ppc64 | ppc64le) host_arch=ppc ;;
*) host_arch=unknown ;;
esac
env_of QBOOSTER_BUILD_CC=$CC1 --
want_env "a local build: the host's OS and architecture, target host" "$host_os" "$host_arch" host $CC1

# ---- the secrets behave as before, the platform lines are added ---------------------------------
env_of QBOOSTER_BUILD_CC=$CC1 QBOOSTER_BUILD_TARGET=web-jspi SSS_DB_URL=https://example.invalid/api SSS_DB_KEY=k3y-VALUE_1 --
printf 'DB_URL=https://example.invalid/api\nDB_KEY=k3y-VALUE_1\nBUILD_OS=web\nBUILD_ARCH=wasm32\nBUILD_TARGET=web-jspi\nBUILD_CC=%s\n' $CC1 >"$T/want"
cmp -s "$T/want" "$T/app/assets/.env"
check "with credentials: the secret lines, then the platform lines" $?
! grep -q 'k3y-VALUE_1\|example.invalid' "$T/out" "$T/err"
check "with credentials: no secret value is printed" $?

env_of QBOOSTER_BUILD_CC=$CC1 QBOOSTER_BUILD_TARGET=web-jspi "SSS_DB_KEY=secret-line-one
secret-line-two" --
[ $? -ne 0 ] && ! grep -q secret "$T/out" "$T/err" && [ ! -e "$T/app/assets/.env" ]
check "a line break in a secret still fails, prints nothing and writes nothing" $?

# without --platform the script writes only what the environment holds, as before
rm -rf "$T/app" && mkdir -p "$T/app/assets"
run -- "$AV" "$SSS_MANIFEST" "$T/app"
[ -f "$T/app/assets/.env" ] && [ ! -s "$T/app/assets/.env" ]
check "without --platform and variables the file is empty" $?

# ---- refusals ------------------------------------------------------------------------------------
env_of QBOOSTER_BUILD_TARGET=sss-nonesuch --
[ $? -ne 0 ] && grep -q "unknown QBOOSTER_BUILD_TARGET" "$T/err" && [ ! -e "$T/app/assets/.env" ]
check "an unknown target is refused and nothing is written" $?

run QBOOSTER_BUILD_TARGET=sss-apk -- "$BP"
[ $? -ne 0 ] && grep -q "sss-apk needs QBOOSTER_BUILD_ARCH" "$T/err"
check "the APK without an ABI's architecture is refused" $?

run QBOOSTER_BUILD_OS=beos -- "$BP"
[ $? -ne 0 ] && grep -q "not one of" "$T/err"
check "an OS outside the contract's set is refused" $?

run QBOOSTER_BUILD_ARCH=mips -- "$BP"
[ $? -ne 0 ] && grep -q "not one of" "$T/err"
check "an architecture outside the contract's set is refused" $?

# ---- BUILD_CC from the commit and the working tree ----------------------------------------------
if command -v git >/dev/null 2>&1; then
    mkdir -p "$T/repo/scripts"
    cp "$BP" "$T/repo/scripts/build-platform.sh"
    G=(git -C "$T/repo" -c user.name=t -c user.email=t@example.invalid -c commit.gpgsign=false)
    "${G[@]}" init -q . >/dev/null 2>&1
    printf 'one\n' >"$T/repo/file.txt"
    "${G[@]}" add file.txt scripts/build-platform.sh >/dev/null 2>&1
    "${G[@]}" commit -q -m one >/dev/null 2>&1
    sha=$("${G[@]}" rev-parse --short=12 HEAD)
    run -- "$T/repo/scripts/build-platform.sh" --cc
    [ "$(cat "$T/out")" = "qbooster-$sha" ] && [ "${#sha}" -eq 12 ]
    check "BUILD_CC of a clean tree: qbooster- and 12 characters of the commit" $?
    printf 'two\n' >"$T/repo/file.txt"
    run -- "$T/repo/scripts/build-platform.sh" --cc
    [ "$(cat "$T/out")" = "qbooster-$sha-dirty" ]
    check "BUILD_CC of a tree with a changed tracked file: -dirty" $?
    printf 'x\n' >"$T/repo/untracked.txt"
    "${G[@]}" checkout -q -- file.txt >/dev/null 2>&1
    run -- "$T/repo/scripts/build-platform.sh" --cc
    [ "$(cat "$T/out")" = "qbooster-$sha" ]
    check "BUILD_CC ignores untracked files" $?
else
    echo "skip BUILD_CC from git (no git here)"
fi
run -- "$BP" --cc
grep -Eq '^qbooster-([0-9a-f]{12}|unknown)(-dirty)?$' "$T/out"
check "BUILD_CC of this checkout has the contract's form" $?

[ $fail -eq 0 ] || { echo "build-platform-test: $fail failed" >&2; exit 1; }
echo "build-platform-test: ok"
