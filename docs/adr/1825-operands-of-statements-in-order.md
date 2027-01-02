# ADR-1825: The operands of every statement are ordered before its emit hook writes its text

- **Status:** Accepted
- **Date:** 2026-12-29
- **Related:** issues #825, #822, #129, #137, #599; ADR-1129, ADR-1822

## Context

ADR-1129 orders the arguments of calls and of the statements that have no emit hook of their own. 56 statements have one (`PSET`, `LINE`, `LOCATE`, `OPEN`, `MID$`, `GET` and others), most of which write one call of the runtime with several operands in it. ADR-1822 orders those that take the address of an array element, and only when a FUNCTION of the program is called. For the rest the C compiler decided: gcc on x86-64 evaluates the arguments of a call from right to left, as g++ does for qb64pe; clang from left to right. `PSET (f(1), f(2))` and `LOCATE VAL(INPUT$(1)), VAL(INPUT$(1))` therefore did something else in the browser and on macOS.

Seven forms were wrong with gcc too when a builtin has state: `LINE INPUT #`, `_MEMPUT` (three forms) and `_MEMGET`, whose operands qb64pe takes in another order than the runtime call has them; the graphics `GET`, where qb64pe evaluates the array's subscript twice; and the keyboard `INPUT` into an element of a TYPE, which evaluated the subscripts again for each store.

## Decision

- The place that calls the emit hooks (`emit_stmt_inner`) orders the operands first, for every statement (`hold_stmt` in `compiler/src/emit.c`): `value`, `cond`, `b`, `a`, `args` from the last to the first, then the subscripts of `target`. That is qb64pe's order for every statement that is one call in its C++. The operands go into temporaries with `ex_hold` (ADR-1822), and the hook writes the temporaries. A hook does nothing for it, and a new statement is ordered from the start.
- A statement with another order, or with one C statement for each operand, sets `own_order` in its sema hook and, where it needs to, calls `ex_hold` itself: `SWAP`, `FIELD`, `GET`, `PUT`, `ASC`, `_MEMGET`, `_MEMPUT`, `_MEMFILL`, `_MEMCOPY`; `INPUT`, `READ`, `WRITE`, `CLOSE`. Two need no mark: `ERASE`, whose operands are arrays (a name, or the array of a TYPE as in `ERASE r(i).w`), each erased by a C statement of its own, and `PALETTE USING`, which has one operand.
- What makes the order count:
  - a FUNCTION of the program next to anything that is not a constant;
  - a builtin that changes state, next to another operand that calls anything or can raise an error, or in two subscripts of one element, or in an operand that qb64pe evaluates more than once. An error counts because `INPUT$` and the others do nothing after one. Besides calls these raise one: a subscript of an array or of a member array, `^` whose exponent may have a fraction, and `\` and MOD, unless the divisor is a constant other than 0. Conversions to an integer do not. A plain variable next to it does not count: no builtin changes a variable. `PSET (RND * 640, y)` keeps its text, `PSET (RND * 640, RND * 480)` does not.
- The builtins that change state (`bi_has_effect`) are RND, `INPUT$`, `INKEY$`, `_KEYHIT`, `_MOUSEINPUT`, `_DEVICEINPUT`, `_EXIT`, `_RESIZE`; those that make a handle: `_NEWIMAGE`, `_COPYIMAGE`, `_LOADIMAGE`, `_LOADFONT`, `_CLIPBOARDIMAGE`, `_OPENCLIENT`; `_FILES$`, SHELL, `_SHELLHIDE` and the dialogs. TIMER, EOF, LOC and others that only read state are not in the list: they are ordered when they stand next to one that is. A builtin that gets state later is added there.

## Consequences

- The browser build, macOS and the native build evaluate the operands in the same order, qb64pe's.
- A program without such operands has the same C as before. Checked with the compiler before and after: of 1048 conformance cases and in-repository programs that existed before, 2 changed (`gfx_paint`, `elem_ref_wave`, which call a FUNCTION there); no app and none of the gallery's games; of the 102 programs of SSS 7, all in statements that call a FUNCTION; of the IDE's source one `LOCATE`.
- Where qb64pe evaluates an operand more than once (`elem_ref_order` lists them), it is evaluated as often, and the last result counts for all of them. qb64pe can use the first for one part of the statement and the last for another, for example the size and the address of `_MEM(a(VAL(INPUT$(1))))`. This is left as it is.
- The folds of g++ inside one operand (#137) are not modelled here either: in `PSET (-f(1) + f(2), f(3))` the colour and the coordinates are taken in qb64pe's order, but `f(1)` and `f(2)` change places. The folds do not reach across the operands of a statement.
- Two operands of which each raises another error are not ordered: `PSET (a(99), SQR(-1))` gives ERR 5 in qb64pe and with gcc, 9 with clang. Ordering every pair of operands that can raise an error would change the C of most programs (#845).
- The bytes of a `STRING * n` operand are copied when its turn comes; qb64pe reads them at the call. It shows when a FUNCTION in the same statement changes that string (#843).
- The order needs no CI job of its own: the wasm jobs already run every conformance case through clang. `scripts/stmt-order-test.sh` (in `make test`, under a second) fails when a statement with an emit hook has no line in the order cases.

## Evidence

- `conformance/stmt_order_gfx` and `stmt_order_file`: every form with a FUNCTION that logs its call, `stmt_order_vars`: a variable next to a FUNCTION that changes it. `stmt_order_gfx_state`, `stmt_order_file_state`, `elem_ref_input_state` and `win_input_dollar_order`: `INPUT$` in several operands, from a file and from the keyboard, read back from the result. `eval_order_handles` and `eval_order_shell`: the builtins added to the list. `stmt_order_errors`: every kind of operand that raises an error, next to `INPUT$`; `eval_order_shell_idiv` and `eval_order_shell_mod`: a division by zero, which ends the program, next to SHELL.
- With the compiler before this change all of them but the `eval_order_shell` cases (skipped there: no shell; the macOS job runs them with clang) fail when built with emcc, and `stmt_order_gfx_state`, `stmt_order_file_state` and `elem_ref_input_state` with gcc.
- Not shown with a builtin, since the program cannot see the result: `_SNDRAW`, `_ICON`, `_SCREENMOVE`. They are covered with a FUNCTION.
