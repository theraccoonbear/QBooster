# ADR-1077: REDIM _PRESERVE, implicit arrays, OPTION BASE and $DYNAMIC follow qb64pe's generated code, including where it differs from the documented forms

- **Status:** Accepted
- **Date:** 2026-12-15
- **Related:** issues #77, #78, #16; ADR-0011

## Context

ADR-0011 left REDIM _PRESERVE, `DIM a()` without bounds, implicit arrays, OPTION BASE and `$DYNAMIC`/`$STATIC` unsupported. qb64pe 4.5.0 was run on each form (conformance cases listed below), and its generated C++ read:

- **REDIM _PRESERVE** copies `min(old total, new total)` elements in memory order (first subscript fastest), so for more than one dimension, or a changed lower bound, elements keep their position in memory, not their subscript. STRING arrays copy the strings; elements beyond the copy are empty or zero. An erased or never-allocated array is simply allocated; a static array raises error 10. Changing the number of dimensions is a compile error ("Cannot change the number of elements an array has!").
- **`DIM a()` and `REDIM a()`** declare a plain variable `a`, not an array. A later `REDIM a(1 To 3)` makes a separate array; `UBound(a)` before it is the implicit array of the next item. In a SUB, `DIM SHARED a()` shares only the variable.
- **Implicit arrays** (`x(5) = 1` with no DIM, also `UBOUND(x)` and a whole-array argument `Foo x()`, which gives one dimension): type from the suffix, else SINGLE; OPTION _EXPLICIT rejects them at compile time. At module level the array is static, bounds `OPTION BASE` to 10 in every dimension, allocated at start. In a SUB or FUNCTION the array is local and not allocated: every subscript raises error 9 until a REDIM.
- **OPTION BASE 0|1** applies from its position in the source (SUBs included, by their position) to DIM and REDIM bounds written without `TO`, and to implicit arrays. A bare literal `0` stays `0 TO 0` under base 1 (`qb64pe.bas`: `e3base$ = "0"`), per dimension. Any other value is a compile error.
- **`'$DYNAMIC` / `'$STATIC`** (and `REM $DYNAMIC`) switch, from their position on, whether a DIM with constant bounds makes a dynamic array (REDIM allowed, ERASE frees, a repeated DIM raises error 10). Under `$DYNAMIC` an implicit module array is dynamic and allocated by a DIM of its bounds inserted before the statement that first uses the name, so it does not exist if that statement did not run and raises error 10 if it runs twice.
- A DIM with constant bounds inside a SUB or FUNCTION is allocated on entry but is not flagged static: REDIM is allowed and ERASE frees it, whatever `$STATIC` says (`arr_sub_local`).

## Decision

- The parser tracks `$DYNAMIC` and OPTION BASE in source order and stamps every statement (`Stmt.dyn`, `Stmt.base`); the default lower bound is written into the bounds at parse time. Metacommands in comments reach the parser only on a line of their own (`'$DYNAMIC`, `Rem $DYNAMIC`).
- `DIM name()` and `REDIM name()` declare the variable. In a TYPE, `name()` is an error.
- Sema creates an implicit array on the first `name(...)` use that is no array, SUB, FUNCTION or builtin (and for LBOUND/UBOUND and `name()` arguments), unless OPTION _EXPLICIT is on. Under `$DYNAMIC` the array is recorded on the statement (`Stmt.implicit`) and the emitter writes `qbrt_arr_dim(.., 0, bounds)` before it.
- `qbrt_arr_redim_preserve` implements _PRESERVE: static arrays raise error 10, unallocated arrays are allocated, otherwise the new array is allocated and the first `min` elements copied. The strings of a STRING array are taken over instead, with the same result, so a step costs what it adds and not all the text (#795, `scripts/alloc-count-test.sh`); as qb64pe's copies, they no longer belong to a FIELD (`arr_preserve_field`).
- A local array with constant bounds is set up with `qbrt_arr_dim(.., 0, ..)` (not static) unless it is a STATIC array.

## Consequences

- `PRINT Nope(1)` no longer fails without OPTION _EXPLICIT: it reads an implicit array, as qb64pe does. `conformance/errors/unknown_function` now has OPTION _EXPLICIT.
- A SUB that uses an undeclared array name works on its own unallocated local array, so the common mistake of using a module array without SHARED is silent, as in qb64pe.
- Not done: `OPTION _EXPLICITARRAY`; the order in which `$DYNAMIC` implicit creation is inserted for the conditions of loops (the statement owning the condition gets the DIM); a negative count in REDIM _PRESERVE (qb64pe goes on to an out-of-memory error, as for REDIM).

## Evidence

`conformance/arr_preserve`, `arr_preserve_multi`, `arr_preserve_str`, `arr_preserve_str_move`, `arr_preserve_field`, `arr_preserve_erased`, `arr_dim_nobounds`, `arr_implicit`, `arr_implicit_sub`, `arr_implicit_dynamic`, `arr_option_base`, `arr_dynamic_meta`, `arr_sub_local`; `conformance/errors/option_base_value`, `redim_preserve_dims`, `implicit_array_explicit`; `source/qb64pe.bas` (`OPTION BASE`, `dim2`, the DIM parser) and the REDIM _PRESERVE and implicit-array blocks of the C++ it generates.
