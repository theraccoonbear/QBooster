#!/usr/bin/env bash
# Print build/sss-tests/results.tsv as a markdown table (for $GITHUB_STEP_SUMMARY).
set -euo pipefail
f=${1:-build/sss-tests/results.tsv}
echo "### SSS console tests"
echo
echo "| test | status | first diagnostic |"
echo "|---|---|---|"
awk -F'\t' '{ gsub(/\|/, "\\|", $3); printf "| %s | %s | %s |\n", $1, $2, $3 }' "$f"
echo
for st in pass run-fail cc-fail transpile-fail; do
    echo "- $st: $(awk -F'\t' -v s="$st" '$2==s' "$f" | wc -l)"
done
