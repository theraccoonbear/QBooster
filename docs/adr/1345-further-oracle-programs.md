# ADR-1345: INI-Manager is a second oracle program, pinned, read-only and compared with its qb64pe build by transcript

- **Status:** Accepted
- **Date:** 2026-12-16
- **Related:** #345, #316, #328, #332, #333, #369, #374, #375, ADR-0003, ADR-1053, ADR-1083, ADR-1317

## Context

SSS exercises graphics, raw audio and input. The language beyond it (M6) is checked by conformance cases, one keyword or form at a time; nothing checks a whole program that leans on what SSS does not use. Candidates were public QB64/QB64-PE programs with an OSI licence that run headless with scripted input and give output that can be compared. Each was translated with qbooster at the start of this work:

- **FellippeHeitor/INI-Manager** (MIT): a library for INI files, its own console regression suite (`tests/ini-tests.bas`, whose exit status is the number of failed checks) and a command-line tool (`iniman.bas`). It is file-heavy, as SSS is not: BINARY files opened `ACCESS READ`, saving through a temporary file and `NAME`, `KILL` with a wildcard, `MKDIR`/`RMDIR`, `_DIREXISTS`, LF and CRLF files, `ON ERROR GOTO _NEWHANDLER`/`_LASTHANDLER` around file errors, `SHELL _HIDE "chmod ..."`, `COMMAND$` arguments and `SYSTEM n` exit codes, and a great deal of string parsing.
- **eddavis2/Basic-Interpreters** `bintqb.bas` (MIT): a QBasic-subset interpreter, string-heavy, but about 35 distinct translation gaps (keyboard input, PAINT/DRAW/PALETTE/WINDOW/VIEW, PLAY/SOUND, SWAP, WIDTH, the angle and rounding functions, ...) stand before it compiles at all. It is a candidate for later.
- qb64pe's own `tests/compile_tests` at v4.5.0: a test corpus rather than a program; tracked as #374.
- Rejected: ADVGEN (calls an assembly routine that is not in its repository, so qb64pe cannot build it unedited), QB64-MOD-Player (needs QB64-PE 4.8 or later and native library bindings), LibPSG-64 (a native library binding, ADR-1317), MDtoHTML (147 lines, blocked entirely by keyboard INPUT, #290).

## Decision

- **The program.** INI-Manager at commit `7918186c654ec1191b10c88a70778292462dfe42`, MIT licence (`LICENSE.md`, copyright Fellippe Heitor). It is pinned in `oracle-programs.ref` (`NAME SHA URL` per line, for any further program). `scripts/fetch-oracle.sh` clones exactly that commit into `build/oracle/NAME`, retrying a fetch that fails with HTTP 403, 429 or 5xx, a network error or a timeout after 10, 30 and 60 s, with an optional token sent as an `http.extraheader` (as `scripts/fetch-sss.sh` does, ADR-0003). The commit SHA is the content's checksum: a checkout not at it, or with any local change, is an error. CI gets the checkouts through `.github/actions/oracle-programs`, cached under a key made from `oracle-programs.ref`.
- **Read-only.** Nothing in this repository edits the program's sources or writes into its checkout. `scripts/oracle-programs.sh` fails (exit 2) when a checkout has local changes before or after a build or run. Each entry is built into, and run from, a directory of its own under `build/oracle-programs/`, which starts empty; the program makes its executable's directory current, so its files land there.
- **What runs.** `conformance/oracle-programs/ini-manager/runs.tsv` lists the entries (`ini-tests` from `tests/ini-tests.bas`, `iniman` from `iniman.bas`) and their runs in order: the suite once; iniman with the runs of the program's own `tests/run-tests.sh`, then one of each of its commands (read, write with spaces in a value and with the global section `""`, sections, sort, move, delete of a key and of a section, errors, usage). Every run has a wall-clock limit (`QBOOSTER_RUN_TIMEOUT`, 60 s), stdin from `/dev/null` and at most 1 MiB of output kept.
- **What is compared.** An entry's transcript: each run's standard output and exit status, then every file and directory left in its run directory (`sha256 size path`; the executable excluded). Standard error is kept in `build/` but not compared. `conformance/oracle-programs/NAME/expected/ENTRY.txt` holds the transcript of the qb64pe 4.5.0 build; only `scripts/oracle-programs.sh --bless` writes it, in the dev container (ADR-1083), with every qb64pe compile under `scripts/with-qb64pe-lock.sh`. A run that hits the time limit is never blessed. The header names the qb64pe version and the program's commit; a qbooster run against transcripts blessed for another commit fails, so moving a pin re-blesses in the same change.
- **The ratchet.** `conformance/oracle-passing.txt` lists the entries (`NAME/ENTRY`) that must pass, as `conformance/sss-passing.txt` does for SSS. The default mode (`make oracle-test`) builds each entry with qbooster and classes it `pass`, `transpile-fail` (with the first diagnostic), `cc-fail` or `differs` (with the diff kept). Every entry is reported on every run. The run fails when a listed entry does not pass, and names passing entries that are not listed. Entries are only added.
- **CI.** The `oracle-programs` job of `ci.yml` (dev image, under "All checks pass") runs `make oracle-test`. The `oracle` workflow's `oracle-programs-check` runs `--check` (the qb64pe builds against the expected transcripts, writing nothing) when the harness, the pin or `conformance/` change, weekly and on demand. `scripts/oracle-programs-test.sh` (in `make test`) checks the harness itself against a stand-in checkout.
- **Coverage.** `scripts/oracle-programs.sh --keywords` writes `conformance/oracle-programs/NAME/keywords.txt`: the qb64pe keywords that the entries' sources and their `$INCLUDE` files use, tokenised as `scripts/coverage.sh` does (`scripts/bas-tokens.awk`, now shared by both). `docs/coverage.md` ends with a section that classes them.

## What the ratchet covers at first

Nothing: both entries are `transpile-fail`, and `conformance/oracle-passing.txt` lists no entry. Both share one library, so the same gaps block both:

- `$IF VERSION >= 3.14.1 THEN` in `ini.bi`: a `$IF` on qb64pe's version (#375);
- `OPEN ... FOR BINARY ACCESS READ` and `NAME old AS new` (#328);
- the `SHARED` statement inside a SUB or FUNCTION (#369; `DIM SHARED` works);
- `ON ERROR GOTO _NEWHANDLER label` and `ON ERROR GOTO _LASTHANDLER` (#333);
- `SHELL _HIDE` (#332), in `ini-tests` only.

With those five worked around in a scratch copy (outside this repository), qbooster translated both entries; iniman's output and exit status then matched all 22 qb64pe runs, and ini-tests differed only in the checks that the workarounds themselves break (file errors no longer trapped; no `chmod`). So no further gap is known behind them. Each entry joins the ratchet as soon as it passes.

Addendum: with `$IF VERSION` (#375), OPEN ACCESS and NAME (#328), the `SHARED` statement (#369), `_NEWHANDLER`/`_LASTHANDLER` (#395) and SHELL (#396) in, both entries pass unedited, and `conformance/oracle-passing.txt` lists both.

## Consequences

- The file-handling, error-trapping and string-parsing paths of the runtime get a whole-program check from code nobody here wrote, and the job is in CI from the start, gated by its ratchet.
- One of ini-tests' checks makes a file read-only with `chmod 444` and expects writing it to be refused; as root the write succeeds. The transcripts were blessed as a non-root user, as the dev container runs (the caller's uid), so a run as root differs.
- The transcripts come from x86-64 Linux. ini-tests' randomised check of its section index seeds with `RANDOMIZE USING 7`, so it is the same on every run (`--check` reproduced both transcripts); INI-Manager uses no libm function, so no host dependence (ADR-1036) is expected.
- A second program, such as bintqb, joins with a line in `oracle-programs.ref`, a directory under `conformance/oracle-programs/` with its `runs.tsv`, a bless and a keyword list.

## Evidence

`scripts/oracle-programs.sh` output, `build/oracle-programs/qbooster/NAME/ENTRY.txt` and `.diff`; `scripts/dev.sh scripts/oracle-programs.sh --check` reproduced both blessed transcripts.
