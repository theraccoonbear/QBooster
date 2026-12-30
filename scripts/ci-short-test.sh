#!/usr/bin/env bash
# Tests of scripts/ci-short.sh, its table scripts/ci-short.tsv and what ci.yml does with them
# (docs/adr/1870-*.md): only a draft pull request gets a short run, a job or a path that the table does
# not have never leaves anything out, and a short run cannot pass for a complete one.
set -uo pipefail

ROOT=$(cd "$(dirname "$0")/.." && pwd -P)
SHORT=$ROOT/scripts/ci-short.sh
TABLE=$ROOT/scripts/ci-short.tsv
CI=$ROOT/.github/workflows/ci.yml
T=$(mktemp -d)
trap 'rm -rf "$T"' EXIT
fail=0
check() { if [ "$2" -eq 0 ]; then echo "ok   $1"; else echo "FAIL $1"; fail=$((fail + 1)); fi; }
leave() { printf '%s\n' "$@" | "$SHORT" --leave 2>"$T/err"; }
# without jq, which the containers of some jobs do not have
left() { [[ $list = *"\"$1\""* ]]; } # JOB: whether $list has it
runs() { local job; for job in "$@"; do ! left "$job" || { echo "  $job is left out"; return 1; }; done; }

# the table
jobs=$(sed -n '/^jobs:/,$s/^  \([A-Za-z0-9_-]*\):.*/\1/p' "$CI" | sort)
[ -n "$jobs" ] && [ "$jobs" = "$(awk -F '\t' '$1 == "job" { print $2 }' "$TABLE" | sort)" ]
check "table: it has every job of ci.yml, once, and no other" $?
awk -F '\t' '/^#/ { next } NF != 3 || ($1 != "area" && $1 != "job") { bad = 1 }
    $1 == "area" { area[$2] } $1 == "job" { n = split($3, a, " "); for (i = 1; i <= n; i++) if (a[i] != "always" && !(a[i] in area)) bad = 1 }
    END { exit bad }' "$TABLE"
check "table: three columns, and every area that a job names" $?
[ "$(sed -n '/^jobs:/,$p' "$CI" | grep -c '^    needs:$')" -eq 1 ]; check "ci.yml: only the gate's needs are a block, which the script does not read" $?

