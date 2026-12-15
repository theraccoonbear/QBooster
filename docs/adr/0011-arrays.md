# ADR-0011: Arrays are runtime descriptors laid out and checked as qb64pe's generated code does

- **Status:** Accepted
- **Date:** 2026-12-15
- **Related:** issue #6, issue #16, ADR-0002, ADR-0007, ADR-0008

## Context

SSS declares arrays at module level (`DIM SHARED x(1 To K) AS ...`, up to 2-D in the modules its tests include), REDIMs local arrays in SUBs, and passes whole arrays (`held() AS INTEGER`, `pool$()`) to SUBs and FUNCTIONs. The pending cases from PR #21 pin the behaviour of the issue's forms; further cases were blessed for the rest.

What qb64pe 4.5.0 generates (`qb64pe -z`, then `internal/temp/main*.txt`, `maindata.txt`, `data*.txt`) and what its runtime does:

- An array is a `ptrszint` descriptor: data pointer, flags (1 allocated, 2 static), and per dimension a lower bound, a count and a stride. The first subscript varies fastest (column-major); the last dimension sits first in the descriptor.
- A subscript is `array_check(subscript - lbound, count)` per dimension, summed with strides. `array_check` compares unsigned, raises error 9 and returns 0 when out of range, so a failed read gives element 0. A float subscript is converted with `qbr()` first. An assignment to an element computes the offset first and stores only `if (!is_error_pending())`.
- DIM with constant bounds allocates in `maindata.txt` (module) or the SUB's `data*.txt` (on each call), never at the DIM statement. Any other DIM, and REDIM, allocate at the statement: REDIM raises error 10 on a static array; DIM raises error 10 on an allocated array (`conformance/arr_dup`). A count of zero or less raises error 5; a count of zero still allocates (`arr_bound_err`); a negative one goes on to an unhandled "Out of memory", so it is not pinned.
- ERASE zeroes a static array and frees a dynamic one, leaving count 0 and `data` pointing at `nothingvalue`; LBOUND/UBOUND then raise error 9 (`func_lbound`/`func_ubound` in libqb.cpp), as does every subscript (`arr_erase`, `arr_erase_error`).
- LBOUND/UBOUND are typed _INTEGER64; their dimension argument is rounded to even (`UBOUND(m, 1.5)` is dimension 2) and a dimension outside the array raises error 9.
- Whole arrays are passed as the descriptor pointer. Elements are passed like variables: by reference when unparenthesised and of the parameter's type; a STRING element is passed by reference even in parentheses (`arr_param_more`).

## Decision

- The runtime type is `qbrt_array` (`runtime/core/qbrt.h`): data, flags (allocated, static, string), number of dimensions, element size, and lower bound, count and stride per dimension in subscript order. At most 8 dimensions (`QBRT_ARR_MAXDIMS`; sema rejects more).
- Every array is set up unallocated with `qbrt_arr_init` when its scope starts (module arrays in `qbrt_program()` after the CONSTs, local arrays on entry to their SUB or FUNCTION), with `data` pointing at a zeroed dummy element (a shared empty string for STRING arrays), so a failed check reads zero as `nothingvalue` does. A static array is then allocated at once with `qbrt_arr_dim(.., 1, ..)`. Local arrays are freed with `qbrt_arr_free` at the end of the call.
- An array is static when it is declared by DIM and every bound is a literal or a CONST combined by operators. The DIM statement of a static array emits nothing; that of a dynamic array calls `qbrt_arr_dim(.., 0, ..)`; REDIM calls `qbrt_arr_redim`. A second DIM of a dynamic array in the same scope refers to the same array.
- An element is `((T *)A->data)[offset]`, with `qbrt_arr_check()` per dimension as above. An assignment is `{ int64_t qbi = offset; if (!qbrt_new_error) element = value; }`. Other statement targets (LINE INPUT #, MID$ statement) write through the element without the guard; after a failed check the runtime call does nothing because an error is pending (`arr_targets`).
- Arrays and scalars have separate names (`x` and `x()` may coexist). An array name without a suffix has the type of an array of that name declared AS, else SINGLE. REDIM of a visible array of the same type reallocates it; otherwise DIM and REDIM declare a new array in the current scope (in a SUB, a module array is visible only when SHARED).
- An array parameter `name()` is a `qbrt_array *`. Its number of dimensions is taken from its first subscripted use in the SUB; LBOUND/UBOUND check the dimension against the descriptor at run time.
- LBOUND, UBOUND and ERASE are the `array` feature group (`compiler/src/bi_array.c`, ADR-0007). DIM/REDIM, subscripts and array arguments stay in parser.c, sema.c and emit.c, because they declare names and change how variables are referenced.
- Subscripts are always checked; `$CHECKING:OFF` is accepted and ignored.

## Consequences

- Behaviour for out-of-range subscripts and erased arrays matches qb64pe where it is defined (the error number, the zero read), and the column-major layout matches what `_MEM` on an array will need (#15).
- A STRING array costs one allocation per element. A statement target whose runtime call writes even with an error pending would write to element 0 or to the shared dummy; the current ones (LINE INPUT #, MID$) do not.
- Done later in ADR-1077: REDIM _PRESERVE and `DIM a()` without bounds (#77); implicit (undeclared) arrays, OPTION BASE, `$DYNAMIC` and `$STATIC` (#78). Not done here: STATIC arrays and arrays in TYPEs (#9, `conformance/pending/static_array`); arrays of _UNSIGNED, _BYTE and STRING * n wait for those types (#7, #14; `conformance/pending/arr_init`).
- The number of dimensions of a whole-array argument is not checked against the parameter's use at compile time.

## Evidence

`conformance/arr_bounds`, `arr_byref`, `arr_erase`, `arr_erase_error`, `arr_oob`, `arr_param`, `arr_redim`, `arr_shared` (graduated from `conformance/pending/`), `arr_index`, `arr_types`, `arr_dynamic`, `arr_dup`, `arr_bound_err`, `arr_param_more`, `arr_targets`; `runtime/core/qbrt_array.c`; qb64pe 4.5.0 `-z` output for a probe program; `func_lbound`/`func_ubound` in `internal/c/libqb.cpp`; `array_check` in `internal/c/qbx.cpp`.

## Addendum: element types from #7 and #14

With the unsigned, _BYTE and _OFFSET types (ADR-0014) on main, arrays of those types work like any numeric array (`conformance/int_rng_pattern`, graduated). Arrays of `STRING * n` are rejected with `arrays of STRING * n are not supported yet` (`conformance/errors/fixstr_array`) until #84; `conformance/pending/arr_init` waits for them.

## Addendum: arrays of TYPEs and STATIC arrays

STATIC arrays, arrays of TYPEs and array elements of TYPEs are covered by ADR-0017. Stores into an element of an array of a TYPE are not guarded by the pending-error check, as qb64pe's are not (`conformance/type_oob`).

## Addendum: array extras (ADR-1077)

REDIM _PRESERVE, `DIM a()` (which declares a plain variable), implicit arrays, OPTION BASE and `$DYNAMIC`/`$STATIC` are in ADR-1077. It also corrects the rule above for SUBs: a constant-bounds DIM inside a SUB or FUNCTION is allocated on entry but is not static (REDIM allowed, ERASE frees it).
