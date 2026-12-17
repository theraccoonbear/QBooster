# ADR-0006: Runtime errors re-enter the module code; unhandled errors fail fast

- **Status:** Accepted
- **Date:** 2026-12-15
- **Related:** issue #5, ADR-0001

## Context

qb64pe's generated C++ handles runtime errors like this (libqb `error_handle.cpp` and the `-z` output of `conformance/on_error.bas`):

- A failing libqb call sets `new_error` and returns, and calls with side effects do nothing while an error is pending.
- After every statement the code checks for a pending error. With an ON ERROR handler, `fix_error()` re-enters `QBMAIN` with a jump index that selects the handler label.
- RESUME NEXT returns from that nested call to the statement after the failing one; RESUME label jumps within it.
- An error inside a SUB or FUNCTION reaches the same module-level handler.
- Conditions are tested as `cond || is_error_pending()`, so an IF whose condition fails with an error still enters its block before the error is handled.

Without a handler, a console program prints the error, asks `Continue? y/n` and, at end of input, loops forever.

## Decision

- The generated module-level code is the C function `qb_main()`. `qbrt_program()` registers it with `qbrt_set_error_entry()` and calls it.
- Each ON ERROR GOTO label gets a handler number. `qb_main()` starts with a switch on `qbrt_err_dispatch` that jumps to the handler's label.
- After each statement: `if (qbrt_new_error) qbrt_check(line, incl_line, incl_file);`. With a handler set and not already running, `qbrt_check()` records ERR and the lines and calls the entry (re-entry). Otherwise the error is unhandled.
- The check is left out after an assignment, a FOR's start, limit and step, or a SELECT CASE selector that can raise no error, and a condition that can raise none is a plain C test (#166). "Can raise no error" is decided per expression in `emit.c` (`expr_fx`): numeric literals, CONSTs and scalar variables, the operators other than `^`, and SIN, COS, TAN, ATN, ABS, SGN, INT, FIX and `_PI`; array elements, string expressions and every other call count as raising one. This relies on no error being pending when a statement starts, so in a function where an ELSEIF can raise an error, which qb64pe leaves pending into the next statement, every statement keeps the check.
- An error in a FOR's start, limit or step jumps into the loop body after the handler returns, without storing or testing the counter, as qb64pe's `fornext_error` label does; an error in a LOOP WHILE/UNTIL condition is reported at the LOOP line (`stmt_end_errors`).
- RESUME NEXT is `if (qbrt_resume()) return;`. RESUME label is `if (qbrt_resume()) goto LBL_label;`. RESUME outside a handler raises error 20, as in qb64pe.
- RESUME and RESUME 0 (retry, #264) are `if (qbrt_resume_retry()) return;`, which also sets `qbrt_retry`. qb64pe writes each statement as `do{ ... if(!qbevent)break;evnt(line);}while(r);` and each IF, SELECT, CASE, loop and FOR as `S_n:; ...` with `if(qbevent){evnt(line);if(r)goto S_n;}` after the part that can fail; `evnt()` sets `r` from `error_retry` once the handler returns. In a program with a RESUME (retry) (`Program.has_retry`; other programs' code is unchanged), the emitter writes label `retryN:;` in front of a statement when one of its checks can jump there, and every check is followed by `if (qbrt_retried()) goto retryN;`: after `qbrt_check()` at a statement's end, at the top of the block a condition enters (IF, DO WHILE/UNTIL, WHILE, each CASE), and for a LOOP WHILE/UNTIL condition at a label just before it, inside the loop. CASEs are then separate tests ending in `goto sel_endN`, so each has its own label, as qb64pe's do. An ELSEIF's `S_n` is at the end of the block before it, so a retry there jumps to `if_endN` after the IF. A label is not a retry target (qb64pe clears `r` after the `evnt()` at a label): a check there clears `qbrt_retry` (`resume_retry`, `resume_retry_cond`, `elseif_err_retry`).
- Conditions go through `qbrt_cond(mark, value, line, ...)`, which handles a pending error and then reports true, matching `cond || is_error_pending()`.
- An ELSEIF is the exception: qb64pe writes it as `}else{ if (cond){ if(qbevent){evnt(line);...}`, a plain test whose block opens by handling a pending error at the ELSEIF's line. The emitter tests it with `qbrt_cond_free()` (no handling) and, once an ELSEIF of the chain can raise an error, opens each later ELSEIF block with `if (qbrt_new_error) qbrt_check(<ELSEIF line>)`. A false one leaves the error to the next ELSEIF, the ELSE block's first statement or the statement after END IF (#259, `elseif_err`, `elseif_err_sub`, `elseif_err_resume`).
- qb64pe tests a DO WHILE/UNTIL or WHILE condition as `cond || is_error_pending()` and a LOOP WHILE/UNTIL condition as `cond && !is_error_pending()` (UNTIL negating cond), so an error in the condition enters the body at the top of a loop, whether WHILE or UNTIL, and leaves the loop at the bottom. The emitter passes `qbrt_cond()` the go-on test at the top and the leave test at the bottom (`loop_cond_err`, `loop_cond_err_resume`).
- An unhandled error prints `Unhandled Error #N`, the line and the message through `qbrt_plat_error_write()` (platform.h; the headless backend writes it to stderr) and exits with status 1. It never prompts.
- Critical errors (#402). libqb's `error()` ends the program at once, before any ON ERROR handler and whether or not an error is pending, for 11 (`Division by zero`), 256 (`Out of stack space`), 257 and 502 to 518 (`Out of memory`), 259 (`Cannot find dynamic library file`), 260 and 261 (`Sub/Function does not exist in dynamic library`), 270 (`_GL command called outside of SUB _GL's scope`) and 271 (`END/SYSTEM called within SUB _GL's scope`): `gui_alert()` writes `\nRuntime error: MESSAGE` to stderr, then its dialog (in a console run without a dialog tool, a banner on stdout after a blank line), then `exit(0)`. `qbrt_error()` does the same for these codes: it writes that line and exits with status 1, like every fatal error here. `fix_error()` treats 300 to 315 the same way once they reach the statement's end (ADR-1015). The cases are fatal cases (`err_critical_*`); `err_critical_neighbours` shows the codes next to them still reach the handler. Integer `\` and MOD reach error 11 the same way in qb64pe, through `qbx.cpp`'s SIGFPE handler on x86's divide trap; the generated code checks the divisor and calls `qbrt_div_zero()` instead (#410; `idiv_zero_*`, `mod_zero_*`, `idiv_ovf_*`, `mod_ovf_*`, `int_div_minus1`).
- Out of memory is error 7. Where the runtime allocates for a statement (image table, pages, blend tables, `_SNDRAW` staging) it raises 7 with `qbrt_error()`, which returns, so the allocator's caller checks for NULL and unwinds without using it; the error then reaches `qbrt_check()`. Allocation that has nothing to unwind to (string buffers, graphics start-up, the file table) is a critical error and calls `abort()`, as qb64pe does.
- RESUME is accepted only at module level, and labels are local to the module or to one SUB/FUNCTION (qbooster diagnostics).
- ERL (#265) is libqb's `error_erl`, a DOUBLE: `qbrt_check()` copies `qbrt_last_line` into it when it runs the handler, and RESUME leaves it. qb64pe writes `last_line=N;` right after `LABEL_N:;`, so every line number, in the module or a SUB or FUNCTION, is a label statement that sets `qbrt_last_line`. A line number on the first CASE's line is kept with the SELECT (`Stmt.body`) and passed after the selector, as qb64pe places it; one on any other block keyword's line ends the block before it. qb64pe also calls `evnt()` at every label, which handles a pending error there; one can be pending at a statement's start only in a function where an ELSEIF can raise an error (`full_checks`) or after RETURN label, so the emitter checks at a label in those two cases (`erl`, `cond_err_erl`).

## Consequences

- The fail-fast exit is a deliberate deviation from qb64pe. A conformance case cannot pin the `Continue?` loop, and a hang is worse than an exit for tests and CI.
- Programs whose output depends on what happens after an unhandled error do not match. No SSS console test relies on that.
- Re-entry nests one C call per handled error until RESUME NEXT returns; a handler that loops back with GOTO instead of RESUME keeps nesting, as in qb64pe.

## Evidence

`conformance/on_error.bas`, `err_critical_*.bas`, `loop_cond_err.bas`, `loop_cond_err_resume.bas`, `elseif_err.bas`, `elseif_err_sub.bas`, `elseif_err_resume.bas`, `select_cond_err.bas`, `erl.bas`, `cond_err_erl.bas`, `file_errors.bas`, `math_funcs.bas`, `str_funcs.bas`; `runtime/core/qbrt_error.c`; `conformance/errors/resume_in_sub.bas`.
