# ADR-1597: DRAW is a port of sub_draw; VARPTR$ names a variable through a handle

- **Status:** Accepted
- **Date:** 2026-12-25
- **Related:** issue #597; #334, #549, #272, #341, #621; ADR-1580, ADR-1272, ADR-1339

## Context

qtrek.bas (#549) draws with `DRAW`, which qbooster rejected. QB64-PE 4.5.0 implements `DRAW` as `sub_draw` in `internal/c/libqb.cpp` (read; every behaviour below is pinned by a blessed case). Its numeric arguments can be `=` followed by a `VARPTR$` string, and `X` runs a string named the same way. `VARPTR$` returns 3 bytes: a type byte (1 BYTE, 2 INTEGER, 3 STRING, 4 SINGLE, 5 _INTEGER64, 6 _FLOAT, 8 DOUBLE, 20 LONG, 64 + n `_BIT * n` (64 for n = 64), plus 128 for _UNSIGNED) and a 16-bit offset into the emulated DOS data segment (`cmem`), where qb64pe keeps every variable `VARPTR$` is applied to (it recompiles with them placed there). qbooster has no such memory (#272).

Facts established with the container's qb64pe (`varptr_forms`, `draw_vars`, `draw_x`):

- `VARPTR$` accepts a numeric variable, a variable-length or fixed-length string, an element of a variable-length string array and locals, STATIC and SHARED variables. A literal, an expression, a CONST: "Expected reference to a variable/array". An element of a numeric or fixed-length string array: "VARPTR$ only accepts variable-length string arrays". A SUB or FUNCTION parameter (by reference or BYVAL) does not compile at all (the message is the unrelated "File NAMEargs not found").
- For an element of a TYPE variable the offset is that of the TYPE variable, with the element's type byte: `R=` + `VARPTR$(p.b)` reads the first element of `p` as the type of `b`.
- After an assignment of a string that is not longer, the variable's cmem descriptor keeps the old length, so `X` of it runs the new characters and then the rest of the old ones (`qbs_set` updates the descriptor only on its other paths).
- An offset that names no variable reads whatever lies there; an unknown type byte, a short string, or `=` after a sign, digits or a point is error 5.

## Decision

- `DRAW` is `qbrt_draw` in `runtime/gfx/qbrt_draw.c`, a line-by-line port of `sub_draw` and `draw_num`, drawing with the existing `fast_line` and calling `qbrt_paint` for `P`. VIEW and WINDOW are not implemented, so coordinates are pixels. The aspect ratio table, the error 5 and error 6 conditions, the `B`/`N` prefix rules and the unit vectors are libqb's.
- `qbrt_img` gains `draw_ta` and `draw_scale`, set to 0 and 1 for every image, reset by `CLS` and by a `SCREEN` that makes a new page 0, carried by the active-page change with the graphics cursor (libqb's `apm` block), copied by `_COPYIMAGE`.
- `VARPTR$` is a builtin of the gfx group: it returns qb64pe's type byte and, as the offset, a handle into a 65536-slot table of the variable's address (a `qbrt_str *` for a variable-length string, the bytes of a `STRING * n` with its length, else the number's address). The same variable always gets the same handle. `DRAW` resolves a handle when it reads `=` or `X`; a handle that names nothing, or a variable of another type than the type byte in front of it, is error 5: the table keeps the type. `PLAY` reads the same strings through the same two functions (`qbrt_varptr_num`, `qbrt_varptr_bytes`; #621, ADR-1339). `DRAW` refuses a `_BIT * n` with error 5, as `draw_num` does (`varptr_bit`).
- Rejected at compile time with a message of their own: a SUB or FUNCTION parameter, a FUNCTION result, an element of a TYPE, and a TYPE value.

## Consequences

- A program that prints `ASC` of the offset bytes or compares them with a number sees handles, not DOS offsets; only equality and the type byte are comparable with qb64pe (`varptr_forms`).
- An address in the table is read when `DRAW` or `PLAY` runs. When the variable goes (a local at the end of its SUB, a string element with its array), its entry is dropped and the name is error 5, where qb64pe's cmem stays readable; the entry may later serve another variable, once all 65536 have been used, the longest free first (`qbrt_varptr_drop`; `runtime/tests/play_varptr.bas`). Entries are found by a hash of the address with the entries of one hash in a chain, so freeing a string reads that chain only, however full the table is (#876; `runtime/tests/varptr_many.bas`). Programs use `VARPTR$` in the same statement as the `DRAW` or `PLAY`.
- `X` reads the string's current contents; qb64pe's stale length after a shorter assignment is not reproduced, and the cases avoid that sequence (what it changes in a whole program: ADR-1899); `runtime/tests/play_varptr.bas`, run by `scripts/headless-output-test.sh`, checks what qbooster does with `S50` and then `S1`.
- `VARPTR` (numeric), `SADD`, `VARSEG`, `PEEK` and `POKE` stay unimplemented (#272, #341).

## Evidence

`conformance/draw_moves`, `draw_m`, `draw_prefix`, `draw_angle`, `draw_scale`, `draw_color`, `draw_paint`, `draw_vars`, `draw_x`, `draw_errors` (87 command strings, each with its error and what was drawn before it), `draw_modes`, `draw_screen`, `draw_pages`, `draw_state`, `draw_cursor`, `draw_clip`, `varptr_forms`, `varptr_retyped` and `conformance/errors/varptr_*`, `errors/draw_*`, all blessed from qb64pe 4.5.0 in the container.
