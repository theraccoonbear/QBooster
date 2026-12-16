# ADR-1113: The oracle check on a pull request re-checks only changed cases; conformance cases run in parallel

- **Status:** Accepted
- **Date:** 2026-12-15
- **Related:** issues #113, #103; ADR-0004, ADR-1036

## Context

`scripts/bless.sh --check` recompiled every case with qb64pe: about 99 compiles of about 1.6 s each, serialised by the install lock (`scripts/with-qb64pe-lock.sh`), so about 160 s on an 8-core host. The goldens are committed, and a pull request changes a handful of cases. `scripts/conformance.sh` ran its cases one at a time (about 16 to 19 s), each one dominated by its C compile, with the other cores idle.

A qb64pe-built program makes its executable's directory its current directory at start-up: a probe printed `_CWD$` as the executable's directory and `_STARTDIR$` as the directory it was started from, and the file it opened landed next to the executable. `bless.sh` kept every executable in one shared directory, so files written by one run were seen by the next (#103).

## Decision

- `bless.sh --check` with no NAMEs selects the cases whose inputs differ between the merge base of HEAD with `origin/main` (`QBOOSTER_ORACLE_BASE` overrides the ref) and the working tree, untracked files included. A case's inputs are its `.bas`, its `$INCLUDE` closure, its `$EMBED` files and its expected file. Where the compiler would try two directories (a nested include: the including file's, then the main file's; an `$EMBED` path without `./`: the main file's, or the working directory), both candidates count, so the selection errs towards checking more. `$INCLUDE`/`$EMBED` lines inside skipped `$IF` branches count too.
- A change to `scripts/bless.sh`, `scripts/install-qb64pe.sh` or `.github/workflows/oracle.yml` (which pins the qb64pe version) selects every case, and so does a missing merge base. The script prints the base, each selected case with the changed inputs that selected it, or the reason for checking everything.
- `--check --all` checks every case. The oracle workflow uses the changed-only check on pull requests and `--all` on its weekly schedule and on manual runs.
- Each case is compiled into its own directory, `build/bless[-check]/run/NAME/NAME`, emptied before the compile, so it runs in a fresh current directory.
- `scripts/conformance.sh -j N` (default `QBOOSTER_JOBS`, else the number of CPUs) runs cases of every kind N at a time. Each case writes only files named after itself, and its lines are printed once it and every case before it have finished, so the output, summary and exit status do not depend on N.
- `scripts/bless-test.sh` tests the selection and the per-case directory in a scratch repository with a stand-in qb64pe; it runs in `make test`.

## Consequences

- A pull request's oracle run takes seconds instead of minutes for typical changes. Inputs outside the list above (a qb64pe install that differs from the pinned version without a change to its pin, a file a case reads at run time without `$EMBED`) are not seen by the changed-only check; the weekly `--all` run catches them.
- The selection reads `$INCLUDE` and `$EMBED` lines with a pattern, not with the compiler's lexer, so it may over-select; it does not under-select for the forms the conformance cases use, which `bless-test.sh` covers.
- Blessing itself (`bless.sh` without `--check`) is still serial: one qb64pe install allows one compile at a time. Parallel blessing needs one install per job.

## Evidence

- `scripts/bless-test.sh`.
- Two consecutive `scripts/bless.sh --check file_io file_errors` and `--check --pending prog_ledger` runs both report `same`; before the change, the second run reported differences (#103).
- `scripts/conformance.sh -j1` and `-j8` print byte-identical output, matching the serial script.
