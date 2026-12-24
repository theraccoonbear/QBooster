# ADR-1272: Function names are never implicit variables; CSRLIN, POS, TAB and SPC follow qb64pe's Linux console

- **Status:** Accepted
- **Date:** 2026-12-16
- **Related:** issues #272, #327, #329, #341; ADR-0016

## Context

qbooster had no builtin for 22 functions that qb64pe 4.5.0 registers in `source/subs_functions/subs_functions.bas` (CSRLIN, POS, TAB, SPC, PEEK, VARPTR, the MBF conversions, ...). Without OPTION _EXPLICIT the bare name became an implicit variable and the name with arguments an implicit array, so a program compiled without a diagnostic and printed a wrong value: `PRINT TAB(3); 1` printed ` 0  1` where qb64pe prints `   1`. Translating `x = NAME` and `x = NAME(1)` for every name in that table also found SCREEN (the `SCREEN(row, column)` function), which #272 did not list.

qb64pe reads a function's name written with a numeric suffix as the function and rejects it ("Name already in use (CSRLIN)" for `CSRLIN!`, also for RND, LEN, POS, TAB, PEEK...), and a function name without `$` written with a `$` as an ordinary string variable (`TAB$(3)` and `PEEK$(0)` are array elements). A function whose name ends in `$` is that function only with the `$` (`MKDMBF` is a variable).

On Linux, libqb's `qbs_print` writes a console page with `std::cout` and returns without touching the page's cursor, and `qbg_sub_locate` and `sub_cls` only write escape sequences. The console page's `cursor_x` and `cursor_y` stay 1, so `func_csrlin` and `func_pos` return 1 always, and `func_tab` and `func_spc` count from column 1 on a page 80 characters wide. Inside PRINT # and WRITE #, qb64pe sets `tab_spc_cr_size = 2` and `tab_fileno`, and TAB counts from the file's column with no width (CR LF and column - 1 spaces when the column is past it), SPC is plain spaces.

## Decision

- Before a name becomes an implicit variable or array, `sema.c` (`reject_function_name`) rejects: a function qbooster does not implement (`the function PEEK is not supported`: CVDMBF, CVSMBF, FILEATTR, FRE, INP, IOCTL$, LPOS, MKDMBF$, MKSMBF$, PEEK, PEN, PLAY, PMAP, SADD, SCREEN, SETMEM, SHELL, STICK, STRIG, VARPTR, VARPTR$, VARSEG), and any builtin's or such function's name with a numeric suffix (`Name already in use (NAME)`, qb64pe's message). A `$` on a function name without one stays a variable.
- CSRLIN and POS(n) are builtins (`bi_gfx.c`, `qbrt_csrlin`, `qbrt_pos`): POS is 1 on the console and CSRLIN is 1 unless VIEW PRINT set it (ADR-1327). TAB and SPC are string builtins (`bi_str.c`; `qbrt_tab`, `qbrt_spc` in `qbrt_print.c`), usable anywhere as in qb64pe: on the console a port of `func_tab` and `func_spc` with the cursor at column 1, error 6 outside -32768 to 32767. A TAB or SPC call inside a PRINT # or WRITE # statement is emitted as `qbrt_tab_file(fileno, n)` or `qbrt_spc_file(n)`, which count from the file's column (`qbrt_file_column`).
- On a page other than the console (a SCREEN text page, an image) CSRLIN, POS, TAB and SPC fail fast (`<NAME> on a text page`, `... on a graphics image`; ADR-0016): qbooster does not track a page's text cursor.
- An item of PRINT [#n,] USING that is a TAB or SPC call, which qb64pe prints outside the format, is rejected: `TAB in PRINT USING is not supported yet`.
- The real implementations of the rejected functions belong to other packages (PEEK, VARPTR and the memory functions #341, the MBF conversions #329); each removes its name from the list with its cases.

## Consequences

- No function name qb64pe defines compiles as a variable or array, so these programs fail at compile time instead of printing a wrong value.
- The file context of TAB and SPC is decided lexically: a TAB inside a FUNCTION that a PRINT # item calls counts on the console, where qb64pe, whose `tab_spc_cr_size` is a global, counts in the file. No case or SSS code does this.
- `DIM PEEK AS LONG` and the like are still accepted (qb64pe: "Name already in use"); the name is then a declared variable, used consistently.

## Evidence

`conformance/print_tab.bas`, `print_spc.bas`, `print_tab_spc_file.bas`, `print_csrlin_pos.bas`, `fn_names_dollar.bas`; `conformance/errors/unsupported_fn_*.bas`, `fn_suffix_*.bas`, `tab_number.bas`, `tab_print_using.bas`, `spc_print_using_file.bas`, `pos_bare.bas`, `csrlin_args.bas`; `conformance/failfast/csrlin_*.bas`, `pos_*.bas`, `tab_*.bas`, `spc_*.bas`; libqb.cpp `func_csrlin`, `func_pos`, `func_tab`, `func_spc`, `qbs_print`, `qbg_sub_locate`; qb64pe.bas `xfileprint`, `xfilewrite`.
