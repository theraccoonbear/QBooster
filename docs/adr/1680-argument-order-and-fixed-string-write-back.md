# ADR-1680: argument order and write-back of `STRING * n` arguments

- **Status:** Accepted
- **Date:** 2026-12-27
- **Related:** #680, #534; ADR-0013, ADR-1534

## Context

One variable passed as several by-reference arguments to a SUB gave a result that depended on the host (the first version of `fixstr_param_const`). The generated C wrote `S(qbrt_fixstr_ref(v, 6), qbrt_fixstr_ref(v, 6))`. C leaves the order of a call's arguments unspecified: gcc on x86-64 evaluates them right to left, other compilers and targets left to right. `qbrt_fixstr_ref` records the copy, and the records were written back in reverse order of creation at the end of the statement, so which parameter's value the variable kept followed the host.

What qb64pe 4.5.0 does, from `conformance/argalias_*` blessed with it and the C++ it generates:

- A SUB's `STRING * n` parameter is entered with a copy of the string (the prologue copies a fixed, temporary or read-only string) and the callee's exit writes it back (`qbs_set` into the original, truncated or padded), parameters in order. One variable passed twice keeps the last parameter's value, whatever order the callee assigned them in.
- The copy is made on entry, after every argument was evaluated, so an argument that runs a FUNCTION changing the variable is seen by the callee. The arguments themselves are evaluated right to left (see `eval_order_*`).
- A FUNCTION's write-back happens when it returns, not at the end of the statement: in `PRINT f1(v); f2(v)` the second call sees the first call's result.
- Numeric, variable-length string, array element and TYPE field arguments are passed by address, and passing one variable twice gives the callee two names for the same storage (`argalias_num`).

## Decision

A call with a `STRING * n` argument is emitted as one comma expression: the arguments with an effect run first, right to left, into temporaries (the existing sequencing, now with a point at its end that makes the last one a temporary too); then the `qbrt_fixstr_ref` copies are made, last parameter first, each into a temporary; then the call. The write-backs run in the reverse order of the copies, so the first parameter is written first and the last wins. A FUNCTION call also takes the temporary-string mark before the copies, stores its result in a temporary and calls `qbrt_fixstr_flush(mark)` right after the call. A SUB statement with one `STRING * n` argument and no argument that runs a FUNCTION is unchanged, and so is a call with none.

## Consequences

- Generated C for calls with `STRING * n` arguments is longer: a temporary per copy, and for a FUNCTION one more for the result and the mark.
- Other runtime calls that take a `STRING * n` target (`ex_string_target`: INPUT, LINE INPUT, READ and the like) still write back at the end of the statement; their order is not covered here.

## Evidence

`conformance/argalias_fixstr.bas`, `argalias_num`, `argalias_order`, `argalias_entry`.
