#!/usr/bin/env bash
# Whether a ci run is a short one, and which jobs it leaves out (docs/adr/1870-*.md). Run by the job changes of
# .github/workflows/ci.yml, in its checkout.
#
# usage: scripts/ci-short.sh EVENT DRAFT >>"$GITHUB_OUTPUT"
#        scripts/ci-short.sh --leave <FILE-LIST
#   EVENT    github.event_name
#   DRAFT    github.event.pull_request.draft
#   --leave  print the jobs that a short run with these changed paths (one per line) leaves out, as a JSON
#            list; exit 1, with the reason on stderr, when every job has to run
#
# Prints short=true and leave=["JOB",...] for a draft pull request, by the table scripts/ci-short.tsv.
# Else, and in any doubt, short=false and leave=[]: every job runs. A short run is no pass for a merge: its gate
# has another name than "All checks pass" (scripts/merge-pr.sh, scripts/ci-reuse.sh).
#
# Environment: CI_SHORT_TABLE, CI_SHORT_WORKFLOW (the test's copies).
set -uo pipefail

here=$(cd "$(dirname "$0")" && pwd -P)
TABLE=${CI_SHORT_TABLE:-$here/ci-short.tsv}
WORKFLOW=${CI_SHORT_WORKFLOW:-$here/../.github/workflows/ci.yml}

leave() {
    awk -F '\t' '
        FILENAME == ARGV[1] {
            if ($1 == "area") area[$2] = $3
            else if ($1 == "job") calls[$2] = $3
            next
        }
        FILENAME == ARGV[2] {
            if (/^jobs:/) jobs = 1
            if (jobs && /^  [A-Za-z0-9_-]+:/) { job = $0; sub(/^  /, "", job); sub(/:.*/, "", job); order[++n] = job }
            if (jobs && /^    needs:/) { needs[job] = $0; sub(/^    needs:/, "", needs[job]); gsub(/\[|\]|,/, " ", needs[job]) }
            next
        }
        $0 == "" { next }
        {
            files++
            known = 0
            for (a in area) if ($0 ~ area[a]) { known = 1; changed[a] = 1 }
            if (!known) { why = "no area has " $0; exit }
        }
        function run(job,    list, i, count) {
            if (job in runs) return
            runs[job] = 1
            count = split(needs[job], list, " ")
            for (i = 1; i <= count; i++) run(list[i])
        }
        END {
            if (why == "" && !files) why = "no changed path"
            if (why == "" && !n) why = "no job in the workflow"
            if (why != "") { print "every job runs: " why >"/dev/stderr"; exit 1 }
            for (i = 1; i <= n; i++) {
                if (!(order[i] in calls)) { run(order[i]); continue }
                count = split(calls[order[i]], list, " ")
                for (k = 1; k <= count; k++) if (list[k] == "always" || list[k] in changed) run(order[i])
            }
            for (i = 1; i <= n; i++) if (!(order[i] in runs)) out = out (out == "" ? "" : ",") "\"" order[i] "\""
            print "[" out "]"
        }' "$TABLE" "$WORKFLOW" -
}

if [ "${1:-}" = --leave ]; then
    [ $# -eq 1 ] || { echo "usage: $0 --leave <FILE-LIST" >&2; exit 2; }
    leave
    exit
fi
[ $# -eq 2 ] || { echo "usage: $0 EVENT DRAFT" >&2; exit 2; }

decide() { # SHORT LEAVE REASON
    echo "short=$1"
    echo "leave=$2"
    echo "ci-short: $3" >&2
    [ "$1" = false ] || [ -z "${GITHUB_STEP_SUMMARY:-}" ] || printf '%s\n' "$3" >>"$GITHUB_STEP_SUMMARY"
    exit 0
}
[ "$1" = pull_request ] || decide false '[]' "event $1"
[ "$2" = true ] || decide false '[]' "the pull request is ready for review"
git rev-parse -q --verify HEAD^2 >/dev/null || decide false '[]' "HEAD is no merge commit: nobody can tell what the pull request changes"
# without renames, whose old path would not be listed
files=$(git diff --no-renames --name-only HEAD^1 HEAD) || decide false '[]' "git diff failed"
list=$(leave <<<"$files") && [ -n "$list" ] || decide false '[]' "every job is called for"
decide true "$list" "A short run, which is no pass for a merge. Left out: $list"
