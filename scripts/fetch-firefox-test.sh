#!/usr/bin/env bash
# Tests of scripts/fetch-firefox.sh and scripts/fetch-firefox-libs.sh (docs/adr/1811-*.md) with stand-ins for curl,
# apt-get, dpkg-deb and sleep: what is fetched, what is tried again, and what a failure says. Run by make test; no network.
#
# usage: scripts/fetch-firefox-test.sh
set -uo pipefail

ROOT=$(cd "$(dirname "$0")/.." && pwd -P)
mkdir -p "$ROOT/build" || exit 2
T=$(mktemp -d "$ROOT/build/fetch-firefox-test.XXXXXX") || exit 2
trap 'rm -rf "$T"' EXIT
fail=0
ok() { # NAME STATUS
    if [ "$2" -eq 0 ]; then echo "ok   $1"; else echo "FAIL $1"; head -n 8 "$T/out"; fail=$((fail + 1)); fi
}

W=$T/checkout OUT=$T/checkout/build/firefox-libs LIST=$T/checkout/tools/firefox/packages.txt
mkdir -p "$W/scripts" "$W/tools/firefox" "$T/bin" || exit 2
cp "$ROOT"/scripts/fetch-firefox{,-libs}.sh "$W/scripts/" || exit 2
export T PATH=$T/bin:$PATH

# apt-get fails while a line of $T/answers is left, and says that line; "-" is a call that works
cat >"$T/bin/apt-get" <<'EOF'
#!/usr/bin/env bash
echo "$*" >>"$T/calls"
if [ -s "$T/answers" ]; then
    answer=$(head -n 1 "$T/answers")
    sed 1d "$T/answers" >"$T/rest" && mv "$T/rest" "$T/answers"
    [ "$answer" = - ] || { echo "$answer"; exit 100; }
fi
case " $* " in
*" -s install "*) printf '%s\n' 'Inst libb [1] (2 Ubuntu [amd64])' 'Inst liba (1:1.0-1 Ubuntu:24.04/noble [amd64])' 'Conf liba (1:1.0-1 Ubuntu:24.04/noble [amd64])' ;;
*" download "*) for a in "$@"; do case $a in liblost=*) ;; lib*=*) echo "$a" >"${a%%=*}.deb" ;; esac; done ;;
esac
EOF
printf '#!/usr/bin/env bash\nmkdir -p "$3/usr/lib" && cp "$2" "$3/usr/lib/"\n' >"$T/bin/dpkg-deb"
printf '#!/usr/bin/env bash\necho "$1" >>"$T/waits"\n' >"$T/bin/sleep"
# curl fails while a line of $T/answers is left: its exit status and the HTTP status
cat >"$T/bin/curl" <<'EOF'
#!/usr/bin/env bash
echo "$*" >>"$T/calls"
if [ -s "$T/answers" ]; then
    read -r status http <"$T/answers"
    sed 1d "$T/answers" >"$T/rest" && mv "$T/rest" "$T/answers"
    printf '%s' "$http"
    exit "$status"
