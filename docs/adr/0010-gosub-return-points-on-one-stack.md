# ADR-0010: GOSUB return points live on one program-wide stack

- **Status:** Accepted
- **Date:** 2026-12-15
- **Related:** issue #11, ADR-0006

## Context

qb64pe compiles `GOSUB label` to `return_point[next_return_point++] = N; goto LABEL_x; RETURN_N:;` and each plain `RETURN` to a copy of a switch over the return points of the enclosing SUB, FUNCTION or module code (`ret<N>.txt` in the `-z` output, `xgosub` and the `RETURN` branch in `source/qb64pe.bas`):

```
if (next_return_point) { next_return_point--; switch (return_point[next_return_point]) { case N: goto RETURN_N; ... } }
error(3);
```

Findings, each pinned by a blessed case:

- The stack is one array for the whole program. A SUB's `RETURN` pops the point its caller's `GOSUB` pushed; that point is not in the SUB's switch, so the pop is lost and error 3 is raised (`gosub_errors`).
- An empty stack is error 3, in the module and in a SUB (`gosub_errors`).
- ON ERROR handling pushes nothing: the handler's `GOSUB`/`RETURN` pair is balanced on the same stack, and an error inside a GOSUB block that RESUME NEXT continues leaves the stack intact (`gosub_errors`).
- Labels are local to the module or to one SUB/FUNCTION, so a GOSUB inside a SUB targets a label of that SUB, and recursion within one scope works (`gosub_basic`, `gosub_forms`).
- `RETURN label` is a compile error inside a SUB or FUNCTION; at module level it discards a point and jumps to the label.

## Decision

- `GOSUB` emits `qbrt_gosub_push(N)` and `goto LBL_x`, then the label `RET_N:;`. N numbers every GOSUB in the program from 1.
- `RETURN` emits `qbrt_gosub_pop(&rp)` and a switch over the GOSUBs of the same function, falling through to `qbrt_error(3)`, so the usual statement-end check handles the error. `RETURN label` pops and jumps to `LBL_label`, or raises error 3 on an empty stack.
- The stack is a growing array in `runtime/core/qbrt_gosub.c`, shared by every function, as in libqb.
- The `RET_N` labels of a function are emitted only when it contains a plain `RETURN`, so the generated C has no unused label.
- Not supported: `ON expr GOSUB` (a separate statement, not needed by SSS). A `RETURN label` with an empty stack raises error 3 and continues after the statement; qb64pe decrements its unsigned stack pointer anyway and jumps, which corrupts later returns, so no case pins it.

## Consequences

A RETURN in a SUB that is reached with the caller's GOSUB open silently consumes that point, exactly as in qb64pe; `gosub_errors` documents it.

## Evidence

`conformance/gosub_basic.bas`, `gosub_forms.bas`, `gosub_errors.bas`; `conformance/errors/return_label_in_sub.bas`, `gosub_undefined.bas`; `runtime/core/qbrt_gosub.c`. The pending `gosub_arrays.bas` is the original settings-probe case with arrays (arrays: issue #6).
