# ADR-1084: READ and INPUT # take any target in qb64pe's store order; STRING * n is a char run in arrays and TYPEs

- **Status:** Accepted
- **Date:** 2026-12-15
- **Related:** issue #84, issue #101, issue #16, ADR-0011, ADR-0013, ADR-0014, ADR-0017

## Context

ADR-0013 limited READ to plain variables of the signed types and `STRING * n` to DIM'd scalars; ADR-0014 rejected READ into _BYTE, unsigned and _OFFSET targets, ADR-0017 rejected `STRING * n` elements of a TYPE, and PR #100 rejected INPUT # into `_UNSIGNED _INTEGER64` and `_UNSIGNED _OFFSET`. What qb64pe 4.5.0 generates (`qb64pe -z`, `internal/temp/main0.txt`; `xread` in `source/qb64pe.bas`) and does:

- READ picks the reader by type: a 64-bit integer target (`_INTEGER64`, `_OFFSET` and their unsigned forms) goes through `func_read_int64` or `func_read_uint64`, every other number through `func_read_float` with the type's width and unsigned flag. INPUT # does the same with `func_file_input_int64`, `func_file_input_uint64` and `func_file_input_float`. An unsigned target rejects a negative item with error 6 unless it is a fraction that rounds to 0; hex, octal and binary items fill the unsigned range (`read_unsigned`, `input_more_targets`).
- An array element target is `tmp_long = array_check(...); if (!is_error_pending()) elem[tmp_long] = func_read_...(...)`: after a failed subscript check nothing is read and the item stays for the next READ or INPUT #.
- A TYPE element target is `*(T *)(udt + offset) = func_read_...(...)` compiled as C++17, which evaluates the right side first: the item is read, then the failed check stores it into element 0.
- A `STRING * n` target is a fixed descriptor over its bytes (`qbs_new_fixed(ptr, n, 1)`) passed to `sub_read_string`, `sub_file_input_string`, `sub_file_line_input_string` or `sub_mid`; after a failed subscript check the call does nothing and the item stays.
- An array of `STRING * n` is n bytes per element, NULs at the start and after ERASE or REDIM; a `STRING * n` element of a TYPE is n bytes inside the value, copied with it. Assignment pads and truncates as for scalars; an array element store is skipped after a failed check, a TYPE element store goes to element 0 (`fixstr_arrays`, `type_fixstr`).

## Decision

- `Expr.fixlen` marks any `STRING * n` value: a variable, an array element (`Var.fixlen` on the array) or a TYPE element (`Field.fixlen`). The length may be a literal or a CONST. `ex_fixstr_ptr` gives its bytes as a `char *`: the variable, `(char *)data + offset * n` for an array element, the `char[n]` member for a TYPE element. Reads are `qbrt_fixstr_get`, stores `qbrt_fixstr_set`; a SUB argument, INPUT #, LINE INPUT # and MID$ use `qbrt_fixstr_ref` through `ex_string_target`, as scalars did.
- A TYPE element `STRING * n` is a `char F[n]` (or `char F[count][n]`) member: zeroed by `_init`, copied with `memcpy` by `_copy`; it does not make the TYPE `has_strings`. An array of `STRING * n` is a `qbrt_array` with element size n and no string flag.
- READ accepts variables, array elements and TYPE elements; a whole TYPE value is a compile error. Numeric targets are stored with `ex_num_store`: an array element offset first and the value only if no error is pending; a TYPE element value first, then the element. `qbrt_read_float` takes flags (1 float, 2 unsigned) like `qbrt_file_input_float`; `qbrt_read_uint64` and `qbrt_file_input_uint64` port `func_read_uint64` and `func_file_input_uint64` over `qbrt_num_to_uint64` (`n_uint64`).
- Passing an array of `STRING * n` as a whole to a SUB is a type mismatch, and REDIM with a different string type is an error, both at compile time.

## Consequences

- `conformance/pending/prog_adventure`, `type_basic` and `arr_init` compile and pass, and graduate. The diagnostics `errors/fixstr_array`, `errors/type_fixstr`, `errors/read_unsigned` and `errors/input_unsigned64` are gone.
- Reading a STRING array element whose subscript check failed gives qbooster an empty string, while qb64pe copies element 0, because `qbrt_str_set` stores nothing while an error is pending and `qbs_set` does not check; this predates the change and holds for variable-length and fixed elements alike. It is left out of the cases here (follow-up issue).
- The C layout of a TYPE is still not qb64pe's packed layout (ADR-0017).

## Evidence

`conformance/read_unsigned`, `read_targets`, `fixstr_arrays`, `type_fixstr`, `input_more_targets`, the graduated `prog_adventure`, `type_basic`, `arr_init`; `conformance/errors/read_udt`, `fixstr_redim`, `fixstr_redim_var`, `fixstr_array_arg`; qb64pe 4.5.0 `-z` output for READ, INPUT #, LINE INPUT # and MID$ on array and TYPE elements; `func_read_uint64`, `n_uint64`, `func_file_input_uint64` in `internal/c/libqb.cpp`, `qbs_set` in `internal/c/libqb/src/qbs.cpp`.
