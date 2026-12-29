#!/bin/sh
# Generate docs/coverage.md: qb64pe's keywords against qbooster (ADR-1317).
#
# Usage: scripts/coverage.sh [--check|--full|--recite] [QB64PE_SOURCE_DIR]
#
# The committed file has only what changes with the keyword itself, so that two
# branches that add cases do not conflict in it (#707): no numbers of cases, no
# totals, and a cited case that stays while it exists and uses the keyword.
#   --check   change nothing; exit non-zero and print a diff when the committed
#             file is stale: a wrong or missing row, or a cited case that does
#             not exist or does not use the keyword (CI: the job build-test)
#   --full    print the table with the numbers of cases and the totals, each
#             keyword with the case where it is densest; write no file
#   --recite  write the file with every cited case chosen again
#
# The keyword list is qb64pe's own: every name in the IDE keyword table
# (source/subs_functions/syntax_highlighter_list.bas: metacommands, QB64
# keywords, QuickBASIC keywords, the OpenGL bindings). Whether a name is a
# function, a statement or both comes from source/subs_functions/subs_functions.bas;
# a name in neither of those is a keyword qb64pe.bas parses itself (a
# statement or a clause word). The qb64pe version comes from
# source/global/version.bas. QB64PE_SOURCE_DIR defaults to the source/
# directory of the qb64pe install: $QB64PE (or qb64pe on PATH), resolved.
#
# For each keyword, scripts/coverage-probes.tsv gives an area and a probe
# program (the _GL names need none: each is probed as a statement). The probe
# is translated with build/qbooster (run make first): it is accepted or
# rejected with qbooster's message. The class:
#   excluded            the _GL names, and lines of the TSV so marked (ADR-1317)
#   platform-limited    lines of the TSV so marked: what a target can do differs;
#                       the row links to its entry in docs/platforms.md
#                       (ADR-1343), an anchor kw-NAME (NAME in lower case
#                       without _, $ or other punctuation)
#   wrong               lines of the TSV so marked (a probe whose qb64pe output
#                       differs), or a probe qbooster accepts by making the
#                       keyword an implicit variable or array (#272)
#   missing             qbooster rejects the probe, or the keyword appears only
#                       in conformance/failfast/ or conformance/pending/ cases
#   supported           the keyword appears, outside strings, comments and DATA
#                       items and not inside a dotted name (c.pos), in a
#                       conformance/*.bas case (cited: the committed file's
#                       case, else the one where it is densest)
#   untested            accepted, but no conformance case uses it
# Tokens are those of scripts/bas-tokens.awk. A last section gives, for each
# oracle program (ADR-1345), the classes of the keywords its entries use, from
# conformance/oracle-programs/NAME/keywords.txt (scripts/oracle-programs.sh
# --keywords).
#
# Every mode fails when the TSV and qb64pe's list disagree (a keyword without a
# probe, or a probe for a name qb64pe does not list), and when a
# platform-limited keyword has no anchor in docs/platforms.md.

set -u

ROOT=$(cd "$(dirname "$0")/.." && pwd -P)
OUT=$ROOT/docs/coverage.md
PROBES=$ROOT/scripts/coverage-probes.tsv
PLATFORMS=$ROOT/docs/platforms.md
QBOOSTER=$ROOT/build/qbooster

mode=write
case ${1:-} in
--check | --full | --recite)
    mode=${1#--}
    shift
    ;;
esac
case ${1:-} in
-*)
    echo "usage: scripts/coverage.sh [--check|--full|--recite] [QB64PE_SOURCE_DIR]" >&2
    exit 2
    ;;
esac

SRC=${1:-}
if [ -z "$SRC" ]; then
    qb=${QB64PE:-$(command -v qb64pe || true)}
    if [ -z "$qb" ]; then
        echo "coverage: qb64pe not found; give its source directory or set QB64PE" >&2
        exit 1
    fi
    SRC=$(dirname "$(readlink -f "$qb")")/source
fi
HL=$SRC/subs_functions/syntax_highlighter_list.bas
SF=$SRC/subs_functions/subs_functions.bas
VER=$SRC/global/version.bas
for f in "$HL" "$SF" "$VER"; do
    if [ ! -f "$f" ]; then
        echo "coverage: $f not found" >&2
        exit 1
    fi
done
if [ ! -x "$QBOOSTER" ]; then
    echo "coverage: $QBOOSTER not found; run make" >&2
    exit 1
fi

T=$(mktemp -d) || exit 1
trap 'rm -rf "$T"' EXIT

