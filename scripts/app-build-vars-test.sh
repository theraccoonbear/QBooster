#!/usr/bin/env bash
# Tests of scripts/app-build-vars.sh and the SSS manifest (ADR-1486): with no variables the file
# is empty, with them it has exactly the declared lines, a line break in a value is refused, no
# value reaches stdout or stderr, files are mode 600 and never written outside the app root. No
# network is used.
set -uo pipefail

ROOT=$(cd "$(dirname "$0")/.." && pwd -P)
SCRIPT=$ROOT/scripts/app-build-vars.sh
SSS_MANIFEST=$ROOT/tools/apps/sss/build-vars
T=$(mktemp -d)
trap 'rm -rf "$T"' EXIT
fail=0
printf -v UNSET_BUILD 'BUILD_OS=\nBUILD_ARCH=\nBUILD_TARGET=\nBUILD_CC=\n'
check() { # NAME CONDITION-EXIT-STATUS
    if [ "$2" -eq 0 ]; then echo "ok   $1"; else echo "FAIL $1"; fail=$((fail + 1)); fi
}
fresh() { rm -rf "$T/app" && mkdir -p "$T/app/assets"; }
run() { # ENV... -- ARGS...: the script with a clean environment but the named variables
    local envs=()
    while [ "$1" != -- ]; do
        envs+=("$1")
        shift
    done
    shift
    env -u SSS_DB_URL -u SSS_DB_KEY -u QBOOSTER_BUILD_OS -u QBOOSTER_BUILD_ARCH -u QBOOSTER_BUILD_TARGET -u QBOOSTER_BUILD_CC ${envs[@]+"${envs[@]}"} "$SCRIPT" "$@" </dev/null >"$T/out" 2>"$T/err"
}

fresh
run -- "$SSS_MANIFEST" "$T/app"
check "no variables: succeeds" $?
[ -f "$T/app/assets/.env" ] && [ ! -s "$T/app/assets/.env" ]
check "no variables: the file is empty, as before the mechanism" $?

fresh
run SSS_DB_URL= SSS_DB_KEY= -- "$SSS_MANIFEST" "$T/app"
[ ! -s "$T/app/assets/.env" ]
check "empty variables: the file is empty" $?

fresh
run SSS_DB_URL=https://example.invalid/api SSS_DB_KEY=k3y-VALUE_1 -- "$SSS_MANIFEST" "$T/app"
check "both variables: succeeds" $?
printf 'DB_URL=https://example.invalid/api\nDB_KEY=k3y-VALUE_1\n%s' "$UNSET_BUILD" >"$T/want"
cmp -s "$T/want" "$T/app/assets/.env"
check "both variables: exactly the declared lines" $?
[ ! -s "$T/out" ] && [ ! -s "$T/err" ]
check "both variables: nothing printed" $?
# a file system that keeps no POSIX modes (Windows under MSYS2) cannot show the mode
(umask 077 && : >"$T/modeprobe")
if [ "$(stat -c %a "$T/modeprobe")" = 600 ]; then
    [ "$(stat -c %a "$T/app/assets/.env")" = 600 ]
    check "both variables: mode 600" $?
else
    echo "skip both variables: mode 600 (no POSIX modes here)"
fi

fresh
run SSS_DB_URL=https://example.invalid/api -- "$SSS_MANIFEST" "$T/app"
printf 'DB_URL=https://example.invalid/api\nDB_KEY=\n%s' "$UNSET_BUILD" >"$T/want"
cmp -s "$T/want" "$T/app/assets/.env"
check "one variable: the other key is empty" $?

fresh
printf 'old' >"$T/app/assets/.env"
run SSS_DB_URL=u -- "$SSS_MANIFEST" "$T/app"
printf 'DB_URL=u\nDB_KEY=\n%s' "$UNSET_BUILD" >"$T/want"
cmp -s "$T/want" "$T/app/assets/.env"
check "an existing file is replaced" $?

fresh
run "SSS_DB_URL=secret-line-one
secret-line-two" -- "$SSS_MANIFEST" "$T/app"
[ $? -ne 0 ]
check "a line break in a value fails" $?
! grep -q secret "$T/out" "$T/err"
check "a line break in a value: the value is not printed" $?
grep -q SSS_DB_URL "$T/err"
check "a line break in a value: the variable is named" $?
[ ! -e "$T/app/assets/.env" ]
check "a line break in a value: nothing is written" $?

fresh
run "SSS_DB_KEY=secret-cr$(printf '\r')more" -- "$SSS_MANIFEST" "$T/app"
[ $? -ne 0 ] && ! grep -q secret "$T/out" "$T/err"
check "a carriage return in a value fails without printing it" $?

# a directory that links outside the app root is refused and the target untouched
fresh
rm -rf "$T/app/assets" "$T/outside"
mkdir -p "$T/outside"
printf 'keep' >"$T/outside/.env"
ln -s "$T/outside" "$T/app/assets"
run SSS_DB_URL=u -- "$SSS_MANIFEST" "$T/app"
[ $? -ne 0 ] && [ "$(cat "$T/outside/.env")" = keep ]
check "a directory linked outside the app root is refused" $?

# a symlinked file is replaced, not written through
fresh
printf 'keep' >"$T/target"
ln -s "$T/target" "$T/app/assets/.env"
run SSS_DB_URL=u -- "$SSS_MANIFEST" "$T/app"
[ "$(cat "$T/target")" = keep ] && [ ! -L "$T/app/assets/.env" ] && grep -q '^DB_URL=u$' "$T/app/assets/.env"
check "a symlinked file is replaced, not written through" $?

# manifest forms: a second app with its own file and variables, comments and blank lines
fresh
cat >"$T/m" <<'EOF'
# an app

[config/app.ini]
API=APP_API_URL
TOKEN=APP_TOKEN

[b.txt]
X=APP_API_URL
EOF
run APP_API_URL=a APP_TOKEN=t -- "$T/m" "$T/app"
printf 'API=a\nTOKEN=t\n' >"$T/want"
cmp -s "$T/want" "$T/app/config/app.ini"
check "another manifest: a file in a new directory" $?
printf 'X=a\n' >"$T/want"
cmp -s "$T/want" "$T/app/b.txt"
check "another manifest: a second file" $?

for bad in '[/abs]' '[../up]' '[a/../b]' 'K=V' '[f]
1K=V' '[f]
K=1V' '[f]
junk'; do
    printf '%s\n' "$bad" >"$T/m"
    fresh
    run -- "$T/m" "$T/app"
    [ $? -ne 0 ]; rc=$?
    check "bad manifest rejected: $(printf '%s' "$bad" | tr '\n' '|')" $rc
done

run -- --names "$SSS_MANIFEST"
[ "$(cat "$T/out")" = "$(printf 'QBOOSTER_BUILD_ARCH\nQBOOSTER_BUILD_CC\nQBOOSTER_BUILD_OS\nQBOOSTER_BUILD_TARGET\nSSS_DB_KEY\nSSS_DB_URL')" ]
check "--names lists the manifest's variables" $?
run -- --names
grep -qx SSS_DB_URL "$T/out"
check "--names with no manifest lists every app's" $?

[ $fail -eq 0 ] || { echo "app-build-vars-test: $fail failed" >&2; exit 1; }
echo "app-build-vars-test: ok"
