# difftest: differential random-program testing against qb64pe

`difftest.c` writes seeded random BASIC programs, and `scripts/difftest.sh` compiles each with qb64pe and with qbooster, runs both, and compares their output probe by probe. Differences are reduced to minimal programs. The generator never decides what a program should print; qb64pe does. Design: [ADR-0010](../../docs/adr/0010-differential-random-program-testing.md).

## Running

```sh
scripts/difftest.sh                          # 5 programs x 200 probes from seed 1, then reduce up to 20 differences
scripts/difftest.sh -n 20 -s 100 -p 300      # 20 programs from seed 100, 300 probes each
scripts/difftest.sh -m fmt,int,div           # only some areas
scripts/difftest.sh -r 0                     # compare only, no reduction
scripts/difftest.sh --reduce 2 74            # reduce probe 74 of seed 2
```

Needs qb64pe (`QB64PE=/path/to/qb64pe` if it is not on PATH). Every compile and run is under `timeout` with stdin from /dev/null and bounded output. qb64pe compiles take the install lock one at a time: through `scripts/with-qb64pe-lock.sh` when it exists, otherwise `flock` on `$QBOOSTER_QB64PE_LOCK` (default `/tmp/qb64pe-install.lock`); point that at the lock other tools on the machine use. The script exits 1 when anything differs.

Results go to `build/difftest-out/`:

- `results.tsv`: `seed`, `probe`, `kind` per finding. Kinds: `diff` (outputs differ), `abort` (qbooster build exited non-zero), `reject` (qbooster refused the program), `cc-error` / `cc-warning` (the generated C failed to compile or drew a warning), and `qb64pe-compile` / `qb64pe-error` (generator defects: the probe was excluded and the program regenerated).
- `run/sSEED.*`: the program, both builds' output, the qbooster and C compiler logs.
- `reduce/sSEED-pPROBE/final.bas` with `final.qb64pe.txt` and `final.qbooster.txt`; `reduced.tsv` lists `seed`, `probe`, rounds, status and the reduced probe line. Status `fixpoint` is a finished reduction, `not-isolated` a probe that differs only after other probes (formatter state), and `,final-same` a reduced program whose outputs match alone.

## The tool

```sh
build/difftest areas                          # areas, their mask bits, and which are on by default
build/difftest gen SEED [-m MASK] [-n PROBES] [-x P,P,...]
build/difftest reduce SEED PROBE [-m MASK] [-p PATH] [-f]
build/difftest cmp QB64PE_OUTPUT QBOOSTER_OUTPUT
```

`MASK` is a number or a comma-separated list of area names (`default` for the default set). Areas: `fmt` (SINGLE/DOUBLE/_FLOAT values through PRINT and STR$), `int` (integer arithmetic, wrap, stores, CINT/CLNG), `div` (`\` and MOD), `mix` (mixed operand types), `logic` (relational and logical operators), `str` (concatenation, LEN, STR$, string comparison), `strfn` (LEFT$, MID$, INSTR, ...), `onerr` (an ON ERROR handler, so error-raising arguments are compared too), `mathfn` (ABS, SGN), `pow` (`^`). When qbooster gains a feature, add its constructs to the generator under a new bit and switch it on in `DEFAULT_MASK`.

`reduce` without `-f` writes a program whose probe `c0` is the current probe and whose `c1`, `c2`, ... are its one-step simplifications, smallest first, and lists `cK PATH` on stderr; the script keeps the smallest one that still differs and repeats. With `-f` it writes the probe at PATH alone, without a label.

## Turning a finding into a case

1. Read `final.bas` and both outputs; group findings that reduce to the same defect.
2. Write `conformance/NAME.bas` (first line says what it probes, `$CONSOLE:ONLY`, `SYSTEM`), with the reduced probe and the neighbouring forms of the same feature.
3. `scripts/bless.sh NAME`, read the blessed output, then `scripts/conformance.sh NAME`.
4. If qbooster fails it, file a bug issue with the reduced program and both outputs, move the case to `conformance/pending/` with `(pending: #N)` at the end of its first line, and bless it there with `scripts/bless.sh --pending NAME`. Never edit expected files.
