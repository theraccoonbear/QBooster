# qbooster: codebase context

The shared map and vocabulary. Read before exploring. The project name is provisional (see README.md).

## What this is

A QB64-PE BASIC to C99 transpiler (`qbooster`, written in C) and a small runtime (`qbrt_*`) that reaches the host only through `runtime/platform.h`. The driving program is Super-Spaceguy-Shooter (SSS); the oracle for every behaviour is qb64pe (4.5.0 installed), run, not remembered.

## Source layout

```
compiler/src/
  names.h        every product name the transpiler writes (tool name, runtime prefix)
  util.[ch]      allocation, StrBuf, diagnostics (file:line: error: message)
  types.[ch]     QType (QB types) and CType (C types of emitted expressions)
  lexer.[ch]     tokens; literal typing; metacommands; REM/' comments
  ast.h          Expr / Stmt / Block / Program; Conv (operand conversions)
  parser.[ch]    recursive descent, qb64pe precedence
  sema.[ch]      symbols, QB and C types, conversions (the qb64pe typing rules)
  emit.[ch]      C99 output
  main.c         CLI: qbooster INPUT.bas [-o OUTPUT.c]
runtime/
  platform.h     the platform interface
  core/qbrt.h    API used by generated code; inline numeric helpers (qbr, pow2, CINT...)
  core/qbrt_numfmt.c  STR$/PRINT number formatting (port of libqb qbs_str)
  core/qbrt_string.c  strings and statement temporaries
  core/qbrt_print.c   PRINT
  core/qbrt_main.c    main(), END, SYSTEM
  core/qbrt_error.c   runtime errors (fail-fast stub); qbrt_unimplemented()
  core/qbrt_array.c, qbrt_file.c  placeholders
  gfx/qbrt_gfx.h      graphics API (included by core/qbrt.h); _RGB32 family inline
  gfx/qbrt_image.c    image store and handles, blend tables, COLOR/_PRINTMODE/_FONT, _RGB/_RGBA
  gfx/qbrt_draw.c     PSET, POINT, LINE (B, BF, style)
  gfx/qbrt_putimage.c _PUTIMAGE
  gfx/qbrt_printstring.c, qbrt_font_data.c  _PRINTSTRING with the built-in 8/14/16 fonts
  backends/headless/  console text, time, storage; frames/audio dropped (M3: PNG/WAV)
conformance/     NAME.bas cases; expected/NAME.txt from qb64pe; errors/ for qbooster diagnostics
  pending/       cases qbooster cannot compile yet (pending/expected/NAME.txt, blessed with bless.sh --pending)
runtime/tests/   NAME.c drivers calling qbrt_* directly; temporary, run by make rt-test
scripts/         bless.sh, conformance.sh, rt-test.sh, sss-tests.sh, fetch-sss.sh
docs/adr/        decisions
```

## Pipeline

`.bas` -> lexer -> parser (AST) -> sema (resolve names, type every node, record conversions) -> emitter (C99 with `void qbrt_program(void)`) -> `cc` with the project flags + `build/libqbrt.a` -> executable. `main()` lives in the runtime and calls `qbrt_program()`, then an implicit END.

## Vocabulary

