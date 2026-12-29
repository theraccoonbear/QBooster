# ADR-1087: ON expr GOTO/GOSUB, _DELAY, and RETURN label on an empty stack

- **Status:** Accepted
- **Date:** 2026-12-15
- **Related:** issues #86, #87, #16; ADR-0005, ADR-0012

## Context

Findings from qb64pe 4.5.0 (`xongotogosub` in `source/qb64pe.bas`, `sub__delay` in `internal/c/libqb/src/datetime.cpp`), each pinned by a blessed case:

- `ON expr GOTO/GOSUB l1, l2, ...` evaluates the selector once into an `int32`: a float goes through `qbr_float_to_long` (ties to even, so `2.5` selects 2 and `3.5` selects 4; `-0.5` is 0), an integer by C conversion (a `_UNSIGNED LONG` of 4294967295 is -1; a `_INTEGER64` wraps to its low 32 bits). 1..n jumps or calls; 0 and values above n fall through; a negative value raises error 5 and falls through (`on_goto`, `on_gosub`). Each GOSUB target has its own return point, and a failed selector pushes nothing.
- `_DELAY seconds` raises error 5 for a negative count and for one above 2147483.647, and otherwise waits for the given time (`delay_basic`, `delay_errors`). `TIMER` has a resolution of about 1/64 s, so a case may check only a lower bound with a margin.
- `RETURN label` compiles to `if (!next_return_point) error(3); next_return_point--; goto LABEL_x;`. On an empty stack the error is raised, the unsigned pointer wraps to 0xFFFFFFFF, and the jump still happens; the pending error is handled when the label is reached, before the statements after it run (`return_label_empty`: with a handler and RESUME NEXT, the handler runs first and the program continues at the label). The wrapped pointer makes every later GOSUB write outside `return_point[]`: undefined behaviour, which no case can pin.

## Decision

- `ON expr GOTO/GOSUB` is one statement (`ST_ON`) holding one synthetic GOTO or GOSUB per label, so labels, scopes and return points use the existing paths. The emitted C converts the selector as above, compares it with 1..n, and raises error 5 when it is negative.
- `_DELAY` is `qbrt_delay(double)`, with qb64pe's two range checks, calling the new `qbrt_plat_sleep_ns()` in `platform.h`. The headless backend sleeps on the monotonic clock. The audio queue drains against the same clock, so `QBRT_AUDIO_DRAIN=realtime` works with a real wait and the default (accumulating) mode is unchanged.
- A conformance case may set environment variables for its run with `' env: NAME=VALUE` lines among its first ten lines; `scripts/conformance.sh` applies them, qb64pe is not affected. `snd_raw_drain` uses `QBRT_AUDIO_DRAIN=realtime`.
- `RETURN label` on an empty stack raises error 3 and jumps to the label, as qb64pe does, but leaves the stack empty instead of wrapping the pointer. The label is checked for a pending error on arrival (emitted only for labels that a RETURN label targets, and for those of an ON ... GOTO or GOSUB whose selector can raise an error, which qb64pe also handles at the label: `on_goto_err`, #848). Behaviour after the underflow in qb64pe is undefined, so qbooster's choice (a later GOSUB works) is not blessed.

## Consequences

- `_LIMIT` and `SLEEP` are not added; they belong to #58.
- `_DELAY` really waits, also in the default headless mode, as qb64pe does; programs that call it are slow in proportion.
- A program that relies on the underflow corruption in qb64pe behaves differently here by design.

## Evidence

`conformance/on_goto.bas`, `on_gosub.bas`, `delay_basic.bas`, `delay_errors.bas`, `return_label_empty.bas`, `snd_raw_drain.bas` (graduated; its runtime driver is deleted), `conformance/errors/on_*.bas`, `delay_string.bas`; `make test`, `make rt-test`.
