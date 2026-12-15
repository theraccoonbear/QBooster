# ADR-0014: Unsigned, _BYTE and _OFFSET integers are C integer types with qb64pe's markup

- **Status:** Accepted
- **Date:** 2026-12-15
- **Related:** issue #7, ADR-0002

## Context

qb64pe stores `_BYTE`, `_UNSIGNED _BYTE/INTEGER/LONG/_INTEGER64` and `_OFFSET` variables as the C++ types `int8`, `uint8`, `uint16`, `uint32`, `uint64` and `ptrszint`, and writes expressions over them as plain C++ (the `-z` output of `conformance/int_mixed_compare.bas`, `int_wraparound.bas` and a probe of every operator). Its `evaluate()` and `evaluatefunc()` in `source/qb64pe.bas` show:

- No operand conversions for unsigned values: C's usual arithmetic conversions decide. `_UNSIGNED LONG > LONG -1` is an unsigned comparison and false; `_UNSIGNED INTEGER > INTEGER -1` promotes both to `int` and is true; `ulong + long` wraps at 2^32.
- The QB type of an integer result (the "markup") is `_INTEGER64`, or `_UNSIGNED _INTEGER64` when the wider operand has 64 bits and both are unsigned. Unary minus and NOT get the markup of their operand: `-i%` is `_INTEGER64` (so `SIN(-i%)` is `_FLOAT`), `NOT b~&&` prints unsigned.
- STR$ and PRINT cast to the QB type's C type first (`qbs_str((uint32)(x))`), and `_UNSIGNED _INTEGER64` uses the unsigned formatter.
- A literal of a 64-bit type gets `ll`/`ull`; other literals get no suffix, so `4294967295~&` is a C `long`.
- An integer CONST with an unsigned value is `_UNSIGNED _INTEGER64`.
- `_SHL`/`_SHR` are `func__shl(uint64_t, int)`: the value is widened (sign-extended if negative) and the result is `_UNSIGNED _INTEGER64`. Counts of 64 and above are not checked; on x86-64 the shift uses the count modulo 64 (`_SHL(1, 64)` is 1, `int_shifts.bas`).
- FOR temporaries are one size up and signed: `_BYTE` int16, `INTEGER` int32, `LONG`/`_UNSIGNED LONG`/both 64-bit types int64.
- HEX$/OCT$ pass the type's width for negative values, except that a 64-bit value that is not a variable passes 0.
- `_OFFSET` operands switch the operator to "offset protection": float operands are rounded with `qbr()` (or, for `*` with a float and for `/`, computed in long double with the result rounded), the result is `_OFFSET`, unsigned unless a signed `_OFFSET` took part. `^` with an `_OFFSET` is an error, and so is an `_OFFSET` suffix on a number.
- No integer operator raises error 6; CINT/CLNG of unsigned values and CSNG/CDBL/HEX$/OCT$ of out-of-range floats do.

## Decision

- QType gains `_BYTE`, the five unsigned types and the two `_OFFSET` types; CType gains `unsigned int` and `unsigned long long`, ordered so that the larger of two integer C types is the one C's usual arithmetic conversions give.
- Generated C uses `int8_t`, `uint8_t`, `uint16_t`, `uint32_t` and `uint64_t`, and the same expressions as qb64pe, relying on C's conversions (with `-fwrapv`, ADR-0002, for signed wrap). Sema computes the markup for the QB type.
- `_OFFSET` is 64-bit (`int64_t`/`uint64_t`) on every target, which is what qb64pe gives on 64-bit hosts; a 32-bit target would differ from qb64pe there.
- `_SHL`/`_SHR` mask the count with 63, reproducing x86-64 explicitly instead of leaving the C shift undefined.
- Comparisons the C compiler would diagnose (`-Wsign-compare`, `-Wtype-limits`: `u~& > -1`, `b~%% > -1`) pass both operands through identity functions of the comparison's common type (`qbrt_opq_*`), which keep the conversion and the result.

## Consequences

- An unsigned comparison or wrap matches qb64pe because the same C conversions run, not because qbooster models them; a change that adds a cast to an operand changes the result.
- `-i%` and the other negations of narrow integers are `_INTEGER64` now, which changes the result type of functions such as SIN on them (`int_funcs.bas`).
- `_BIT` and `_UNSIGNED _BIT` are not supported. `DEFtype` statements are outside this change.
- READ into _BYTE, unsigned and _OFFSET targets is a compile error (`READ into ... is not supported yet`, `conformance/errors/read_unsigned`) until libqb's unsigned readers are ported (#84).

## Evidence

`conformance/int_decl_forms.bas`, `int_wraparound.bas`, `int_shifts.bas`, `int_mixed_compare.bas`, `int_funcs.bas`, `int_procs.bas`, `int_markup.bas`, `int_offset.bas`, `int_shift_args.bas`, `int_rng_pattern.bas`, `hex_oct_widths.bas`, `csng_cdbl.bas`; `conformance/errors/offset_literal.bas`; libqb `bitops.h`, `rounding.h`, `hexoctbin.cpp`, `qbs_str.cpp`.
