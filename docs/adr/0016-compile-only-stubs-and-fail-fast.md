# ADR-0016: Forms the headless runtime cannot reproduce fail fast; forms with a headless answer are blessed

- **Status:** Accepted
- **Date:** 2026-12-15
- **Related:** issues #10, #13, #16; ADR-0004, ADR-0005, ADR-0007

## Context

The SSS console tests include source files that reference graphics, input and device statements and functions the tests never execute (a debug overlay, the pad and keyboard readers, the font sheet). The compiler has to accept them and the runtime has to link them. Some of these forms can still be reached in a console run, and qb64pe's behaviour with no window is observable: with `$CONSOLE:ONLY` and no display it reports two devices (keyboard and mouse), no pending input, and error 5 for out-of-range arguments (`conformance/input_devices.bas`, `input_range.bas`); `_CONSOLE ON/OFF` does not change what PRINT writes, and PRINT with `_DEST` on a text page writes nothing (`conformance/console_state.bas`).

A stub that guesses a value no case pins would let a program run and print something qb64pe does not.

## Decision

- Every graphics and input form is declared in a feature group (`bi_gfx.c`, `bi_input.c`) and calls a `qbrt_*` function; nothing is a silent no-op by omission.
- A form whose result with no window is observable in qb64pe is implemented to match it and pinned by a blessed case: the device and key functions (their values and their error 5 ranges), `_CONSOLE ON/OFF`, `_DEST`/`_SOURCE`/`_CONSOLE` and the other graphics statements through the `gfx_*` cases.
- A form the runtime does not implement calls `qbrt_unimplemented(what)`: the message `qbrt: not implemented: <what>` goes to stderr and the process exits with status 1. Examples: COLOR on a SCREEN 0 text page, `_PRINTSTRING` on a text destination, `_NEWIMAGE` with a mode other than 32, `_PUTIMAGE` from a text image or onto itself, PRINT to a 32-bit image, game controller devices.
- `conformance/failfast/NAME.bas` proves each fail-fast message: the first line is `' expect: <message>`, and `scripts/conformance.sh` requires exit status 1 and that line as the first line of stderr. A compile-time rejection (wrong argument count or type, malformed LINE) has a `conformance/errors/` case instead.
- Input state comes from `runtime/platform.h` (`qbrt_plat_key_down`, `qbrt_plat_key_hit`, `qbrt_plat_joystick_count`); the headless backend reports none held, none hit and no joystick.
- Audio statements are not part of this change; they are tracked with #14.

## Consequences

A program that reaches an unimplemented form stops at once with a message naming it, instead of continuing with a made-up result. Each interactive backend later replaces the three platform calls, and the fail-fast forms are removed one at a time as cases pin their behaviour. The colour functions return `QT_LONG` until `_UNSIGNED LONG` exists in the compiler (qb64pe types them `_UNSIGNED LONG`).

## Evidence

`conformance/input_devices.bas`, `input_range.bas`, `console_state.bas`, `gfx_*.bas`; `conformance/failfast/`; `conformance/errors/gfx_*.bas`, `input_*.bas`; `runtime/core/qbrt_input.c`, `runtime/gfx/README.md`.

## Addendum: game controllers (#56)

Game controller devices no longer fail fast and `qbrt_plat_joystick_count` is gone: the runtime keeps libqb's device table and the backend reports controllers through `qbrt_plat_pad_poll` (ADR-1056).
