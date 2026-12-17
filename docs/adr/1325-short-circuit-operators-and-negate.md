# ADR-1325: _ANDALSO and _ORELSE are C's && and ||, _NEGATE is C's !, with qb64pe's precedence and typing

- **Status:** Accepted
- **Date:** 2026-12-17
- **Related:** issues #325, #137, #426; ADR-1129, ADR-1220

## Context

qb64pe 4.5.0 lists `_ORELSE`, `_ANDALSO`, IMP, EQV, XOR, OR, AND, `_NEGATE`, NOT, the comparisons, ... as the levels of its `isoperator` table, lowest first. Its `operatorusage` writes `_ANDALSO` as `-(a && b)`, `_ORELSE` as `-(a || b)` and `_NEGATE` as `-(!(a))`, with integer operands: a float operand goes through `qbr` (rounded to even) first. The result type is the same markup as AND's: _INTEGER64, or _UNSIGNED _INTEGER64 when both operands are 64-bit unsigned, or an _OFFSET when an operand is one. Blessed output confirms each point:

- Only the operands needed are evaluated, in order; a skipped operand's FUNCTION calls and subscript checks do not happen (`andalso`, `orelse`: `IF k <= UBOUND(a) _ANDALSO a(k) > 5` with k past the bounds).
- `.4 _ANDALSO 1` and `.5 _ANDALSO 1` are 0, `.6 _ANDALSO 1` is -1; `_NEGATE .4` is -1. `uq _ANDALSO uq` with `uq AS _UNSIGNED _INTEGER64` prints 18446744073709551615, and `(uq _ANDALSO uq) / 2` is -.5 (the C++ value is the int -1).
- `_NEGATE` has no counterpart of qb64pe's NOT exception (`fixoperationorder`): its operand is everything up to the next operator of a lower level, and it may only start an operand of AND or a lower operator. `_NEGATE k = 4` is `_NEGATE (k = 4)`; `6 AND _NEGATE k < 3` is allowed; `1 + _NEGATE 0`, `5 = _NEGATE 0`, `-_NEGATE 0`, `NOT _NEGATE 1` and `_NEGATE _NEGATE 1` are compile errors.
- `CONST c = 1 _ANDALSO 1` (and `_ORELSE`, `_NEGATE`) is an error ("Unexpected element"): qb64pe's CONST evaluator does not know them.
- qb64pe accepts `PRINT x _NEGATE 1` and prints x: `evaluate` applies the unary operator and joins the blocks, giving the C++ `x-(!(1))`.
- The g++ fold of ADR-1129 rule 3 applies to these too: in `F(v) AND (v = 5 _ANDALSO v > 0)` and `F(v) AND _NEGATE v = 5` the right operand, which calls nothing, is evaluated before F (`eval_order_short_circuit`). `(i = 11 _ORELSE 0) + GI(i)` also calls GI first: that is the `-a + b` fold of #137, not modelled.

## Decision

- The parser has `_ORELSE` and `_ANDALSO` levels below IMP and a `_NEGATE` level between AND and NOT whose operand is parsed at the NOT level, so the forms qb64pe rejects fail to parse. The words are never names in an expression.
- Sema types them as AND (float operands rounded with `qbr`, AND's markup, the _OFFSET rules) with the C type `int`.
- The emitter writes `(-((qbrt_opq_T(a) != 0) && (qbrt_opq_T(b) != 0)))`, the same with `||`, and `(-(qbrt_opq_T(a) == 0))`, T the operand's C type. The identity function and the comparison with 0 keep constant and bitwise operands (`1 OR 2 _ANDALSO x`) clear of gcc's `-Wint-in-bool-context` and clang's `-Wconstant-logical-operand` and `-Wtautological-bitwise-compare` (the last seen in emcc builds). No operand of `_ANDALSO` or `_ORELSE` is hoisted into an evaluation temporary, and a statement that holds one is not pure for kept element addresses (ADR-1220), so no subscript of a skipped operand is checked ahead of time.
- ADR-1129 rule 3 also applies when the right operand of AND is a call-free `_ANDALSO`, `_ORELSE` or `_NEGATE`.
- A CONST using any of the three is rejected.
- `x _NEGATE y` is rejected (a parse error), not reproduced: it is an accident of qb64pe's block joining, not a documented form.

## Consequences

- QB64-PE's compile_tests that use the operators get past them; none passes yet because each fails later on another missing feature (`func_tostr/*`: `_TOSTR$`; `putimage_test`: VIEW; `image/curico_test`, `pcx_test`, `webp_test`: "unexpected '_UNSIGNED'"; `operators_test/op_exp`: "unexpected 'AS'").
- Statements in a SUB or FUNCTION that use `_ANDALSO` or `_ORELSE` compute array element addresses inline rather than from kept addresses.
- An operand that hits another g++ fold (#137) can still be evaluated in a different order than in qb64pe.

## Evidence

`conformance/andalso.bas`, `orelse.bas`, `negate.bas`, `short_circuit_precedence.bas`, `eval_order_short_circuit.bas`; `conformance/errors/andalso_*`, `orelse_*`, `negate_*`, `const_andalso`, `const_orelse`, `const_negate` (each compiled with qb64pe 4.5.0 and rejected by it); qb64pe 4.5.0 `source/qb64pe.bas`: `isoperator`, `operatorusage`, `fixoperationorder_rec$` (the duplicate-operator checks and the NOT exception), `evaluate$` (operatorusage 3 and 6).
