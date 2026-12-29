# ADR-0008: String temporaries are freed to a mark; arguments are passed as qb64pe passes them

- **Status:** Accepted
- **Date:** 2026-12-15
- **Related:** issue #3, ADR-0002

## Context

String expressions create temporaries. With SUBs and FUNCTIONs, a statement can call a FUNCTION whose own statements must free their temporaries without freeing the caller's, and a string FUNCTION's result must survive its own cleanup.

qb64pe passes every SUB/FUNCTION argument by reference. A numeric variable of the parameter's type, written without parentheses, is passed as itself; any other numeric argument is converted to a copy (`&(passN = value)` in the generated C++). A string argument is the `qbs *` the expression evaluates to, with no copy (`conformance/sub_byref.bas`):

- a string variable in parentheses is still passed by reference;
- libqb functions "pass on" their argument when the result is the whole of it (`qbs_add` with an empty operand, `qbs_left`/`qbs_right`/`func_mid` of the full length, `qbs_ltrim`/`qbs_rtrim` with nothing to trim, `qbs_ucase`/`qbs_lcase` of an empty string), so `Bump t + ""` changes `t`.

## Decision

- Every generated function takes `size_t qbm = qbrt_tmp_mark()` on entry and calls `qbrt_tmp_free_to(qbm)` after each statement that can make a temporary; a numeric statement without strings or calls (other than the builtins listed in ADR-0006) leaves the call out (#166). Released temporaries and freed variables with a 64-byte buffer are kept in a pool for reuse, at most 4096 of them, about 0.5 MB (#790: a procedure with a local string array of 1,000 elements, called often, took most of its time in `malloc` and `free` when the pool held 64). A string FUNCTION returns `qbrt_str_ret(RES)`, which turns its result variable into a temporary of the caller.
- Numeric parameters are C pointers. A same-type unparenthesised variable is passed as its address; any other argument as a C99 compound literal `&(T){converted value}`, converted as a store would be.
- A string variable argument, in parentheses or not, is passed as itself. Other string expressions are passed as they evaluate. The runtime string functions pass on their argument in the same cases as libqb.
- A string element of an array, or of a TYPE value, that a statement passes to a SUB or FUNCTION, or holds while it calls one, is *pinned* (`qbrt_str_pin`): it gets a place on the stack of temporaries, and a `REDIM` or `ERASE` of its array in the meantime leaves it to be freed when the statement ends (#797). The parameter keeps the text it had, and a store through it is not seen in the array. `REDIM _PRESERVE` gives the new array a copy of such an element instead of the string itself. qb64pe reads the freed string there: it prints the old text until a new string takes its place, so only that part is in `conformance/arr_elem_ref_redim`. A numeric, `STRING * n` or TYPE element is passed as a pointer into the array's memory, and that memory is kept in the same way (`qbrt_arr_pin`; #807, `conformance/arr_elem_ref_redim_num`). No pin is made for an array that no called procedure can resize: one that is allocated once (constant bounds, at module level or STATIC; ERASE empties its strings in place, `conformance/arr_elem_ref_erase`), and a local array that its procedure never passes whole. A string element of a TYPE value is always pinned, whatever holds the value: `SWAP` of two records exchanges the strings themselves, so the string can end up in a record that is freed, as a local one or one of an array (`runtime/tests/host/member_string_held.bas`, which fails under `--sanitize address` without the pin; qb64pe reads freed memory there). A pin costs 5 to 8 ns on the i7-6700. The element that a statement stores into is not pinned: its address is taken after the last call (ADR-1822).

## Consequences

Assigning to a string parameter can change a caller's variable through an expression such as `t + ""`, as in qb64pe. Temporaries live until the end of the statement that made them, so a loop of many statements does not grow the stack.

## Evidence

`conformance/sub_byref.bas`, `func_return.bas`, `sub_scope.bas`, `arr_elem_ref_redim.bas`, `arr_elem_ref_redim_num.bas`; `runtime/core/qbrt_string.c`; libqb `qbs.cpp` and `string_functions.cpp`.
