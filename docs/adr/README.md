# Architecture Decision Records

One file per decision: what was found, what was decided, why, and what follows from it. Numbers are sequential and never reused; an ADR that records the decision of one issue is numbered 1000 + the issue number (ADR-1036 for #36). When a later decision replaces an earlier one, add a new ADR and mark the old one "Superseded by ADR-NNNN" in its Status line; do not rewrite history in the old file. Addenda that refine a decision without reversing it go at the end of that ADR under "Addendum: ...".

Start from [template.md](template.md).

The file names carry number and title; `scripts/adr-index.sh` prints the index with the status of each. Run it after adding or retitling an ADR: it fails, as `make test` does, on two files sharing a number and on one without a heading.