version=$(sed -n 's/^Version\$ = "\(.*\)".*/\1/p' "$VER" | tr -d '\r')

# Keywords: NAME per line.
tr -d '\r' <"$HL" | grep -o '"[^"]*"' | tr -d '"' | tr '@' '\n' | grep -v '^$' | LC_ALL=C sort -u >"$T/kw"

# Functions and statements: NAME TAB function|statement|function, statement.
tr -d '\r' <"$SF" | awk '
    /^[ \t]*clearid/ { n = ""; mh = ""; sf = "" }
    {
        line = $0
        while (match(line, /id\.(n|musthave|subfunc) = [^:]*/)) {
            s = substr(line, RSTART, RLENGTH)
            line = substr(line, RSTART + RLENGTH)
            split(s, a, " = ")
            v = a[2]
            gsub(/"/, "", v)
            sub(/[ \t]*\047.*$/, "", v)
            gsub(/[ \t]+$/, "", v)
            if (a[1] == "id.n") n = v
            else if (a[1] == "id.musthave") mh = v
            else sf = v
        }
        if ($0 ~ /regid/ && n != "") {
            k = toupper(n) mh
            f = (sf == 1) ? "function" : "statement"
            if (!(k in kind)) { kind[k] = f; order[++m] = k }
            else if (kind[k] != f) kind[k] = "function, statement"
        }
    }
    END { for (i = 1; i <= m; i++) print order[i] "\t" kind[order[i]] }
' >"$T/kinds"

# The TSV: KEYWORD TAB AREA TAB PROBE TAB CLASS TAB NOTE, comments dropped.
grep -v '^#' "$PROBES" | grep -v '^$' >"$T/probes"
if ! awk -F'\t' '
    NF < 3 || NF > 5 { printf "coverage: %s: %d fields, not 3 to 5\n", $1, NF; bad = 1 }
    $4 != "" && $4 !~ /^(excluded|platform-limited|wrong|untested)$/ { printf "coverage: %s: unknown class %s\n", $1, $4; bad = 1 }
    END { exit bad }
' "$T/probes" >&2; then
    exit 1
fi
cut -f1 "$T/probes" | LC_ALL=C sort >"$T/probed"
if [ -n "$(LC_ALL=C uniq -d "$T/probed")" ]; then
    echo "coverage: keywords listed twice in scripts/coverage-probes.tsv:" >&2
    LC_ALL=C uniq -d "$T/probed" >&2
    exit 1
fi
grep -v '^_GL' "$T/kw" >"$T/kw_nongl"
LC_ALL=C comm -23 "$T/kw_nongl" "$T/probed" >"$T/noprobe"
LC_ALL=C comm -13 "$T/kw_nongl" "$T/probed" >"$T/unknown"
if [ -s "$T/noprobe" ] || [ -s "$T/unknown" ]; then
    [ -s "$T/noprobe" ] && { echo "coverage: qb64pe keywords without a probe:" >&2; cat "$T/noprobe" >&2; }
    [ -s "$T/unknown" ] && { echo "coverage: probes for names qb64pe does not list:" >&2; cat "$T/unknown" >&2; }
    exit 1
fi

# Every platform-limited keyword has its anchor in docs/platforms.md.
grep -o 'id="kw-[a-z0-9]*"' "$PLATFORMS" 2>/dev/null | sed 's/^id="//; s/"$//' >"$T/platids"
awk -F'\t' -v idsf="$T/platids" '
    BEGIN { while ((getline l < idsf) > 0) id[l] = 1 }
    $4 == "platform-limited" {
        s = tolower($1); gsub(/[^a-z0-9]/, "", s)
        if (!(("kw-" s) in id)) { printf "coverage: %s: no anchor kw-%s in docs/platforms.md\n", $1, s; bad = 1 }
    }
    END { exit bad }
' "$T/probes" >&2 || exit 1

# Probe results: KEYWORD TAB accepted|rejected|implicit TAB message.
mkdir "$T/p"
: >"$T/p/a.txt"
: >"$T/p/x.bi"
{
    awk -F'\t' '{ print $1 "\t" $3 }' "$T/probes"
    grep '^_GL' "$T/kw" | awk '{ print $1 "\t" $1 }'
} >"$T/progs"
i=0
while IFS="$(printf '\t')" read -r name prog; do
    i=$((i + 1))
    printf '%s\n' "$prog" | awk '{ gsub(/\\n/, "\n"); print }' >"$T/p/probe.bas"
    rm -f "$T/p/probe.c"
    msg=$(cd "$T/p" && timeout 20 "$QBOOSTER" probe.bas -o probe.c </dev/null 2>&1 | head -n 1)
    if [ -f "$T/p/probe.c" ] && [ -z "$msg" ]; then
        stem=$(printf '%s' "$name" | sed 's/[$]$//')
        if grep -q "A*V_${stem}_" "$T/p/probe.c"; then
            printf '%s\taccepted-implicit\t\n' "$name"
        else
            printf '%s\taccepted\t\n' "$name"
        fi
    else
        msg=$(printf '%s' "$msg" | sed 's/^probe\.bas:[0-9]*: error: //')
        printf '%s\trejected\t%s\n' "$name" "$msg"
    fi
done <"$T/progs" >"$T/results"

# Uses in conformance cases: KEYWORD TAB case|failfast|pending TAB FILE TAB COUNT TAB TOKENS.
(
    cd "$ROOT" || exit 1
    for f in conformance/*.bas conformance/failfast/*.bas conformance/pending/*.bas; do
        [ -e "$f" ] && printf '%s\n' "$f"
    done
) | while read -r f; do
    case $f in
    conformance/failfast/*) k=failfast ;;
    conformance/pending/*) k=pending ;;
    *) k=case ;;
    esac
    tr -d '\r' <"$ROOT/$f" | awk -f "$ROOT/scripts/bas-tokens.awk" | awk -v file="$f" -v kind="$k" -v kwfile="$T/kw" '
        BEGIN { while ((getline w < kwfile) > 0) kw[w] = 1 }
        { total++; if ($0 in kw) cnt[$0]++ }
        END { for (w in cnt) print w "\t" kind "\t" file "\t" cnt[w] "\t" total }
    '
done >"$T/uses"

# Keywords of the oracle programs (ADR-1345): NAME TAB COMMIT TAB KEYWORD.
for f in "$ROOT"/conformance/oracle-programs/*/keywords.txt; do
    [ -f "$f" ] || continue
    n=$(basename "$(dirname "$f")")
    c=$(sed -n 's/^# commit: //p' "$f")
    grep -v '^#' "$f" | awk -v n="$n" -v c="$c" '{ print n "\t" c "\t" $0 }'
done >"$T/oracle"

# Cases the committed file cites in the Evidence column: KEYWORD TAB FILE.
: >"$T/cited"
if [ "$mode" != full ] && [ "$mode" != recite ] && [ -f "$OUT" ]; then
    awk '/^\| `/ {
        split($0, c, / \| /)
        if (match(c[4], /\(\.\.\/conformance\/[^)]*\.bas\)/))
            print substr(c[1], 4, length(c[1]) - 4) "\t" substr(c[4], RSTART + 4, RLENGTH - 5)
    }' "$OUT" >"$T/cited"
