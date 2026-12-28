#!/usr/bin/env bash
# Tests of scripts/web-kit-cases.sh in made-up repositories, and of the sample it chooses
# (docs/adr/1728-*.md). Run by make test; no network, no compiler.
#
# usage: scripts/web-kit-cases-test.sh
set -uo pipefail

ROOT=$(cd "$(dirname "$0")/.." && pwd -P)
mkdir -p "$ROOT/build" || exit 2
T=$(mktemp -d "$ROOT/build/web-kit-cases-test.XXXXXX") || exit 2
trap 'rm -rf "$T"' EXIT
fail=0
ok() { # NAME STATUS
    if [ "$2" -eq 0 ]; then echo "ok   $1"; else echo "FAIL $1: $(head -n 5 "$T/out")"; fail=$((fail + 1)); fi
}
export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_SYSTEM=/dev/null GIT_AUTHOR_NAME=t GIT_AUTHOR_EMAIL=t@example.invalid \
    GIT_COMMITTER_NAME=t GIT_COMMITTER_EMAIL=t@example.invalid
unset GIT_DIR GIT_WORK_TREE

R=$T/repo
g() { git -C "$R" "$@" >/dev/null 2>&1; }
put() { mkdir -p "$(dirname "$R/$1")" && echo "$RANDOM$RANDOM" >>"$R/$1" && g add "$1"; }
merged() { # FILE...: HEAD is the merge of a branch that changes them, on a main that has moved on in a file of the kit
    rm -rf "$R" && mkdir -p "$R" && g init -b main && put README.md && g commit -m base && g checkout -b change || exit 2
    for f in "$@"; do put "$f"; done
    g commit -m change && g checkout main && put scripts/web-kit-other.mjs && g commit -m other && g merge --no-ff -m merge change || exit 2
}
says() { # all|sample EVENT TEXT NAME: the output, GITHUB_OUTPUT and the summary
    : >"$T/github" && : >"$T/summary"
    (cd "$R" && GITHUB_OUTPUT=$T/github GITHUB_STEP_SUMMARY=$T/summary "$ROOT/scripts/web-kit-cases.sh" "$2") >"$T/out" 2>&1 </dev/null &&
        [ "$(head -n 1 "$T/out")" = "option=--cases $1" ] && [ "$(cat "$T/github")" = "option=--cases $1" ] &&
        grep -qF "$3" "$T/out" && grep -qF "compared: **$1** (" "$T/summary" && grep -qF "$3" "$T/summary"
    ok "$4" $?
}

read -ra inputs <<<"$(sed -n '/^INPUTS=(/,/)$/p' "$ROOT/scripts/web-llvm.sh" | tr -d '()' | sed 's/^INPUTS=//' | paste -sd ' ')"
[ "${#inputs[@]}" -ge 6 ] && (cd "$ROOT" && ls "${inputs[@]}") >"$T/out" 2>&1
ok "the inputs of the compiler's build are read (${#inputs[@]})" $?
for f in "${inputs[@]}" tools/web-llvm/manifest.id scripts/web-kit.mjs scripts/web-kit.sh scripts/web-kit-test.mjs scripts/web-kit-sample.txt \
    scripts/web-llvm-node.mjs tools/web-run/build.mjs; do
    merged docs/x.md "$f"
    says all pull_request "changed: $f" "all cases for $f"
done
merged docs/x.md tools/web-run/page.mjs scripts/web-llvm-test.mjs scripts/web-run-test.sh conformance/x.bas xtools/web-run/build.mjs scripts/web-llvm-node-mjs
says sample pull_request "none of the 7 changed files" "the sample for other files, and for a change on main alone"
says sample push "none of the 7 changed files" "the same on main"
says all workflow_dispatch "started by hand" "all cases for a run started by hand"
g checkout -b straight HEAD^1
says all pull_request "not a merge" "all cases when the change is not known"
sed '/^INPUTS=(/,/)$/d' "$ROOT/scripts/web-llvm.sh" >"$T/web-llvm.sh" && cp "$ROOT/scripts/web-kit-cases.sh" "$T/" || exit 2
g checkout main
(cd "$R" && env -u GITHUB_OUTPUT -u GITHUB_STEP_SUMMARY "$T/web-kit-cases.sh" pull_request) >"$T/out" 2>&1 </dev/null && grep -qx 'option=--cases all' "$T/out"
ok "all cases when the inputs are not known" $?

grep -v -e '^#' -e '^$' "$ROOT/scripts/web-kit-sample.txt" >"$T/sample"
sort "$T/sample" | uniq -d >"$T/out"
while read -r name; do [ -f "$ROOT/conformance/$name.bas" ] || echo "no case $name"; done <"$T/sample" >>"$T/out"
[ ! -s "$T/out" ] && [ "$(wc -l <"$T/sample")" -ge 100 ]
ok "each case of the sample is there, once ($(wc -l <"$T/sample"))" $?
for name in fp_const_calls mk_nan math_extra_nan tostr_nan special_values; do grep -qx "$name" "$T/sample" || echo "without $name"; done >"$T/out"
[ ! -s "$T/out" ]
ok "the sample has the constant expressions and the NaNs" $?

[ "$fail" -eq 0 ] || { echo "web-kit-cases-test: $fail failed" >&2; exit 1; }
echo "web-kit-cases-test: ok"
