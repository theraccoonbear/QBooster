# ADR-0002: Generated expressions reproduce the C types of qb64pe's generated C++

- **Status:** Accepted
- **Date:** 2026-12-15
- **Related:** ADR-0001

## Context

qb64pe does not evaluate BASIC expressions with QBasic's rules. It writes C++ in which arithmetic happens in C types, and keeps a separate QB-level type that decides how a result is formatted and converted. Reading the C++ it writes (`internal/temp/main*.txt` after a compile) and its `operatorusage()`/`evaluate()` code shows, among others:

- A literal with a decimal point or exponent is a C `double` constant whatever its QB type: `a! * 1.1` multiplies in double and rounds to float once, giving `8.690001` for `a! = 7.9`.
- `/` with two integer operands casts the right one to `long double`; the QB type is then _FLOAT, formatted as DOUBLE: `PRINT 1 / 3` gives `.3333333333333333`.
- `+ - *` on integers are C int arithmetic (LONG * LONG wraps: `100000 * 100000` prints `1410065408`), with the QB type _INTEGER64.
- `\`, MOD, AND, OR, XOR round float operands with `qbr()` (x87 FISTP, ties to even) first: `7.5 MOD 2` is 0, `2.5 \ 1` is 2. `\` and MOD are C++ `/` and `%`; where x86's divide traps (a zero divisor, the most negative value by -1) the program ends with error 11, and a constant -1 divisor, which g++ folds, does not trap (#410: qbooster checks the divisor in `qbrt_idiv_*`/`qbrt_mod_*`, so the result does not depend on the target's divide instruction).
- Comparisons between two floats cast both to the narrower float type, so `s! = 2.1` is true.
- Storing a float into an INTEGER goes through `qbr_float_to_long(float)` (a DOUBLE is narrowed to SINGLE first); into LONG and wider through `qbr(long double)`.
- FOR keeps its counter in a wider temporary (INTEGER: int32, SINGLE: double, DOUBLE: long double), which changes what a SINGLE loop with STEP 0.1 prints (`.8000001`).

## Decision

qbooster tracks two types per expression: the QB type (which formatter and conversion apply) and the C type the emitted C has after C's usual promotions. It emits the same operand conversions in the same places as qb64pe, uses C double for non-integer literals, compiles with `-fwrapv` so signed overflow wraps as the generated C++ does in practice, and lays out FOR loops as qb64pe does. The STR$/PRINT formatters are a literal port of libqb's `qbs_str()`, including its shared static buffers.

## Consequences

- Results match qb64pe where they differ from QBasic. That is intended while matching qb64pe is the goal.
- Each new operator, function or statement needs its qb64pe-generated C read before it is implemented, and a conformance case for every value it can take.
- The long double paths (`/` of integers, `^`) keep the host's `long double`, which is not 80-bit on every target; ADR-1065 measured what that changes and decided to keep it.

## Evidence

- `conformance/arith_int.bas`, `arith_float.bas`, `rounding.bas`, `logic.bas`, `if_for.bas`, `literals.bas`.
- `compiler/src/sema.c` (rules, with the qb64pe functions they mirror), `runtime/core/qbrt.h` (qbr variants, pow2, CINT/CLNG).
