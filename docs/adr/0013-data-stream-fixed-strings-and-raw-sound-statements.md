# ADR-0013: DATA is one byte stream built by the lexer; STRING * n is a char array

- **Status:** Accepted
- **Date:** 2026-12-15
- **Related:** issue #14, ADR-0004, ADR-0005, ADR-0006, ADR-0007, ADR-0012

## Context

qb64pe compiles every DATA line, in source order across the module and all SUBs, into one byte stream, and READ and RESTORE work on a byte offset into it (`source/qb64pe.bas`: the DATA branch of the line scanner, `xread`, the RESTORE branch; `libqb.cpp`: `sub_read_string`, `func_read_float`, `func_read_int64`, `n_inputnumberfromdata`). Findings, each pinned by a blessed case:

- A DATA statement runs to the end of the line or to a `:` outside a quoted item. An apostrophe is ordinary text, not a comment. Items are trimmed; a quote opens a quoted item only at the start of an item; a missing closing quote is supplied; `DATA` alone is one empty item; text after a closing quote is a compile error (`data_forms`).
- A RESTORE label has no scope: a label of any SUB or of the module can be named. The offset of a label is the stream size at the label, so a label before non-DATA code reads the next DATA after it (`data_forms`).
- READ into INTEGER, LONG, SINGLE, DOUBLE and _FLOAT goes through `func_read_float` (half-to-even on integer targets), into _INTEGER64 through `func_read_int64` (half away from zero); hex, octal and binary items, `+`, exponents with D/E/F and type-suffix characters are accepted; hex values wrap into the sign of the target width (`data_forms`).
- A failed READ leaves the offset where it was and raises error 4 (out of data), 2 (not a number) or 6 (overflow). Numeric targets get 0. Reads in the same statement after the failure do nothing, because libqb skips them while an error is pending, and a string target keeps its value (`data_forms`, `data_read`).
- `STRING * n` is n bytes: NULs at the start, assignment truncates or pads with spaces, reads give all n bytes, and comparison uses the padded text (`fixstr`, `fixstr_forms`). Passed to a SUB, the callee sees a copy whose length it may change, and the variable takes back the first n bytes (padded) afterwards (`fixstr_forms`).
- With no device, `_SNDRATE` is 48000 and `_SNDRAWLEN` is a DOUBLE of queued seconds (ADR-0005, `snd_raw`).

## Decision

- The lexer cuts a DATA statement with qb64pe's rules (`lex_data` in `compiler/src/lexer.c`) and emits one TK_DATA token holding the items, each followed by a comma. The statement hook (`compiler/src/bi_data.c`) appends it to `Program.data` as the parser meets it, so SUB bodies join the stream where they stand in the source. A label statement records the stream size at that point; sema copies it to the label.
- The emitter writes `qb_data`, `qb_data_size` and `qb_data_off` only if the program has a READ or RESTORE. READ emits one runtime call per target: `qbrt_read_float`, `qbrt_read_int64`, `qbrt_read_string` or `qbrt_read_fixstr`; RESTORE sets `qb_data_off`. The runtime (`runtime/core/qbrt_data.c`) ports the libqb readers.
- A `STRING * n` variable is a `char[n]` in C, not a `qbrt_str`. Reading it is `qbrt_fixstr_get`, assigning is `qbrt_fixstr_set`, a local starts with `qbrt_fixstr_init`. As a SUB argument it is `qbrt_fixstr_ref`, a temporary that is written back when the callee returns (ADR-1680; before that, at the end of the statement). The length is a literal or a CONST holding a positive integer.
- All labels of the program are collected before any statement is typed, so RESTORE can name a label of a later SUB.
- SUBs now have external linkage in the generated C, so a SUB that nothing calls does not draw an unused-function warning.
- `_SNDRATE`, `_SNDRAWLEN`, `_SNDRAW l [, r]` and `_SNDRAWDONE` compile to the default-queue runtime calls (`compiler/src/bi_snd.c`).

## Consequences

- `STRING * n` is supported for DIM'd scalars, and since ADR-1084 for TYPE elements and array elements. `STRING * n` parameters: ADR-1534 (an earlier version of this line said qb64pe rejects them; it accepts them). `MID$` and `LINE INPUT #` into a fixed string go through `qbrt_fixstr_ref` like a SUB argument (`input_targets`).
- READ into unsigned, _BYTE and _OFFSET targets, array elements and TYPE elements: ADR-1084.
- A fractional magnitude below 0.1 read into a 64-bit integer is 0 here; libqb reads `n_digit[-1]` there.
- `snd_raw_drain` stays pending: it needs `_DELAY` and `QBRT_AUDIO_DRAIN=realtime`, and its output depends on timing.

## Evidence

`conformance/data_read.bas`, `data_forms.bas`, `data_targets.bas`, `fixstr.bas`, `fixstr_forms.bas`, `snd_raw.bas`; `conformance/errors/` cases `data_after_quote`, `read_not_variable`, `restore_undefined`, `fixstr_param`, `fixstr_not_const`, `fixstr_mid`; `runtime/core/qbrt_data.c`, `runtime/core/qbrt_fixstr.c`.
