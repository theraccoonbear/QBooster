# ADR-0010: Differential random-program testing against qb64pe, reduced in batches of probes

- **Status:** Accepted
- **Date:** 2026-12-15
- **Related:** issue #28, ADR-0001, ADR-0002, ADR-0004

## Context

Conformance cases cover the forms someone thought to write. Numeric formatting, literal typing, integer wrap, `\`/MOD and type promotion have many interacting corner cases (ADR-0002), and a hand-written case per combination does not scale. qb64pe is the oracle (ADR-0001), so any program both tools compile can be checked by running both and comparing output.

Facts that shape the design, each observed with qb64pe 4.5.0 on this machine:

- A qb64pe compile of a generated 200-probe program (241 lines) takes about 1.5 s, but compiles share one install directory and must not overlap.
- `CINT` of an out-of-range value raises error 6 and, without a handler, qb64pe prompts `Continue?` and reads stdin forever.
- `5 MOD 0.1` (a divisor that rounds to 0) hangs the program even under `ON ERROR GOTO`; nothing is printed.
- An `E`-exponent literal with a type suffix (`1.5E-07!`) does not compile.
- An unparenthesised string comparison as the operand of NOT or a logical operator (`NOT "a" > t1`) does not compile.

## Decision

1. **One C program, `tools/difftest/difftest.c`** (built by `make difftest`, not part of `make all`), with subcommands `gen`, `reduce`, `cmp` and `areas`, and a shell driver `scripts/difftest.sh`. No other language and no new dependency.
2. **Generated programs are deterministic.** Own PRNG (splitmix64); the same seed and mask give the same bytes. No TIMER, input or RND.
3. **Probes.** A program declares two variables of each type, assigns them in-range values, and then has N labelled probes (default 200): `PRINT "pK:"; expr`, `PRINT "pK:"; STR$(expr)` or `rX = expr: PRINT "pK:"; rX`. Probes only read the shared variables, and each probe comes from its own stream (seed, K), so a probe can be regenerated and reduced alone. One qb64pe compile covers all N probes.
4. **Areas and the feature mask.** Each construct family is a mask bit (`difftest areas`). The default mask is what qbooster compiles; a bit is switched on when the feature lands. The generator only writes programs: values are inspected only to keep them clear of the errors above (divisors are nonzero literals that do not round to 0, `^` exponents are 0..4 unless the ON ERROR area is on, counts and character codes are small literals) and to keep literals valid.
5. **Errors.** With the `onerr` area the program has an `ON ERROR GOTO` handler that prints `error` and `ERR` and resumes, so error-raising `CINT`/`CLNG` arguments and bad string-function arguments are part of the comparison. A probe that makes qb64pe fail anyway (compile error, prompt, crash, timeout) is a generator defect: it is excluded and the program regenerated.
6. **Comparison.** Outputs are split into records by label; `difftest cmp` lists the labels whose records differ. A qbooster rejection, a C compile error, a C warning (mapped back to its probe) and a qbooster abort are recorded as their own kinds; the probe is excluded so the rest of the program is still compared.
7. **Reduction in batches.** `difftest reduce SEED PROBE -p PATH` writes a program whose `c0` is the probe after the edits in PATH and whose `c1..` are all one-step simplifications (a node replaced by a child of the same kind, a literal replaced by 0 or 1 or shortened, its suffix, exponent or sign dropped, a variable replaced by its initial value, the probe made a plain PRINT), smallest first. One qb64pe compile tests them all; the smallest candidate that still differs becomes the new PATH, until none does or after 12 rounds. Edits are applied to the regenerated tree, so no BASIC parser is needed.
8. **Budget.** A default run is 5 programs of 200 probes and at most 20 reductions. qb64pe compiles take the install lock one compile at a time (`scripts/with-qb64pe-lock.sh` when present, otherwise `flock` on `QBOOSTER_QB64PE_LOCK`).
9. **Findings.** Each distinct reduced difference becomes a qb64pe-blessed case: in `conformance/` if qbooster passes it, otherwise in `conformance/pending/` with its bug issue named in the first line. Fixes happen in their own changes.

## Consequences

- Reduction keeps any difference, not necessarily the one first seen: a reduced probe can expose a simpler defect than the original (for example, every float probe whose literal has an `E` exponent and 8+ digits reduced to the literal alone, #30). Re-running the same seeds after a fix shows what remains.
- Probes that differ only because of formatter state left by earlier probes (ADR-0002, shared static buffers) do not reproduce alone; the reducer reports them as `not-isolated`.
- The generator knows the constructs qbooster supports, so new language features need new generator code and a mask bit.
- Unsigned types, shifts and arrays are not generated yet (#7, #6).

## Evidence

- `scripts/difftest.sh -n 10` from seed 1 (2000 probes): 8 output differences reducing to #30 (literal typing) and #31 (`^` infinity spacing), and 27 C warnings in generated code (#32).
- Earlier runs against the pre-M2 compiler found `-(-1.5)` emitted as C `--` and `(-2147483647) + (-10&&)` wrapping at 32 bits; both already pass on main, pinned by `neg_neg_literal` and `int64_mixed_add`.
- `conformance/pending/lit_exp_digits.bas`, `pow_inf_print.bas`, `cwarn_const.bas`.