fi
while [ "$1" != -o ]; do shift; done
cp "$T/archive" "$2" && printf 200
EOF
chmod +x "$T"/bin/* || exit 2

libs() { # ANSWERS [ARGUMENT]: the script's exit status, its output in $T/out
    printf '%s' "$1" >"$T/answers"
    : >"$T/calls"; : >"$T/waits"
    shift
    "$W/scripts/fetch-firefox-libs.sh" "$@" >"$T/out" 2>&1 </dev/null
}
calls() { wc -l <"$T/calls" | tr -d ' '; }
none="E: Failed to fetch https://snapshot.ubuntu.com/x  Could not connect"$'\n'

printf '# a comment\nliba=1:1.0-1\nlibb=2~3+dfsg\n' >"$LIST"
libs '' && [ "$(tail -n 1 "$T/out")" = "$OUT" ] && [ "$(cat "$OUT/usr/lib/liba.deb" "$OUT/usr/lib/libb.deb")" = $'liba=1:1.0-1\nlibb=2~3+dfsg' ] && [ "$(calls)" = 2 ]
ok "the packages of the list, at its versions, are unpacked" $?
[ -z "$(find "$W/build" -mindepth 1 -maxdepth 1 ! -name firefox-libs)" ]; ok "nothing else is left" $?
libs '' && [ "$(calls)" = 0 ]; ok "what is there is not fetched again" $?
printf 'liba=1:1.0-2\n' >"$LIST"
libs '' && [ "$(cat "$OUT/usr/lib/liba.deb")" = liba=1:1.0-2 ] && [ ! -e "$OUT/usr/lib/libb.deb" ]; ok "another list is fetched, and nothing of the old one stays" $?

printf 'liba=1:1.0-3\n' >"$LIST"
libs "$none$none" && [ "$(calls)" = 4 ] && [ "$(tr '\n' ' ' <"$T/waits")" = "10 30 " ]; ok "a network that comes back at the third try" $?
printf 'liba=1:1.0-4\n' >"$LIST"
libs "$none$none$none"; [ $? -eq 3 ] && [ "$(calls)" = 3 ] && grep -q NETWORK "$T/out"; ok "no network in three tries: exit 3, and it says so" $?
libs "-"$'\n'"$none$none$none"; [ $? -eq 3 ] && [ "$(calls)" = 4 ] && grep -q NETWORK "$T/out"; ok "no network at the packages: the same" $?
[ "$(cat "$OUT/packages.txt")" = liba=1:1.0-3 ]; ok "what was there before stays" $?
for bad in 'E: The repository is not signed.' 'E: Failed to fetch https://x  Hash Sum mismatch'; do
    libs "$bad"$'\n'"$bad"$'\n'"$bad"$'\n'; [ $? -eq 1 ] && ! grep -q NETWORK "$T/out" && grep -q 'not what Ubuntu signed' "$T/out"; ok "$bad: is not called the network" $?
done
libs "-"$'\n'"E: Version '1:1.0-4' for 'liba' was not found"$'\n'; [ $? -eq 1 ] && [ "$(calls)" = 2 ] && grep -q -- --list "$T/out" && ! grep -q NETWORK "$T/out"; ok "a version that the snapshot does not have: no second try" $?
bad='E: Read-only file system'
libs "$bad"$'\n'"$bad"$'\n'"$bad"$'\n'; [ $? -eq 1 ] && ! grep -q NETWORK "$T/out"; ok "another failure is not called the network" $?
printf 'liba=1:1.0-4\nliblost=1\n' >"$LIST"
libs ''; [ $? -eq 1 ] && grep -q '1 packages came, not 2' "$T/out" && [ "$(cat "$OUT/packages.txt")" = liba=1:1.0-3 ]; ok "a package that did not come" $?
echo 'liba; rm x=1' >"$LIST"
libs ''; [ $? -eq 1 ] && [ "$(calls)" = 0 ]; ok "a line that is no package" $?
printf 'liba=1\n' >"$LIST"
libs '' --list && [ "$(cat "$T/out")" = liba=1:1.0-1 ]; ok "--list: the packages that are not in the image" $?

firefox() { # ANSWERS: as libs()
    printf '%s' "$1" >"$T/answers"
    : >"$T/calls"; : >"$T/waits"
    "$W/scripts/fetch-firefox.sh" >"$T/out" 2>&1 </dev/null
}
# (what begins with #! is a program for Windows too)
mkdir "$T/firefox" && printf '#!/bin/sh\n' >"$T/firefox/firefox" && chmod +x "$T/firefox/firefox" && tar -cf "$T/archive" -C "$T" firefox || exit 2
ref() { echo "https://example.org/firefox.tar.xz $1" >"$W/tools/firefox/firefox.ref"; }
ref "$(sha256sum <"$T/archive" | cut -d ' ' -f 1)"
firefox $'56 000\n22 503\n' && [ "$(tail -n 1 "$T/out")" = "$W/build/firefox/firefox/firefox" ] && [ "$(calls)" = 3 ] && [ "$(tr '\n' ' ' <"$T/waits")" = "10 30 " ]; ok "Firefox itself: a connection that is reset and a busy server are tried again" $?
firefox '' && [ "$(calls)" = 0 ]; ok "Firefox that is there is not fetched again" $?
ref "$(printf '%064d' 0)"
firefox $'6 000\n28 000\n6 000\n'; [ $? -eq 3 ] && [ "$(calls)" = 3 ] && grep -q NETWORK "$T/out"; ok "Firefox itself without a network in three tries: exit 3, and it says so" $?
firefox $'22 404\n'; [ $? -eq 1 ] && [ "$(calls)" = 1 ] && grep -q 'is gone (HTTP 404)' "$T/out" && ! grep -q NETWORK "$T/out"; ok "an address that is gone: no second try, and not called the network" $?
firefox ''; [ $? -eq 1 ] && ! grep -q NETWORK "$T/out" && [ ! -e "$W/build/firefox/firefox" ]; ok "another archive than the pinned one is not unpacked" $?

grep -v '^#' "$ROOT/tools/firefox/packages.txt" | LC_ALL=C sort -c 2>"$T/out" && grep -q '^libgtk-3-0t64=' "$ROOT/tools/firefox/packages.txt"; ok "packages.txt is sorted, as --list prints it" $?

[ "$fail" -eq 0 ] || { echo "fetch-firefox-test: $fail failed" >&2; exit 1; }
echo "fetch-firefox-test: ok"
