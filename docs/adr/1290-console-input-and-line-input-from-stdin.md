# ADR-1290: Console INPUT and LINE INPUT read the console stream as libqb's qbs_input does; conformance cases get stdin from `'<` lines

- **Status:** Accepted
- **Date:** 2026-12-24
- **Related:** issue #290; ADR-1223, ADR-1036, ADR-1343, ADR-0016

## Context

qbooster refused console `INPUT` and `LINE INPUT` ("not supported yet"). qb64pe 4.5.0 runs both through `qbs_input` (`internal/c/libqb.cpp`), the same routine as in a window, with these differences on a `$CONSOLE:ONLY` program (`write_page->console`): the keys come from `fgetc(stdin)` one byte at a time, a newline counting as Enter (key 13); nothing is echoed; Enter writes no newline; and at the end of input it sleeps and polls forever.

The routine is a key-by-key editor, not a line reader. After every key it splits the text typed so far into fields at commas (a field that begins with a quote runs to the next quote and takes nothing after it; `LINE INPUT` has one field with no quote or comma rules) and checks the field the text ends in against the target's type (`conformance/input_console_types`: integer ranges, `&H`, `&O` and `&B` notation, SINGLE and DOUBLE digit and exponent limits, `D` as an exponent letter except for SINGLE). A key that makes the text invalid, or that is a comma past the last variable, is dropped, and the text typed so far is written to the console again (observed: `1x2y3z` into a LONG writes `1`, `12`, `123`). Backspace (8) does the same; with nothing typed it does nothing. BEL is written. Tab inserts spaces up to the next multiple of 8 as keys. 10, 11, 12 and 28 to 31 are ignored. All variables are set to 0 or "" first; a field not reached keeps that. There is no "Redo from start". The prompt is a string literal written first, `"? "` follows it for `;` and for no prompt (never for `LINE INPUT`); a `;` right after `INPUT` and a prompt are all that differ between the forms. The variables' references (array subscripts) are evaluated after the prompt and before any key: a subscript error ends the statement with no key read. A `_BIT` variable is never stored.

Probes with the container's qb64pe: `conformance/input_console*`, `line_input_console`.

## Decision

1. `qbrt_console_input` (`runtime/core/qbrt_cinput.c`) is a port of `qbs_input` for the console: same split, same checks, same drop-and-write-again rule, same key handling. It stores into per-target records (`qbrt_input_target`); generated code zeroes every number target first (so two targets that are one variable end as in qb64pe), calls it, then stores the numbers the keys reached. Strings are written through the variable (or the STRING * n write-back). Float text is converted with `strtod`/`strtof`, which read the same prefix as qb64pe's `sscanf` on every libc (glibc's `sscanf("%f", "1E")` differs between versions).
2. The keys come from `qbrt_wait_input` and `qbrt_plat_console_read_line` only (ADR-1223), so a host-driven program yields until a line is there.
3. At the end of input the program writes `qbrt: console input: end of input` to the error channel and exits with status 1 (qb64pe polls forever). The browser and libretro backends have no console input: their line read gives the end of input at once, so INPUT ends the program the same way (docs/platforms.md).
4. `INPUT` and `LINE INPUT` while the write page is not the console (`_DEST 0`, a screen) fail fast: `qbrt: not implemented: INPUT on a text page` (ADR-0016), the screen form being a different feature.
5. qbooster rejects at translation what qb64pe rejects, with its messages: no variable or a prompt that is not a single literal followed by `;` or `,` (`Syntax error - Reference: INPUT ...`), more than one variable for `LINE INPUT` (`Too many variables`), a non-string `LINE INPUT` target (`Expected string variable`), a `_BIT` array element (`INPUT cannot handle _BIT array elements`). `INPUT$(n)` from the keyboard stays refused: it reads the key buffer, which a console program's stdin never fills.
6. **Conformance stdin.** A case gets its stdin from `'< TEXT` lines (TEXT and a newline; `'<` alone is an empty line) and `'<x HH HH ...` lines (raw bytes, no newline) anywhere in its `.bas`, read by `scripts/case-stdin.sh` for both `scripts/bless.sh` (qb64pe) and `scripts/conformance.sh` (qbooster), so both programs get the same bytes. A case with none keeps `/dev/null`. The case must supply enough input that qb64pe never reaches the end (it would not return). Such cases carry `' requires: console-input` (new property in `scripts/probe-platform.c`: absent under Emscripten).
7. `qbrt_console_input` is a yielding call in `compiler/src/asyncify.c`'s table (through `qbrt_wait_input`).

## Consequences

- The INT64 hex path of qb64pe tests `hexvalue > max` with a variable it never sets (stack garbage that differs between programs: `&H8000000000000000` was accepted in one and dropped in another). qbooster uses the largest INTEGER64; no case depends on a 64-bit &H, &O or &B value of 2^41 or more: with such values qb64pe's output varied from run to run (issue #616).
- The cursor of the console page is not touched (ADR-1272: it stays at column 1).
- Screen-mode `INPUT` is not implemented.

## Evidence

`conformance/input_console`, `input_console_types`, `input_console_keys`, `input_console_targets`, `line_input_console`; `conformance/errors/input_no_variable`, `input_prompt_expr`, `line_input_two_variables`, `line_input_number`, `input_bit_array`; `conformance/failfast/input_text_page`, `line_input_text_page`; `scripts/case-stdin-test.sh`; libqb.cpp `qbs_input`, `hexoct2uint64`; qb64pe.bas `INPUT` (around line 10596).
