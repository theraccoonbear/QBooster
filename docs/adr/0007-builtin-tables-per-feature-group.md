# ADR-0007: Builtin functions and statements come from per-group tables

- **Status:** Accepted
- **Date:** 2026-12-15
- **Related:** issues #3, #4, #5

## Context

M2 adds about sixty builtin functions and a dozen statements, and later milestones add many more (graphics, sound, memory). Hard-coding each one in the parser, sema and emitter spreads one feature across three files and makes parallel work on different groups conflict.

## Decision

- A feature group is one file, `compiler/src/bi_<group>.c`. It defines `<group>_funcs[]` (Builtin) and `<group>_stmts[]` (StmtDef), and is listed once in `compiler/src/groups.def`. `registry.c` looks names up.
- An entry gives the runtime function name, parameter kinds (`S L Q R D F N`, lower case for optional) and result type. With no hooks, typing, argument conversion and the libqb "passed" mask of optional arguments are generic.
- Hooks (`type`, `emit` for functions; `parse`, `sema`, `emit` for statements) override any step. They are used where qb64pe's typing is irregular (SIN and the other float functions, ABS, HEX$, STRING$) or the syntax is not a plain argument list (OPEN, LINE INPUT #, MID$ statement, RANDOMIZE USING).
- Core control flow (IF, FOR, DO, SELECT, GOTO, EXIT, SUB/FUNCTION, ON ERROR, RESUME, PRINT) stays in parser.c, sema.c and emit.c, because it needs labels, scopes and the statement layout.
- Name resolution order in an expression: a parameter of the current SUB or FUNCTION, CONST, variable, user FUNCTION, builtin, then an implicit variable. A parameter shadows a module CONST of the same name (`shadow_param`); a DIM of a CONST name is an error.

## Consequences

A new builtin is usually one table line plus a runtime function. Typing rules that differ from the generic ones must be written as hooks and pinned by a conformance case; the generic path must not be bent to fit one function.

## Evidence

`compiler/src/ext.h`, `registry.c`, `bi_str.c`, `bi_math.c`, `bi_err.c`, `bi_file.c`, `bi_env.c`; `conformance/math_funcs.bas`, `str_funcs.bas`.
