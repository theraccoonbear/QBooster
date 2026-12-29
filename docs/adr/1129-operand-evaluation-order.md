# ADR-1129: Operands are evaluated in the order g++ gives qb64pe's C++, forced with temporaries

- **Status:** Accepted
- **Date:** 2026-12-15
- **Related:** issues #129, #16, #137, #138; ADR-0002, ADR-0008, ADR-1036

## Context

A FUNCTION can change a by-reference argument, a SHARED variable or other state that another operand of the same expression reads, so the order of evaluation is observable (SSS `backdrop_test` 3.07: `BD_ParseNum%("-.5", btV) <> 0 And Abs(btV + 0.5) < 0.0001 And ...`). qb64pe does not decide that order: it writes C++ expressions (`FUNC_F(__SINGLE_V)+*__SINGLE_V`, `qbs_add(a, b)`, `FUNC_T2(&(pass1=...), &(pass2=...))`) whose operand order C++ leaves unspecified, and its g++ decides. qbooster wrote the same shapes in C, which leaves the order open too, so gcc and clang builds could differ from qb64pe and from each other.

What qb64pe 4.5.0 prints, as built here (g++ 16.2.1, `-O0 -std=gnu++20`, x86-64), found from blessed cases and from g++'s own trees (`-fdump-tree-original` of the C++ qb64pe writes to `internal/temp/main*.txt`):

1. **Binary operators** `+ - * / \ MOD AND OR XOR EQV IMP` and the numeric comparisons: left operand, then right (`eval_order_binary`).
2. **`^`, string `+` and string comparisons** are libqb calls (`pow2`, `qbs_add`, `qbs_equal`, ...): right operand first, since g++ on x86-64 evaluates call arguments right to left (`eval_order_binary`).
3. **AND with a comparison on its right that calls nothing**: qb64pe writes `a AND (b = c)` as `a & -(b == c)`; g++ folds `x & -(cmp)` into `cmp * x` when `cmp` has no side effects, so the comparison is evaluated before the left operand. "Calls nothing" is about qb64pe's C++: variables, TYPE elements, constants, `+ - * / \ MOD` on integers, unary minus and NOT, casts, LEN of a variable, and INT, FIX, CINT, CLNG, CSNG and CDBL of an integer are call-free; an array element (`array_check`), a float operand of `\`, MOD or a logical operator (`qbr`), `^`, a string comparison, a FUNCTION and the other builtins (ABS, SGN, INT of a float: `std::floor`, ...) are calls. OR and XOR are not folded. A comparison on the left is evaluated first anyway (`eval_order_and`). The same fold applies to a call-free `_ANDALSO`, `_ORELSE` (`-(b && c)`, `-(b || c)`) or `_NEGATE` (`-(!(b))`) on the right of AND (`eval_order_short_circuit`, ADR-1325).
4. **Arguments** of FUNCTIONs, SUBs and builtins (`MID$`, `INSTR`, `STRING$`, `_RGB32`, ...): right to left. A variable passed by reference is not evaluated; an element passed by reference evaluates its subscripts when its address is taken (`eval_order_args`).
5. **Array subscripts**: qb64pe sums `array_check` terms, left to right (`eval_order_args`).
6. **Assignment to an array element**: qb64pe computes the offset in a statement of its own (`tmp_long=array_check(...)`), so the subscripts come before the value. **Assignment to an element of a TYPE** (`p.x`, `q(i).x`, `q(i).s`): qb64pe writes `element = value`, which C++17 sequences value first, or `qbs_set(element, value)` for a string (rule 4), so the value comes before the subscripts (`eval_order_assign`).

Except for the array-element case of rule 6 (two statements) and the numeric TYPE-element case (C++17 sequences the right operand of `=` first), these orders are g++ choices that C++ does not require: another compiler, or another GCC version, may evaluate qb64pe's C++ differently (not checked here). Rule 3 in particular is a fold seen with GCC 16.2.1. The cases say so in their headers.

g++ folds more than rule 3. With unary minus, NOT or a comparison as an operand it rewrites `-a + b` as `b - a` (`-T(1) + T(2)` calls `T(2)` first), `-a - -b` as `b - a`, `-a * -b` as `b * a` when `a` calls nothing, and others; which ones apply depends on the operand types and on the type the result is converted to. They are not modelled (#137). A whole TYPE assignment is modelled in rule 7.

7. **Whole TYPE assignment** (`q(i) = r(j)`, `p = r(j)`, `q(i) = p`, `q(i).n = r(j).n`): qb64pe writes one statement per part, each with both subscripts evaluated again, source first. The parts are each STRING (not fixed-length) element and each run of memory between them; a nested TYPE that holds strings is walked in place, ending a run before and after it, and an array of such TYPEs is walked element by element. `TYPE (x AS INTEGER, s AS STRING)` is 2 parts, `(a, s, b, t, c)` is 5, `(x, n AS (x, s), y)` is 4. A TYPE without strings is one part (`type_assign_subscripts`). The emitter writes the parts the same way only when a subscript calls a FUNCTION; otherwise it copies the value once.

## Decision

- The emitter (`compiler/src/emit.c`, "evaluation order") orders the operands of a binary operator, the arguments of a call (FUNCTION, SUB, builtin function, generic builtin statement) and the subscripts of an array element by rules 1 to 5. Where the order can be observed, that is when one operand calls a FUNCTION or a stateful builtin (RND, `_NEWIMAGE`, `_KEYHIT`, `_DEVICEINPUT`, `INKEY$`, `_MOUSEINPUT`, `INPUT$`) and at least two operands are not constants, every operand but the last one evaluated is stored first in a temporary with the comma operator: `(qbt1 = F_F(&V_V_S), qbt1 + V_V_S)`. Temporaries have the operand's C type (`Expr.ct`; `qbrt_str *` for strings; a pointer for an element passed by reference), are declared once per operand with the function's other locals (file-scope statics for the module code), and are named `qbtN`.
- An assignment to a subscripted TYPE element whose value or subscripts call a FUNCTION stores the value in a block-local temporary of the element's type before the element is addressed (rule 6). The address of an array element is taken after the last call of the statement, since the call can resize the array; its subscripts keep their place in the order (ADR-1822).
- Expressions where no FUNCTION or stateful builtin can be observed are emitted as before.

## Consequences

- The order no longer depends on the C compiler: macOS (clang), arm and x86-64 builds print what x86-64 qb64pe prints for the modelled forms (ADR-1036).
- SSS `backdrop_test` passes and joins the ratchet.
- The model follows g++ folds only as far as rule 3; an expression that hits another fold (#137) can still differ from qb64pe. A builtin statement with its own emit hook (`OPEN`, `LINE`, ...) keeps C's order for its arguments, except those that take the address of an array element (ADR-1822).
- If qb64pe's compiler changes (another GCC version, or clang on macOS), qb64pe's own output can change for these forms; the cases pin the x86-64 g++ behaviour.

## Evidence

`conformance/eval_order_binary.bas`, `eval_order_and.bas`, `eval_order_args.bas`, `eval_order_assign.bas`; the C++ qb64pe writes for them; `g++ -O0 -std=gnu++20 -fdump-tree-original` on that C++ (rule 3: `(int64)((-(FUNC_F(__SINGLE_V)!= 0 ))&(-(*__SINGLE_V== 5 )))` becomes `(*__SINGLE_V == 5.0e+0) * -(FUNC_F (__SINGLE_V) != 0)`); `make sss-test` (`backdrop_test`).