# the short set
always='build-test sss-tests oracle-programs qb64pe-tests wasm changes gate sss-web-ref'
list=$(leave docs/adr/1.md) && runs $always; check "docs: the Linux build, SSS's tests, the oracle's programs and wasm run" $?
[ "$(tr ',' '\n' <<<"$list" | grep -c '"')" -eq $(($(wc -l <<<"$jobs") - $(wc -w <<<"$always"))) ]; check "docs: nothing else runs" $?
list=$(leave .github/workflows/ci.yml) && runs $always && left web && left windows; check "ci.yml: the short set, whose build-test has the tests of ci.yml" $?
list=$(leave compiler/src/emit.c) && runs $always && left web && left sdl2 && left windows; check "compiler: the same short set" $?
list=$(leave scripts/web-kit.sh) && runs web web-kit web-run web-ide web-firefox site pages pages-comment wasm-sss && left sdl2; check "page: its checks and its preview" $?
list=$(leave tools/web-ide/panel.mjs) && runs web-ide web-firefox site pages pages-comment web && left web-run; check "IDE: the IDE, and the preview with the web job that it needs" $?
for p in tools/firefox/firefox.ref tools/firefox/packages.txt scripts/fetch-firefox.sh scripts/fetch-firefox-libs.sh scripts/web-firefox-test.sh scripts/web-bidi.mjs; do
    list=$(leave "$p") && runs web-firefox && left sdl2; check "$p: the checks in Firefox" $?
done
list=$(leave runtime/snd/mix.c) && runs sdl2 host-driven-sdl2 web; check "sound: the device builds and the page" $?
list=$(leave runtime/backends/sdl2/main.c) && runs sdl2 sdl2-sss sss-game-sdl2 host-driven-sdl2; check "sdl2: its jobs" $?
for p in scripts/xshot.c scripts/xinject.c scripts/window-text-test.sh scripts/dialog-test.sh scripts/clipboard-test.sh scripts/pad-test.sh scripts/end-wait-test.sh; do
    list=$(leave "$p") && runs sdl2 && left ios && left windows; check "$p: the sdl2 job, which runs it" $?
done
list=$(leave scripts/single-binary-check.sh) && runs windows steamdeck sdl2-macos && left sdl2; check "single-binary-check.sh: the three systems that run it" $?
list=$(leave scripts/dialog-lib.sh) && runs sdl2 sdl2-macos; check "dialog-lib.sh: both tests that read it" $?
list=$(leave scripts/fetch-qemu.sh scripts/native-app-lib.sh) && runs vita-newlib wiiu-newlib switch vita-native && left sdl2; check "fetch-qemu.sh, native-app-lib.sh: the consoles that use them" $?
list=$(leave scripts/lock-test.sh scripts/oracle-programs.sh scripts/qb64pe-tests-lib.sh) && left sdl2 && left web; check "what only the short set runs calls for no other job" $?
list=$(leave scripts/windows-sss.sh) && runs windows http-windows; check "Windows: its jobs" $?
runs sss-http; check "a job comes with the job that it needs" $?
list=$(leave scripts/ios-run.sh) && runs ios macos sdl2-macos sss-http; check "Apple: its jobs, with sss-http" $?
list=$(leave tools/wiiu/devkitppc.ref scripts/switch-nro.sh scripts/vita-vpk.sh) && runs wiiu wiiu-newlib switch switch-newlib vita vita-native vita-newlib; check "consoles: their jobs, several areas at once" $?

# whatever is unknown runs
for p in .github/workflows/sss-web.yml .github/actions/sss/action.yml Makefile sss.ref runtime/platform.h tools/container/Containerfile scripts/dev.sh scripts/conformance.sh scripts/cc-program.sh a-new-file; do
    ! leave docs/a.md "$p" >"$T/out" && [ ! -s "$T/out" ] && grep -qF "no area has $p" "$T/err"
    check "$p, which the table does not know, runs every job" $?
done
! leave '' >/dev/null; check "no changed path runs every job" $?
{ cat "$CI"; printf '\n  a-new-job:\n    needs: changes\n'; } >"$T/ci.yml"
list=$(CI_SHORT_WORKFLOW=$T/ci.yml leave docs/a.md) && runs a-new-job && left web; check "a job that is not in the table runs" $?
! CI_SHORT_TABLE=$T/none leave docs/a.md >/dev/null 2>&1; check "a table that cannot be read runs every job" $?

# the decision
R=$T/repo
g() { git -C "$R" "$@" >/dev/null 2>&1; }
git init -q "$R"
g config user.email t@example.invalid; g config user.name t; g checkout -q -b main
mkdir -p "$R/docs"; echo a >"$R/docs/a.md"; echo 'all: this and that' >"$R/Makefile"; g add docs/a.md Makefile; g commit -q -m base
g checkout -q -b docs; echo b >"$R/docs/a.md"; g commit -q -a -m docs
g checkout -q -b renamed main; g mv Makefile docs/make.md; g commit -q -m renamed
g checkout -q main; g commit -q --allow-empty -m moved
says() { # BRANCH EVENT DRAFT
    g checkout -q --detach main
    [ "$1" = main ] || g merge -q --no-ff --no-edit "$1"
    (cd "$R" && "$SHORT" "$2" "$3") </dev/null >"$T/out" 2>"$T/err"
}
is_full() { [ "$(cat "$T/out")" = "$(printf 'short=false\nleave=[]')" ]; }
says docs pull_request true; grep -qx short=true "$T/out" && grep -q '^leave=\[.*"web"' "$T/out"; check "a draft gets a short run" $?
says docs pull_request false; is_full; check "a pull request that is ready for review gets every job" $?
says docs pull_request ''; is_full; check "so does one whose state is unknown" $?
says docs push true; is_full; check "so does any other event" $?
says main pull_request true; is_full; check "so does a checkout that is no merge commit" $?
g checkout -q --detach docs
(cd "$R" && "$SHORT" pull_request true) </dev/null >"$T/out" 2>"$T/err"
is_full && grep -q "no merge commit" "$T/err"; check "so does a commit that is no merge, though its change is known" $?
mkdir -p "$T/bin"
printf '#!/bin/sh\n[ "$1" != diff ] || { echo docs/a.md; exit 128; }\nexec "%s" "$@"\n' "$(command -v git)" >"$T/bin/git"
chmod +x "$T/bin/git"
g checkout -q --detach main; g merge -q --no-ff --no-edit docs
(cd "$R" && PATH=$T/bin:$PATH "$SHORT" pull_request true) </dev/null >"$T/out" 2>"$T/err"
is_full && grep -q "git diff failed" "$T/err"; check "so does a diff that fails half-way" $?
says renamed pull_request true; is_full; check "a file that is moved counts with its old path too" $?

# ci.yml
job() { awk -v job="$1:" '/^  [a-z0-9-]+:$/ { on = $1 == job } on' "$CI"; }
job gate | grep -qxF "    name: \${{ needs.changes.outputs.mode == 'short' && 'Short run passes' || 'All checks pass' }}"
check "ci.yml: the gate of a short run has another name" $?
job changes | grep -qxF "      mode: \${{ steps.short.outputs.short == 'true' && 'short' || steps.reuse.outputs.mode }}" &&
    job changes | grep -qxF "      reuse: \${{ steps.short.outputs.short == 'true' && steps.short.outputs.leave || steps.reuse.outputs.reuse }}"
check "ci.yml: jobs are left out by the table only in the mode short" $?
grep -qxF "    types: [opened, synchronize, reopened, ready_for_review]" "$CI"; check "ci.yml: ready for review starts a run on the same head" $?
[ "$(grep 'always()' "$CI")" = "    if: always() && needs.changes.outputs.mode != 'site'" ]; check "ci.yml: only the gate runs on after a cancel, which the next run waits for" $?
job wasm | grep -c "needs.changes.outputs.mode == 'short' && " | grep -qx 3; check "ci.yml: only a short run has one wasm part" $?
gate() { "$ROOT/scripts/ci-gate.sh" "$@" >"$T/out"; }
gate --reused '["web"]' --mode short build-test=success web=skipped && grep -q "left out" "$T/out" && ! grep -q "All checks passed" "$T/out"
check "gate: a short run says that it is one" $?
! gate --reused '["web"]' --mode short build-test=skipped web=skipped; check "gate: a skipped job that was not left out fails there too" $?
gate --reused '["web"]' --mode reuse web=skipped && grep -q "earlier run" "$T/out" && job gate | grep -qxF "          --mode '\${{ needs.changes.outputs.mode }}'"; check "gate: it is told the mode, and any other is not called short" $?

gate --mode '' build-test=success 2>"$T/err"; [ $? -eq 2 ] && grep -q "'' is no mode" "$T/err"; check "gate: an empty mode is an error" $?
gate --mode other build-test=success 2>"$T/err"; [ $? -eq 2 ] && grep -q "'other' is no mode" "$T/err"; check "gate: so is an unknown one" $?
gate --mode build-test=failure web=success 2>"$T/err"; [ $? -eq 2 ] && grep -q "'build-test=failure' is no mode" "$T/err"; check "gate: a job's result is not taken for the mode" $?

[ "$fail" -eq 0 ] || { echo "$fail ci-short test(s) failed"; exit 1; }
echo "all ci-short tests passed"
