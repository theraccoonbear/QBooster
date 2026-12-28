#!/usr/bin/env bash
# Tests of scripts/sss-pin.sh that need no network and no container: its argument
# validation (every case fails before anything is touched), and the citation and
# history-line functions on fixture files. The history lines that name older pins
# must stay as they are; a citation that is missing or occurs twice fails.
set -uo pipefail

ROOT=$(cd "$(dirname "$0")/.." && pwd -P)
SCRIPT=$ROOT/scripts/sss-pin.sh
T=$(mktemp -d)
trap 'rm -rf "$T"' EXIT
fail=0
check() { if [ "$2" = "$3" ]; then :; else echo "sss-pin-test: $1: got '$2', want '$3'"; fail=1; fi; }

OLD=1111111111111111111111111111111111111111
NEW=2222222222222222222222222222222222222222
PAST=3333333333333333333333333333333333333333

# argument validation, run in the real tree: each exits 2 with a message and changes nothing
before=$(git -C "$ROOT" status --porcelain --untracked-files=no | wc -l)
run() { timeout 60 "$SCRIPT" "$@" </dev/null 2>&1; }
for args in "" "abc" "${NEW^^}" "${NEW}0" "--bogus $NEW" "--issue x $NEW" "--note" "$NEW $NEW"; do
    # shellcheck disable=SC2086
    out=$(run $args); st=$?
    check "args '$args' exit" "$st" 2
    case $out in *sss-pin:*) ;; *) echo "sss-pin-test: args '$args': no message: $out"; fail=1 ;; esac
done
cur=$(grep -v '^#' "$ROOT/sss.ref" | tr -d '[:space:]')
out=$(run "$cur"); st=$?
check "current pin exit" "$st" 2
case $out in *"already pins"*) ;; *) echo "sss-pin-test: current pin: $out"; fail=1 ;; esac
check "tree untouched" "$(git -C "$ROOT" status --porcelain --untracked-files=no | wc -l)" "$before"

# every citation is in the real tree, once, with the current pin
(
    # shellcheck disable=SC1090
    source "$SCRIPT"
    for c in "${CITATIONS[@]}"; do
        text=${c#*|}
        n=$(grep -oF -- "${text//@/$cur}" "$(file_of "${c%%|*}")" | wc -l)
        [ "$n" -eq 1 ] || { echo "sss-pin-test: ${c%%|*} cites the current pin $n times, not once: $text"; exit 1; }
    done
) || fail=1

# the functions, on a fixture tree
mkdir -p "$T/docs/adr" "$T/apps"
printf '%s\n' "$OLD" >"$T/sss.ref"
cat >"$T/THIRD_PARTY_NOTICES.md" <<EOF
| SSS program | pinned by \`sss.ref\` (\`$OLD\`) | GPL-3.0 | \`sss.ref\` |
EOF
cat >"$T/apps/apps.json" <<EOF
"url": "https://github.com/theraccoonbear/Super-Spaceguy-Shooter/blob/$OLD/LICENSE"
"url": "https://example.org/other/blob/$PAST/LICENSE"
EOF
cat >"$T/docs/adr/1056-pads.md" <<EOF
SSS reads a pad (\`input.bas\`), at pinned commit \`$OLD\`. It picks the last device.
EOF
cat >"$T/docs/adr/1062-host.md" <<EOF
- SSS sites: \`git grep\` at \`$OLD\` for \`_DISPLAY\`.
- Measured at \`$PAST\` the loop took 3 ms.
EOF
cat >"$T/docs/adr/1049-harness.md" <<EOF
- Re-bless for the pin $PAST (earlier), in the container: "blessed 7 files".
- A copy of the SSS checkout with a changed golden.
EOF
cat >"$T/docs/adr/1053-audio.md" <<EOF
- Re-bless for the pin $PAST (earlier), in the container: "blessed 44 files".
- Evidence line.
EOF
for f in 1049-harness 1053-audio; do cp "$T/docs/adr/$f.md" "$T/$f.orig"; done

(
    # shellcheck disable=SC1090
    source "$SCRIPT"
    ROOT=$T
    move_citations "$OLD" "$NEW"
    add_history_line "$T/docs/adr/1049-harness.md" "- Re-bless for the pin $NEW (#1), in the container: \"blessed 7 files\"."
    add_history_line "$T/docs/adr/1053-audio.md" "- Re-bless for the pin $NEW (#1), in the container: \"blessed 44 files\"."
) || { echo "sss-pin-test: the functions failed"; fail=1; }

check "sss.ref" "$(cat "$T/sss.ref")" "$NEW"
check "notices" "$(cat "$T/THIRD_PARTY_NOTICES.md")" "| SSS program | pinned by \`sss.ref\` (\`$NEW\`) | GPL-3.0 | \`sss.ref\` |"
check "apps.json" "$(cat "$T/apps/apps.json")" "\"url\": \"https://github.com/theraccoonbear/Super-Spaceguy-Shooter/blob/$NEW/LICENSE\"
\"url\": \"https://example.org/other/blob/$PAST/LICENSE\""
check "adr 1056" "$(cat "$T/docs/adr/1056-pads.md")" "SSS reads a pad (\`input.bas\`), at pinned commit \`$NEW\`. It picks the last device."
check "adr 1062" "$(cat "$T/docs/adr/1062-host.md")" "- SSS sites: \`git grep\` at \`$NEW\` for \`_DISPLAY\`.
- Measured at \`$PAST\` the loop took 3 ms."
check "adr 1049" "$(cat "$T/docs/adr/1049-harness.md")" "- Re-bless for the pin $PAST (earlier), in the container: \"blessed 7 files\".
- Re-bless for the pin $NEW (#1), in the container: \"blessed 7 files\".
- A copy of the SSS checkout with a changed golden."
check "adr 1053" "$(cat "$T/docs/adr/1053-audio.md")" "- Re-bless for the pin $PAST (earlier), in the container: \"blessed 44 files\".
- Re-bless for the pin $NEW (#1), in the container: \"blessed 44 files\".
- Evidence line."
check "old pin left only in history" "$(grep -rlF "$OLD" "$T" | wc -l)" 0

# a citation that is missing, or occurs twice, fails and the other files stay
mkdir -p "$T/bad/docs/adr"
cp "$T/sss.ref" "$T/bad/sss.ref"
printf 'no citation here\n' >"$T/bad/THIRD_PARTY_NOTICES.md"
out=$( (source "$SCRIPT"; ROOT=$T/bad; move_citations "$NEW" "$OLD") 2>&1); st=$?
check "missing citation exit" "$st" 2
case $out in *"no occurrence"*) ;; *) echo "sss-pin-test: missing citation: $out"; fail=1 ;; esac
cp "$T/sss.ref" "$T/bad/sss.ref"
printf 'pinned by `sss.ref` (`%s`) and pinned by `sss.ref` (`%s`)\n' "$NEW" "$NEW" >"$T/bad/THIRD_PARTY_NOTICES.md"
out=$( (source "$SCRIPT"; ROOT=$T/bad; move_citations "$NEW" "$OLD") 2>&1); st=$?
check "doubled citation exit" "$st" 2
case $out in *"more than one"*) ;; *) echo "sss-pin-test: doubled citation: $out"; fail=1 ;; esac

# no history line to follow
printf 'nothing\n' >"$T/bad/h.md"
out=$( (source "$SCRIPT"; add_history_line "$T/bad/h.md" x) 2>&1); st=$?
check "no history line exit" "$st" 2

if [ "$fail" -eq 0 ]; then echo "sss-pin-test: ok"; fi
exit "$fail"
