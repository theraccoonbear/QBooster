# ADR-1331: `_CAST` of a float gives x86-64's result on every target, and the container's qb64pe is the oracle

- **Status:** Accepted
- **Date:** 2026-12-17
- **Related:** #331, PR #437, ADR-0002, ADR-1036, ADR-1083

## Context

qb64pe turns `_CAST(type, x)` into a plain C cast. A float cast to an integer type it does not fit is undefined in C, so the result depends on the compiler and the target.

- **At run time**, x86-64 compiles the cast to a truncating CVTTSS2SI/CVTTSD2SI of 32 or 64 bits (SINGLE, DOUBLE), or to an x87 FISTP of 16, 32 or 64 bits (_FLOAT). An out-of-range value gives that width's minimum, and the low bits of that minimum are kept. Native qb64pe and the container's qb64pe agree on these (`cast_range`).
- **On other targets**, qbooster's generated cast printed something else. The first CI run of PR #437 showed it: `_CAST(INTEGER, d)` of a DOUBLE holding 123456.789 printed -7616 on x86-64 and 123456 on wasm and macOS arm64.
- **For literal values**, g++ folds a cast whose operand is a constant expression at compile time. It truncates and saturates to the type's range. The folding differs between the host's g++ and the container's:

  | Expression | Native qb64pe | Container qb64pe |
  |---|---|---|
  | `_CAST(_BYTE, 123456.789#)` | 64 | 127 |
  | `_CAST(INTEGER, 123456.789#)` | -7616 | 32767 |
  | `_CAST(LONG, 5000000000#)` | -2147483648 | 2147483647 |
  | `_CAST(_UNSIGNED LONG, -3000000000#)` | 1294967296 | 0 |
  | `_CAST(_UNSIGNED _INTEGER64, -1#)` | 18446744073709551615 | 0 |
  | `_CAST(_UNSIGNED _INTEGER64, 2E+19)` | 0 | 18446744073709551615 |

- **Which operands fold.** The operand must be one that qb64pe spells as a C++ constant expression:
  - literals and non-whole float CONSTs;
  - unary minus and `+ - * /` of those;
  - INT (`floor`), CSNG and CDBL.

  A whole-valued float CONST is an integer constant in qb64pe's C++, so its cast wraps like any integer cast (`CONST w = 300#`, `_CAST(_BYTE, w)` is 44). ABS, SQR, FIX and `^` call libqb, so their results convert at run time.

## Decision

- **Oracle.** When native and container qb64pe disagree, the container's qb64pe (`scripts/dev.sh`, the CI environment, ADR-1083) is the oracle. Cases are blessed from it.
- **Run-time conversion.** qbooster never emits an out-of-range float-to-integer C cast. `_CAST` of a SINGLE, DOUBLE or _FLOAT value goes through runtime helpers that spell out x86-64's conversions. `qbrt_cvtt32`, `qbrt_cvtt64` and `qbrt_cvttu64` cover SINGLE and DOUBLE; `qbrt_fistt16`, `qbrt_fistt32`, `qbrt_fistt64` and `qbrt_fisttu64` cover _FLOAT.
- **Folded constants.** A float operand that g++ folds (the forms listed under Context) goes through `qbrt_satf_<type>`. It truncates, saturates to the type's range, and gives NaN as 0, as the container's g++ does.

## Consequences

- Every target prints the container's qb64pe output for both kinds of operand. The generated C stays free of float-cast undefined behaviour: the generated `cast_range` C runs clean under `-fsanitize=float-cast-overflow`.
- `scripts/bless.sh --check` run natively reports `cast_literal` as different. That difference is this decision, not a defect.
- The set of operands that fold is pinned only for the forms in `cast_literal`. g++ may fold other builtins too. A form found to fold is added to the case and to `cast_folds` in compiler/src/bi_math.c.

## Evidence

- `conformance/cast_range.bas`: variables and expressions, the same natively and in the container.
- `conformance/cast_literal.bas`: blessed with `scripts/dev.sh scripts/bless.sh cast_literal`.
- `conformance/cast_types.bas`
- `runtime/core/qbrt.h`: `qbrt_cvtt32` and the other helpers, and `qbrt_satf_*`.
- `compiler/src/bi_math.c`: `emit_cast` and `cast_folds`.