fi

# The report.
awk -F'\t' -v version="$version" -v full="$([ "$mode" = full ] && echo 1)" -v citedf="$T/cited" \
    -v kindsf="$T/kinds" -v probesf="$T/probes" -v resultsf="$T/results" -v usesf="$T/uses" -v kwf="$T/kw" \
    -v oraclef="$T/oracle" '
function esc(s) { gsub(/\|/, "\\|", s); return s }
function platlink(w,    s) { s = tolower(w); gsub(/[^a-z0-9]/, "", s); return "[platform-limited](platforms.md#kw-" s ")" }
BEGIN {
    while ((getline l < kindsf) > 0) { split(l, p, "\t"); kind[p[1]] = p[2] }
    while ((getline l < probesf) > 0) {
        split(l, p, "\t")
        area[p[1]] = p[2]; oclass[p[1]] = p[4]; note[p[1]] = p[5]
    }
    while ((getline l < resultsf) > 0) {
        split(l, p, "\t")
        res[p[1]] = p[2]; msg[p[1]] = p[3]
    }
    while ((getline l < usesf) > 0) {
        split(l, p, "\t")
        w = p[1]
        used[w, p[3]] = p[2]
        if (p[2] == "case") {
            ncase[w]++
            d = p[4] / p[5]
            if (!(w in best) || d > bestd[w] || (d == bestd[w] && p[3] < best[w])) { best[w] = p[3]; bestd[w] = d }
        } else if (p[2] == "failfast") ff[w] = p[3]
        else pend[w] = p[3]
    }
    while ((getline l < citedf) > 0) {
        split(l, p, "\t")
        w = p[1]
        if (!((w, p[2]) in used)) continue
        if (used[w, p[2]] == "case") best[w] = p[2]
        else if (used[w, p[2]] == "failfast") ff[w] = p[2]
        else pend[w] = p[2]
    }
    nareas = split("core meta console file string math system error gfx image window input sound mem net legacy excluded", areas, " ")
    title["core"] = "Language core: declarations, types, control flow, operators, procedures"
    title["meta"] = "Metacommands"
    title["console"] = "Console and text I/O"
    title["file"] = "Files and directories"
    title["string"] = "Strings and conversions"
    title["math"] = "Math and numeric conversion"
    title["system"] = "Program, environment, time"
    title["error"] = "Error handling and event trapping"
    title["gfx"] = "Graphics"
    title["image"] = "Images and fonts"
    title["window"] = "Window, desktop, dialogs, clipboard"
    title["input"] = "Keyboard, mouse, game controllers"
    title["sound"] = "Sound"
    title["mem"] = "Memory (_MEM)"
    title["net"] = "Networking"
    title["legacy"] = "Legacy DOS and hardware"
    title["excluded"] = "Excluded: OpenGL and native library bindings (ADR-1317)"
    nclasses = split("supported untested missing wrong platform-limited excluded", classes, " ")
    while ((getline w < kwf) > 0) {
        if (w ~ /^_GL/) { gl[++ngl] = w; a = "excluded"; c = "excluded"
            if (res[w] == "rejected" && msg[w] ~ /ADR-1317/) glrej++
            else glacc[++nglacc] = w
        } else {
            a = area[w]
            if (oclass[w] != "") c = oclass[w]
            else if (res[w] == "rejected") c = "missing"
            else if (res[w] == "accepted-implicit") c = "wrong"
            else if (w in best) c = "supported"
            else if ((w in ff) || (w in pend)) c = "missing"
            else c = "untested"
            row[a, ++nrow[a]] = w
        }
        cls[w] = c; count[a, c]++; count[a, "all"]++; tot[c]++; tot["all"]++
        if (c == "platform-limited" && res[w] != "rejected") placc++
    }
    print "# QB64-PE coverage"
    print ""
    print "<!-- Generated by scripts/coverage.sh from scripts/coverage-probes.tsv; do not edit. -->"
    print ""
    print "Every keyword of qb64pe " version " (its IDE keyword table, `source/subs_functions/syntax_highlighter_list.bas`) against qbooster. The decisions behind the classes are in [ADR-1317](adr/1317-exclude-opengl-and-native-library-bindings.md); the gaps are tracked under milestone M6. Regenerate with `make && scripts/coverage.sh`; `scripts/coverage.sh --check` reports a stale file, and `scripts/coverage.sh --full` prints the table with the number of cases of each keyword and the totals."
    print ""
    print "A keyword is one row however many forms it has: a row marked supported has at least one form that a qb64pe-blessed case exercises, not every form. A citation is a token match outside strings, comments and DATA items, so a case that uses the name for something else (a TYPE field called `pos`) is cited too. The cited case is one of those that use the keyword, and it stays while it does. The probe of each row is in `scripts/coverage-probes.tsv`."
    print ""
    print "| Class | Meaning |"
    print "|---|---|"
    print "| supported | qbooster translates the probe, and a conformance case (cited) uses the keyword |"
    print "| untested | qbooster translates the probe, but no conformance case uses the keyword |"
    print "| missing | qbooster rejects the probe (its message is given), or only a fail-fast or pending case uses the keyword |"
    print "| wrong | qbooster translates the probe but the result differs from qb64pe: the keyword becomes an implicit variable or array, or a probe compiled with both gives different output (the note says which) |"
    print "| platform-limited | depends on what the target can do (desktop, browser, libretro, mobile); the note says what, and the class links to the per-target behaviour in [platforms.md](platforms.md) (ADR-1343) |"
    print "| excluded | not supported by decision (ADR-1317) |"
    print ""
    print (full ? "## Summary" : "## Areas")
    print ""
    if (!full) for (i = 1; i <= nareas; i++) print "- [" title[areas[i]] "](#" areas[i] ")"
    else {
        hdr = "| Area |"; sep = "|---|"
        for (j = 1; j <= nclasses; j++) { hdr = hdr " " classes[j] " |"; sep = sep "---:|" }
        print hdr " total |"
        print sep "---:|"
        for (i = 1; i <= nareas; i++) {
            a = areas[i]; line = "| [" title[a] "](#" a ") |"
            for (j = 1; j <= nclasses; j++) line = line " " (count[a, classes[j]] + 0) " |"
            print line " " (count[a, "all"] + 0) " |"
        }
        line = "| **All** |"
        for (j = 1; j <= nclasses; j++) line = line " **" (tot[classes[j]] + 0) "** |"
        print line " **" tot["all"] "** |"
    }
    print ""
    print (full ? "Of the " (tot["platform-limited"] + 0) " platform-limited keywords, qbooster translates the probe of " (placc + 0) " today; the class" : "The class platform-limited") " records what each target can offer, not what qbooster implements. What each target does with these keywords is decided in [ADR-1343](adr/1343-platform-limited-features-follow-qb64pe-on-linux.md) and listed in [platforms.md](platforms.md)."
    for (i = 1; i <= nareas; i++) {
        a = areas[i]
        print ""
        print "<a id=\"" a "\"></a>"
        print "## " title[a]
        print ""
        if (nrow[a]) {
            print "| Keyword | Kind | Class | Evidence | Note |"
            print "|---|---|---|---|---|"
            for (j = 1; j <= nrow[a]; j++) {
                w = row[a, j]
                k = (w ~ /^\$/) ? "metacommand" : ((w in kind) ? kind[w] : "keyword")
                ev = ""
                if (w in best) ev = "[" substr(best[w], 13) "](../" best[w] ")" (full && ncase[w] > 1 ? " (+" (ncase[w] - 1) ")" : "")
                else if (w in ff) ev = "fails fast: [" substr(ff[w], 13) "](../" ff[w] ")"
                else if (w in pend) ev = "pending: [" substr(pend[w], 13) "](../" pend[w] ")"
                if (res[w] == "rejected") ev = (ev != "" ? ev "; " : "") "rejected: " msg[w]
                else if (res[w] == "accepted-implicit") ev = (ev != "" ? ev "; " : "") "implicit variable or array"
                print "| `" esc(w) "` | " k " | " (cls[w] == "platform-limited" ? platlink(w) : cls[w]) " | " esc(ev) " | " esc(note[w]) " |"
            }
        }
        if (a == "excluded") {
            print ""
            print "The " ngl " OpenGL names (`_GL*`, from qb64pe'"'"'s OpenGL line of the keyword table; `_GLRENDER` included) are all excluded. Used as a statement, " (glrej + 0) " of them get the ADR-1317 diagnostic" (nglacc ? "; qbooster accepts: " : ".")
            if (nglacc) { s = ""; for (j = 1; j <= nglacc; j++) s = s (j > 1 ? ", " : "") "`" glacc[j] "`"; print s "." }
            print ""
            s = ""
            for (j = 1; j <= ngl; j++) s = s (j > 1 ? ", " : "") "`" gl[j] "`"
            print "<details><summary>The " ngl " OpenGL names</summary>"
            print ""
            print s
            print ""
            print "</details>"
        }
    }
    no = 0
    while ((getline l < oraclef) > 0) {
        split(l, p, "\t")
        if (!(p[1] in ocommit)) { oname[++no] = p[1]; ocommit[p[1]] = p[2] }
        c = (p[3] in cls) ? cls[p[3]] : "not a keyword"
        olist[p[1], c] = olist[p[1], c] (olist[p[1], c] != "" ? ", " : "") "`" esc(p[3]) "`"
        ocount[p[1], c]++
    }
    if (no) {
        print ""
        print "<a id=\"oracle\"></a>"
        print "## Oracle programs"
        print ""
        print "The keywords that each oracle program besides SSS ([ADR-1345](adr/1345-further-oracle-programs.md)) uses in the sources of its entries, by class: a token match as above, from `conformance/oracle-programs/NAME/keywords.txt` (`scripts/oracle-programs.sh --keywords`). Which entries pass is in `conformance/oracle-passing.txt`."
        for (i = 1; i <= no; i++) {
            n = oname[i]
            print ""
            print "### " n " (" substr(ocommit[n], 1, 12) ")"
            print ""
            print (full ? "| Class | Count | Keywords |" : "| Class | Keywords |")
            print (full ? "|---|---:|---|" : "|---|---|")
            for (j = 1; j <= nclasses; j++)
                if (ocount[n, classes[j]]) print "| " classes[j] " | " (full ? ocount[n, classes[j]] " | " : "") olist[n, classes[j]] " |"
        }
    }
}' </dev/null >"$T/new" || exit 1

if [ "$mode" = full ]; then
    cat "$T/new"
    exit 0
fi
if [ "$mode" = check ]; then
    if ! diff -u "$OUT" "$T/new"; then
        echo "coverage: docs/coverage.md is stale; run scripts/coverage.sh" >&2
        exit 1
    fi
    exit 0
fi
cat "$T/new" >"$OUT"