- **oracle**: qb64pe (and, for later milestones, SSS's tests and goldens). Source of truth for behaviour.
- **bless**: produce `conformance/expected/NAME.txt` by compiling NAME.bas with qb64pe and running it (`scripts/bless.sh`). The only way expected output is made.
- **pending case / driver**: a blessed case in `conformance/pending/` tested against the runtime through a C driver in `runtime/tests/` until qbooster compiles it, then it graduates to `conformance/` and the driver is deleted (ADR-0004).
- **conformance case**: a small `$CONSOLE:ONLY` program probing one area; passes when qbooster's build prints exactly the blessed bytes.
- **QB type** (`QType`): INTEGER, LONG, _INTEGER64, SINGLE, DOUBLE, _FLOAT, STRING. Chooses the formatter and the store conversion.
- **C type** (`CType`): the type the emitted C expression has after C promotions. Chooses libm variants (floorf/floor/floorl). May differ from the QB type (`a! * 1.1` is QB SINGLE, C double).
- **qbr**: qb64pe's float-to-integer rounding, nearest with ties to even (x87 FISTP). Variants: `qbr` (to int64), `qbr_float_to_long` (through float), `qbr_double_to_long`.
- **formatter**: `qbrt_str_single/double/float/i64`, used by STR$ and PRINT.
- **platform / backend**: `platform.h` declares the calls; a backend under `runtime/backends/` implements them.
- **image handle**: a negated index into the image store; >= 0 names a SCREEN page. **passed**: the bit mask libqb functions take for optional arguments; the gfx API keeps it (runtime/gfx/README.md).
- **statement temporaries**: strings created while evaluating a statement, freed by `qbrt_tmp_cleanup()` after it.

## qb64pe behaviour established so far (qb64pe 4.5.0, Linux x86-64)

Each item is pinned by the named conformance case.

- PRINT of a number writes the STR$ text plus one space; STR$ puts a space before non-negative numbers (`print_basic`, `strings`).
- In a `$CONSOLE:ONLY` program the `,` separator writes exactly one space (no 14-column zones) and lines are never wrapped at 80 columns (`print_separators`).
- SINGLE prints up to 7 significant digits, DOUBLE up to 16, no leading zero (`.5`, `-.5`). Scientific form: SINGLE when the exponent is above 6 or the number is too small for 8 decimals (`1E+07`, `1.234567E-08`), DOUBLE above 15 (`1D+16`) with a `D` (`str_single`, `str_double`).
- DOUBLE: when the 16th significant digit is 9 the value is printed with 15 digits, which can print `1.0` for 0.9999999999999999 (`str_double`, `if_for`).
- Infinity prints as `inf`/`INF` with spacing that depends on earlier formatter calls (shared static buffers); `-0` prints ` 0` (`special_values`).
- Literal types: integers INTEGER/LONG/_INTEGER64 by magnitude; with `.` or `E`: SINGLE up to 7 significant digits, otherwise DOUBLE; `D` exponent DOUBLE (`literals`).
- `1 / 3` (integer operands) is computed in long double and printed as DOUBLE; `1! / 3` as SINGLE (`literals`).
- `\` truncates toward zero; MOD takes the sign of the dividend; both round float operands to even first (`7.5 MOD 2` = 0, `2.5 \ 1` = 2) (`arith_int`, `arith_float`).
- `^` is left-associative (`2 ^ 3 ^ 2` = 64) and binds tighter than unary minus (`-2 ^ 2` = -4) (`arith_int`).
- CINT/CLNG and stores into integer variables round half to even (`CINT(2.5)` = 2, `CINT(3.5)` = 4); INT floors, FIX truncates (`rounding`).
- Relational operators give -1/0; NOT is bitwise (`NOT 5` = -6); `s! = 2.1` is true because both sides are compared as SINGLE (`logic`).
- FOR counters live in a wider temporary; float bounds of an integer FOR are rounded to even (`FOR i% = 1.5 TO 3.5` runs i = 2, 3, 4 and leaves i = 5); a SINGLE counter with STEP 0.1 accumulates in double, so it prints `.8000001` (`if_for`).
- END writes `\nPress enter to continue` and reads a line of input; falling off the end of the program does the same; SYSTEM exits silently (`end_prompt`, `end_implicit`).

Graphics (pending cases in `conformance/pending/`, run through runtime drivers until qbooster compiles them):

- At startup `_DEST`, `_SOURCE` and `_CONSOLE` are -10 and the display page is -2; `_NEWIMAGE` handles count down from -11 and reuse the most recently freed one first; freeing the current `_DEST`/`_SOURCE` moves it to -2 (`gfx_image`).
- `_RGB32`/`_RGBA32` clamp each component to 0-255; `_RGB`/`_RGBA` on a text destination return the nearest of the 16 palette entries (sum of channel differences, first on a tie) (`gfx_rgb`).
- Blending uses lookup tables rounded to even, with alpha 127/128 averaging the channels; `_DONTBLEND` writes the colour as is; PSET rounds coordinates to even and POINT returns -1 off the image (`gfx_pset`).
- LINE B draws four lines, so semi-transparent corners blend twice; the style pattern keeps its phase across clipped starts (`gfx_line`).
- `_PUTIMAGE` stretches by nearest pixel with corners pulled in by 0.499999; it copies unblended when either image is `_DONTBLEND` (`gfx_putimage`).
- `_PRINTSTRING` draws 8-pixel cells at the SINGLE position plus the column, truncated, so fractional negative positions repeat a column; font 14 is rows 1-14 of the 8x16 font; an image argument draws with that image's colours and restores `_DEST` (`gfx_printstring`).

## Language surface SSS needs (from an earlier survey of SSS)

Not used: DATA/READ, DEF FN, line numbers, PRINT USING, fixed-length strings, PAINT/DRAW. Rare: ON ERROR GOTO/RESUME (5), GOSUB (1), _MEM (5 SUBs), DECLARE LIBRARY (curl, 1), arrays inside TYPEs, about 59 local GOTOs. Common: OPTION _EXPLICIT everywhere, SINGLE as the main float type, STR$ (366 uses), INSTR, MID$, LTRIM$, `\`, MOD, _UNSIGNED, $IF/$LET, '$INCLUDE.

## QB64 notes that matter for translation

- `NOT` is bitwise: `NOT 1` = -2, which is truthy.
- `DIM` inside a SUB/FUNCTION is local; module-level `DIM` without SHARED is invisible to SUBs.
- Without OPTION _EXPLICIT an undefined name silently becomes a 0-valued variable (or an implicit array read). SSS uses OPTION _EXPLICIT everywhere.
- **ratchet**: `conformance/sss-passing.txt`, the SSS console tests that must pass; `scripts/sss-tests.sh` fails only if one of them does not. `sss.ref` pins the SSS commit.
