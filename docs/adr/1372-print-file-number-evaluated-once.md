# ADR-1372: PRINT # and WRITE # evaluate the file number once; TAB and SPC count in the file for the whole statement

- **Status:** Accepted
- **Date:** 2026-12-24
- **Related:** issue #372; ADR-1272

## Context

qbooster emitted the file-number expression again for every item of a `PRINT #`, `PRINT # USING` or `WRITE #` statement, so a file number with a side effect ran once per item (`PRINT #f, "a"; 1; "b"` with a FUNCTION `f` that prints ran it five times). qb64pe's `xfileprint` and `xfilewrite` emit `tab_fileno=tmp_fileno=<expr>;` once, set `tab_spc_cr_size=2` before it and `tab_spc_cr_size=1` after the last item (`source/qb64pe.bas`). Both are globals in libqb, so a TAB or SPC evaluated anywhere during the statement, in a FUNCTION an item calls included, counts from the file's column. ADR-1272 decided this lexically.

## Decision

- The file number is evaluated once, into a C temporary, by `qbrt_file_ctx_begin(fileno)`, which returns it; every item's `qbrt_file_print` or `qbrt_file_write` and the `USING` part use the temporary.
- `qbrt_file_ctx_begin` also sets the file context that `qbrt_tab` and `qbrt_spc` read (the file number and "in a file"); `qbrt_file_ctx_end` clears it after the last item. TAB and SPC no longer carry the file number as a second argument (`qbrt_tab_file` and `qbrt_spc_file` are gone), and a call inside a FUNCTION that an item calls counts in the file, as in qb64pe.
- As in qb64pe the context is one global: a PRINT # inside such a FUNCTION ends it for the rest of the outer statement.

## Consequences

- ADR-1272's lexical rule for the file context is replaced by this one; the rest of ADR-1272 stands.

## Evidence

`conformance/file_number_once.bas` (side-effecting file number for each form, TAB and SPC in the file number's statement and in FUNCTIONs it calls); `conformance/print_tab_spc_file.bas`; qb64pe.bas `xfileprint`, `xfilewrite`.
