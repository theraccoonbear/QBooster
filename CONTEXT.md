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
  lexer.[ch]     tokens; literal typing; '$INCLUDE, $IF/$ELSE/$LET; REM/' comments; _ continuation
  ast.h          Expr / Stmt / Block / Program; Udt and Field (TYPEs); Conv (operand conversions)
  parser.[ch]    recursive descent, qb64pe precedence
  sema.[ch]      scopes, CONSTs, labels, QB and C types, conversions (the qb64pe typing rules)
  emit.[ch]      C99 output: qb_main(), one C function per SUB/FUNCTION
  ext.h          how a feature group declares builtins and statements (ADR-0007)
  registry.c, groups.def   the group tables; bi_<group>.c: str, math, err, file, env, array, data, snd, mkcv, embed, gfx, input, mem
  embed.[ch]     the $EMBED registry: path resolution, checks, file bytes (ADR-0015)
  main.c         CLI: qbooster INPUT.bas [-o OUTPUT.c]
runtime/
  platform.h     the platform interface
  core/qbrt.h    API used by generated code; inline numeric helpers (qbr, pow2, CINT...)
  core/qbrt_numfmt.c  STR$/PRINT number formatting (port of libqb qbs_str)
  core/qbrt_string.c  strings, temporaries (marks), the string functions (libqb ports)
  core/qbrt_val.c     VAL, HEX$, OCT$
  core/qbrt_numfn.c   RND, RANDOMIZE, TIMER, DATE$, TIME$
  core/qbrt_print.c   PRINT
  core/qbrt_main.c    main(), END, SYSTEM
  core/qbrt_error.c   runtime errors, ON ERROR / RESUME, messages (ADR-0006); qbrt_unimplemented()
  core/qbrt_file.c    OPEN, the file statements, WRITE # and INPUT # (the field readers), COMMAND$, ENVIRON$ (ADR-0009)
  core/qbrt_input.c   _DEVICES, _DEVICE$, _DEVICEINPUT, _LAST*, _BUTTON, _AXIS, _KEYDOWN, _KEYHIT (ADR-0016)
  core/qbrt_gosub.c   the GOSUB return stack (ADR-0012)
  core/qbrt_mkcv.c    MKI$/MKL$/MKS$/MKD$, CVI/CVL/CVS/CVD and the _INTEGER64 and _FLOAT forms of _MK$/_CV
  core/qbrt_fixstr.c  STRING * n storage helpers and the write-back of a fixed string passed to a SUB
  core/qbrt_data.c    READ from the DATA stream (ports of libqb's readers; ADR-0013)
  core/qbrt_mem.[ch]  _MEM blocks and locks, _MEMNEW/_MEMFREE/_MEMGET/_MEMFILL/_MEMCOPY (port of libqb memblock.cpp; ADR-1015)
  snd/qbrt_snd.c      _SNDRATE, _SNDRAW, _SNDRAWLEN, _SNDRAWDONE
  core/qbrt_array.c   array descriptors: DIM, REDIM, ERASE, LBOUND/UBOUND (ADR-0011); arrays of a TYPE (ADR-0017)
  gfx/qbrt_gfx.h      graphics API (included by core/qbrt.h); _RGB32 family inline
  gfx/qbrt_image.c    image store and handles, blend tables, COLOR/_PRINTMODE/_FONT, _RGB/_RGBA
  gfx/qbrt_draw.c     PSET, POINT, LINE (B, BF, style), CIRCLE (full circles)
  gfx/qbrt_putimage.c _PUTIMAGE
  gfx/qbrt_printstring.c, qbrt_font_data.c  _PRINTSTRING with the built-in 8/14/16 fonts
  gfx/qbrt_imagefile.c _LOADIMAGE and _SAVEIMAGE (PNG, 32-bit images; ADR-1042)
  gfx/qbrt_stb.c, gfx/stb/  qb64pe's PNG codec, stb_image and stb_image_write, vendored unchanged
  backends/headless/  console text, time, storage; frames dropped (M3: PNG), audio a discarding 48000 Hz device (ADR-0005)
conformance/     NAME.bas cases; expected/NAME.txt from qb64pe; errors/ for qbooster diagnostics; failfast/ for forms the runtime reports as not implemented (ADR-0016); `' env: NAME=VALUE` among a case's first lines sets environment for its run (ADR-1087)
  pending/       cases qbooster cannot compile yet (pending/expected/NAME.txt, blessed with bless.sh --pending)
runtime/tests/   NAME.c drivers calling qbrt_* directly; temporary, run by make rt-test
tools/difftest/  difftest.c: random-program generator, reducer and output comparer (ADR-0010)
tools/container/ Containerfile of the dev image; pinned-packages.txt, install-qb64pe-image.sh, warm.bas (ADR-1083)
scripts/         bless.sh (--check: changed cases only, --all: every case; ADR-1113), bless-test.sh, with-qb64pe-lock.sh, lock-test.sh, merge-pr.sh (guarded PR merge), merge-pr-test.sh, conformance.sh (-j N: cases in parallel, output in a fixed order), probe-platform.c (host properties for requires headers), ci-gate.sh (CI "All checks pass"), rt-test.sh, sss-tests.sh, fetch-sss.sh, difftest.sh
                 dev.sh (run a command in the dev image), ci-image.sh (CI: build or load it)
docs/adr/        decisions
```

## Pipeline

`.bas` -> lexer -> parser (AST) -> sema (resolve names, type every node, record conversions) -> emitter (C99 with `void qbrt_program(void)`) -> `cc` with the project flags + `build/libqbrt.a` -> executable. `main()` lives in the runtime and calls `qbrt_program()`, which sets up strings and CONSTs and calls `qb_main()`, the module-level code; at its end comes the implicit END. After each statement the generated code frees the statement's temporaries and, if an error is pending, calls `qbrt_check()` with the statement's line, which runs the ON ERROR handler by re-entering `qb_main()` (ADR-0006).

## Vocabulary

- **oracle**: qb64pe (and, for later milestones, SSS's tests and goldens). Source of truth for behaviour.
- **bless**: produce `conformance/expected/NAME.txt` by compiling NAME.bas with qb64pe and running it (`scripts/bless.sh`). The only way expected output is made. Each case runs in its own fresh directory, since a qb64pe-built program makes its executable's directory current.
- **changed-only check**: `scripts/bless.sh --check` with no NAMEs re-checks only the cases whose inputs (.bas, `$INCLUDE` closure, `$EMBED` files, expected file) changed since the merge base with origin/main; changes to the qb64pe pin or the checker select every case (ADR-1113).
- **pending case / driver**: a blessed case in `conformance/pending/` tested against the runtime through a C driver in `runtime/tests/` until qbooster compiles it, then it graduates to `conformance/` and the driver is deleted (ADR-0004).
- **conformance case**: a small `$CONSOLE:ONLY` program probing one area; passes when qbooster's build prints exactly the blessed bytes.
- **fatal case**: a case whose second line is `' fatal: MESSAGE` ends in a critical runtime error (300 to 315), which qb64pe's console build never returns from; bless.sh cuts the run, keeps the stdout before the first blank line and checks MESSAGE where qb64pe prints it, conformance.sh requires exit 1 and MESSAGE (ADR-1015).
- **QB type** (`QType`): INTEGER, LONG, _INTEGER64, SINGLE, DOUBLE, _FLOAT, STRING, _BYTE, the _UNSIGNED _BYTE/INTEGER/LONG/_INTEGER64 types, _OFFSET and _UNSIGNED _OFFSET, and a TYPE. Chooses the formatter and the store conversion.
- **C type** (`CType`): the type the emitted C expression has after C promotions (int, unsigned int, long long, unsigned long long, float, double, long double). Chooses libm variants (floorf/floor/floorl) and decides signed versus unsigned arithmetic. May differ from the QB type (`a! * 1.1` is QB SINGLE, C double).
- **markup**: qb64pe's QB type for an integer operator's result: _INTEGER64, or _UNSIGNED _INTEGER64 when the wider operand has 64 bits and both are unsigned (ADR-0014).
- **qbr**: qb64pe's float-to-integer rounding, nearest with ties to even (x87 FISTP). Variants: `qbr` (to int64), `qbr_float_to_long` (through float), `qbr_double_to_long`.
- **formatter**: `qbrt_str_single/double/float/i64/u64`, used by STR$ and PRINT.
- **platform / backend**: `platform.h` declares the calls; a backend under `runtime/backends/` implements them.
- **image handle**: a negated index into the image store; >= 0 names a SCREEN page.
- **opaque operand**: an operand the emitter wraps in an identity function (`qbrt_opq_*`, `runtime/core/qbrt.h`) so the C compiler cannot fold it and warn: constant integer `+ - *`, a comparison of an integer expression with a constant, a comparison of an expression with itself. A comparison with a constant is widened to `long long` only when C compares in a signed type; an unsigned comparison keeps its unsigned identity function (`qbrt_opq_uint`/`_ull`), so `u~&& < 0` stays false. Constant integer stores into integer variables carry an explicit cast for the same reason (`cwarn_const`, `cwarn_forms`, `cwarn_unsigned`).
- **evaluation temporary**: `qbtN`, a C variable the emitter stores an operand in, with the comma operator, so that it is evaluated before its siblings in qb64pe's order; used only where a FUNCTION or stateful builtin makes the order observable (ADR-1129).
- **statement temporaries**: strings created while evaluating a statement, freed by `qbrt_tmp_free_to(qbm)` after it; `qbm` is the mark the function took on entry (ADR-0008).
- **feature group**: a `bi_<group>.c` file with a builtin table and a statement table (ADR-0007).
- **static / dynamic array**: an array DIMmed with constant bounds (literals and CONSTs), allocated once when its scope starts; any other array, allocated by the DIM or REDIM statement (ADR-0011).
- **array descriptor**: `qbrt_array`, an array's data pointer and per-dimension lower bound, count and stride.
- **TYPE / element**: a user type (`QT_UDT`, `Udt` in ast.h) emitted as a C struct `U_NAME` with `_init`, `_free`, `_copy` and `_ops`; its members are elements (`Field`, `F_NAME`) (ADR-0017).
- **STATIC local**: a SUB/FUNCTION variable kept across calls (`Var.persist`), emitted with C static storage (ADR-0017).
- **pass on**: a libqb string function returning its argument itself when the result is all of it; visible through by-reference string parameters (ADR-0008).
- **passed mask**: the last argument of a runtime call with optional parameters, one bit per optional argument given (libqb's convention). The gfx API keeps it (runtime/gfx/README.md).
- **requires header**: `' requires: NAME` in the first lines of a conformance case: it depends on a host property (`x87-long-double`, `x86-default-nan`, `glibc-libm`, reported by `scripts/probe-platform.c`) and is skipped where that is missing, never on x86-64 (ADR-1036).
- **dev image / dev container**: the image built from `tools/container/Containerfile` (Ubuntu 24.04 pinned by digest, libc and compilers at the versions in `tools/container/pinned-packages.txt`, qb64pe in `/opt/qb64pe`) and a container run from it by `scripts/dev.sh CMD...`. The reproducible environment for builds, tests and blessing; CI's Linux jobs use it. Each container has its own copy of the qb64pe install and its own install lock (ADR-1083).
- **probe**: one labelled line of a generated difftest program (`PRINT "p17:"; expr`, or a store and its PRINT); probes only read shared variables, so each can be compared, regenerated and reduced alone (ADR-0010).

## qb64pe behaviour established so far (qb64pe 4.5.0, Linux x86-64)

Each item is pinned by the named conformance case.

- PRINT of a number writes the STR$ text plus one space; STR$ puts a space before non-negative numbers (`print_basic`, `strings`).
- In a `$CONSOLE:ONLY` program the `,` separator writes exactly one space (no 14-column zones) and lines are never wrapped at 80 columns (`print_separators`).
- SINGLE prints up to 7 significant digits, DOUBLE up to 16, no leading zero (`.5`, `-.5`). Scientific form: SINGLE when the exponent is above 6 or the number is too small for 8 decimals (`1E+07`, `1.234567E-08`), DOUBLE above 15 (`1D+16`) with a `D` (`str_single`, `str_double`).
- DOUBLE: when the 16th significant digit is 9 the value is printed with 15 digits, which can print `1.0` for 0.9999999999999999 (`str_double`, `if_for`).
- Infinity prints as `inf`/`INF` with spacing that depends on earlier formatter calls (shared static buffers); `-0` prints ` 0` (`special_values`). The formatted text can then contain NULs, and PRINT writes `STR$(x) + " "` as one string cut at its first NUL, so the trailing space is lost with it: `PRINT 10 ^ 400; 1` prints ` INF 1 ` (`pow_inf_print`).
- Literal types: integers INTEGER/LONG/_INTEGER64 by magnitude; with `.` and no exponent: SINGLE up to 7 significant digits, otherwise DOUBLE; with an `E` exponent: SINGLE whatever the digits (`2901.8118E+23` prints ` 2.901812E+26`); `D` exponent DOUBLE (`literals`, `lit_exp_digits`). Exception: with an `E` exponent the literal is SINGLE at any number of digits (`1.23456789012E+2` prints `123.4568`; `pending/lit_exp_digits`, #30).
- `+ - *` with an _INTEGER64 operand (literal or variable) compute in 64 bits: `(-2147483647) + (-10&&)` is -2147483657 (`int64_mixed_add`). `-(-1.5)` is 1.5 (`neg_neg_literal`).
- `1 / 3` (integer operands) is computed in long double and printed as DOUBLE; `1! / 3` as SINGLE (`literals`).
- `\` truncates toward zero; MOD takes the sign of the dividend; both round float operands to even first (`7.5 MOD 2` = 0, `2.5 \ 1` = 2) (`arith_int`, `arith_float`).
- `^` is left-associative (`2 ^ 3 ^ 2` = 64) and binds tighter than unary minus (`-2 ^ 2` = -4) (`arith_int`).
- NOT may follow any binary operator or unary minus; its operand then runs through the relational level, so `a + NOT b + c` is `a + NOT (b + c)` and `a + NOT b = c` is `a + NOT (b = c)` (`not_operand`).
- CINT/CLNG and stores into integer variables round half to even (`CINT(2.5)` = 2, `CINT(3.5)` = 4); INT floors, FIX truncates (`rounding`).
- Relational operators give -1/0; NOT is bitwise (`NOT 5` = -6); `s! = 2.1` is true because both sides are compared as SINGLE (`logic`).
- FOR counters live in a wider temporary; float bounds of an integer FOR are rounded to even (`FOR i% = 1.5 TO 3.5` runs i = 2, 3, 4 and leaves i = 5); a SINGLE counter with STEP 0.1 accumulates in double, so it prints `.8000001` (`if_for`).
- MKI$/MKL$/MKS$/MKD$ give 2/4/4/8 little-endian bytes (IEEE for floats); float arguments to MKI$/MKL$ round to even and MKI$(70000) wraps. CVI/CVL/CVS/CVD read the first 2/4/4/8 bytes, ignore the rest, and raise error 5 on a shorter string (`mk_layout`, `cv_roundtrip`, `cv_short`). `_MK$(type, v)` and `_CV(type, s)` take a type name (not an expression): INTEGER, LONG, _INTEGER64 (8 bytes), SINGLE, DOUBLE and _FLOAT (32 bytes, the 10-byte x87 value then zeros; x86-64 only: `mk_float`, `cv_float`); the value converts as an assignment to that type would (`mk_typed`, `cv_typed`, `cv_typed_short`). The NaN of INF - INF has its sign bit set on x86-64, which MKD$/MKS$ and PRINT show (`mk_nan`). The _BYTE, unsigned, _OFFSET and _BIT type names wait for the unsigned types (#81, #93).
- `$EMBED:'file':'HANDLE'` with `./` resolves from the main source file's directory; a path without `./` is relative to qb64pe's install directory (qbooster: the working directory, ADR-0015). `_EMBEDDED$("HANDLE")` needs a string literal naming a handle exactly as written (case-sensitive); an undefined handle is a compile error, and an unused embed is not included. Binary bytes and empty files are kept as they are (`embed_basic`, `embed_forms`, `errors/embed_*`).
- `STRING * n` starts as n NULs, assignment truncates or pads with spaces, reads give all n bytes, and comparison uses the full padded text (`fixstr`). Passed to a SUB it is a copy the callee can lengthen; the variable takes back its first n bytes after the statement (`fixstr_forms`).
- With no sound device `_SNDRATE` is 48000 and `_SNDRAWLEN` is queued frames / 48000 in seconds (DOUBLE); mono and stereo `_SNDRAW` each add one frame (`snd_raw`); with `QBRT_AUDIO_DRAIN=realtime` the queue drains at 48000 frames per second until empty, polled with `_DELAY` in a bounded loop (`snd_raw_drain`). Headless decision: ADR-0005.
- `ON expr GOTO/GOSUB` converts the selector to int32 (a float ties to even, an integer wraps); 1..n jumps, 0 and above n fall through, a negative value is error 5 and falls through, and a failed selector pushes no return point (`on_goto`, `on_gosub`). `_DELAY` raises error 5 below 0 or above 2147483.647; TIMER ticks at about 1/64 s, so cases check lower bounds with a margin (`delay_basic`, `delay_errors`). `RETURN label` on an empty stack raises error 3, still jumps, and the handler runs at the label; qbooster keeps the stack empty where qb64pe underflows it (`return_label_empty`; ADR-1087).
- DATA is one byte stream in source order, SUBs included. A DATA line ends at the end of the line or at a `:` outside a quoted item; an apostrophe is text, not a comment; items are trimmed; a quote opens a quoted item only at its start; `DATA` alone is one empty item. RESTORE takes a label of any scope, or none (`data_forms`).
- READ: integer targets of 32 bits or fewer and floats round half to even, `_INTEGER64` rounds half away from zero; `&H`/`&O`/`&B` items work; a failed READ (error 4 out of data, 2 not a number, 6 overflow) keeps the read position, numeric targets get 0, and the rest of that statement's targets are not read (`data_read`, `data_forms`, `data_targets`; ADR-0013).
- END writes `\nPress enter to continue` and reads a line of input; falling off the end of the program does the same; SYSTEM exits silently (`end_prompt`, `end_implicit`).
- SUB/FUNCTION arguments are by reference: a same-type variable without parentheses is passed itself, other numeric arguments as converted copies; string variables are passed by reference even in parentheses (`sub_byref`). DIM in a SUB is local and re-initialised on each call; module variables are visible only when DIM SHARED (`sub_scope`).
- An integer CONST is _INTEGER64 and a float CONST DOUBLE unless it has a suffix (`const_types`).
- A second CONST of a name in the same scope (the same file, or an `$INCLUDE`d one; names compare without case or suffix) is accepted when its value equals the stored one, and the first definition stays; otherwise it is "Name already in use". The value is stored in one slot by the new constant's kind (string, signed, unsigned, float) and compared with the same slot of the old one, which is 0 or empty if the old one used another slot: `5` then `A% = 5`, `5.0`, `10 / 2` or `&H5` is accepted (a whole float is held as an integer unless the name has a float suffix), `5` then `A~& = 5`, `A# = 5`, `"5"` or `""` is not, `A~&& = 5` then `5` is not, `""` then `0` is. A constant in a SUB is its own scope (`const_redef`, `errors/const_redef_*`). Not reproduced: a float literal with an `E` exponent against the same value with another precision (`1E30` then `1E30#` is rejected by qb64pe). qbooster folds literals, CONSTs, `+ - * / \ MOD AND OR XOR NOT` and string `+`; a redefinition of anything else is rejected.
- SELECT CASE evaluates its selector once into a temporary of its type; CASE values are cast to a float selector's type (`select_case`).
- SIN/COS/TAN/ATN/SQR/LOG keep a float argument's type; an integer argument gives SINGLE up to 16 bits, DOUBLE up to 32, _FLOAT above. ABS keeps the argument's type (`ABS(-32768%)` = -32768); EXP is SINGLE for a SINGLE or 16-bit integer argument and _FLOAT otherwise, and EXP/LOG raise error 6/5 out of range (`exp_log`); `_ATAN2`/`_ASIN` are _FLOAT; `HEX$(-1&&)` is empty (`math_funcs`, `str_funcs`).
- RND and RANDOMIZE [USING] reproduce libqb's sequence from seed 327680 (`rnd`).
- After an error handled by ON ERROR, RESUME NEXT continues after the failing statement; an IF whose condition failed enters its block; PRINT stops at the failing item without a newline (`on_error`).
- OPEN errors: INPUT of a missing file 53, modes that create on a bad path 64, file number in use 55, bad file number 52; reading past the end 62; KILL of a missing file 53; MKDIR of an existing directory 75 (`file_errors`). RMDIR of a non-empty directory is 75 and any other failure (missing, a file, `""`, `.`) is 76 (`rmdir_basic`, `rmdir_errors`). PRINT # writes CRLF and pads `,` to 14-column zones (`file_io`).
- WRITE (to a file or the console) writes numbers as LTRIM$(STR$(x)) and strings in quotes with no escaping of inner quotes, items separated by `,` with no space, the last one followed by CRLF (a file) or a newline; `WRITE #n,` alone writes an empty line (`write_file`, `write_console`). INPUT # splits on commas and line ends (CR, LF, CRLF or LFCR); a string field trims spaces and tabs unless quoted, and after a closing quote the rest up to the comma is dropped; a number field that is not a number reads as 0 with no error, text after the digits is skipped to the next comma; `&H`, `&O`, `&B` and `1e3`/`1d2` forms read; a failed read gives 0 (or leaves a string alone), later targets of the statement are not read, errors are 62 past the end, 6 for a value outside the target type (hex values are not sign-extended: `&HFFFF` into INTEGER is 6), 54 on a file not open for INPUT, 52 for a bad file number (`input_strings`, `input_numbers`, `input_junk`, `input_overflow`, `input_eof`, `input_errors`, `input_int_types`, `input_targets`). `INPUT #` into _UNSIGNED _INTEGER64 and _UNSIGNED _OFFSET reads the full unsigned range and rejects a negative item with error 6 (`input_more_targets`).
- READ and INPUT # into an array element compute the subscript first: after error 9 nothing is read and the item stays; into a TYPE element the item is read first and then stored into element 0 when the subscript fails. A `STRING * n` target whose subscript fails reads nothing (`read_targets`, `input_more_targets`; ADR-1084).
- READ into _BYTE, the unsigned types and _OFFSET: values outside the type are error 6, a negative item into an unsigned type too unless it rounds to 0; hex, octal and binary items fill the unsigned range and sign-extend only into signed types (`read_unsigned`).
- Arrays of `STRING * n` and `STRING * n` TYPE elements behave as the scalars do: NULs at the start (and after ERASE or REDIM of an array), padding and truncation on assignment, a copy passed to a SUB; an array element store after a failed subscript is skipped, a TYPE element store goes to element 0 (`fixstr_arrays`, `type_fixstr`, `type_basic`, `arr_init`).
- Unsigned and _BYTE values wrap on store and on overflow, with no error 6; arithmetic and comparisons follow C's conversions, so `ulong > long -1` is false and `uinteger > integer -1` true; `-ulong` and `0 - ulong` wrap at 2^32 (`int_wraparound`, `int_mixed_compare`, `int_markup`).
- `_SHL`/`_SHR` widen to 64 bits (a negative value sign-extended), give _UNSIGNED _INTEGER64, and shift by the count modulo 64 (`_SHL(1, 64)` = 1) (`int_shifts`, `int_shift_args`).
- `-i%` and NOT of an integer are _INTEGER64 (_UNSIGNED _INTEGER64 for a 64-bit unsigned operand), so `SIN(-i%)` is _FLOAT; an integer CONST with an unsigned value is _UNSIGNED _INTEGER64 (`int_funcs`).
- HEX$/OCT$ of a negative value keep the type's width, except a 64-bit non-variable (`HEX$(-1&&)` is empty, `HEX$(v&&)` is not) (`hex_oct_widths`). CINT/CLNG of a too-large unsigned value, CSNG/CDBL of a too-large float, and HEX$/OCT$ of a float beyond ±9.22E18 raise error 6 (`int_funcs`, `csng_cdbl`, `hex_oct_widths`).
- An _OFFSET operand makes the result _OFFSET (unsigned unless a signed _OFFSET took part) and rounds float operands; `5%&` is a compile error (`int_offset`).
- GOSUB return points are one stack for the whole program; a RETURN in a SUB pops the caller's point and fails with error 3, as does RETURN on an empty stack; `RETURN label` is a compile error in a SUB; a handler's GOSUB/RETURN pair is balanced on the same stack (`gosub_basic`, `gosub_forms`, `gosub_errors`; ADR-0012).
- `_CONTINUE` ends the current iteration of the innermost DO/LOOP, FOR/NEXT or WHILE/WEND, through IF and SELECT CASE blocks; the loop's own test (FOR step and limit, DO WHILE/UNTIL at the top, LOOP WHILE/UNTIL at the bottom) still runs. Outside a loop, including in a SELECT CASE or a SUB with no loop of its own, it is an error (`continue_loops`, `continue_cond`, `continue_proc`, `errors/continue_*`; #123).
- Labels are per scope: the module and each SUB/FUNCTION may repeat a name (and a line number); a GOTO finds only its own scope's label; a repeat inside one scope, in any letter case, is an error (`label_scopes`, `errors/label_duplicate_case`, `errors/label_other_scope`). A line-initial `name:` is a call when `name` is a SUB taking no arguments (declared anywhere), unless a GOTO, GOSUB, RESTORE or RESUME anywhere names it, which makes it a label everywhere; a SUB with parameters or a FUNCTION never takes the name (`label_sub_names`; #124).
- `_STARTDIR$` ends with `/`; COMMAND$(0) is the absolute executable path; `ENVIRON "X="` unsets X; `_OS$` is `[LINUX][64BIT]` (`environ`).
- At startup the program records the directory it was launched from as `_STARTDIR$`, then makes its executable's directory current, so relative paths resolve next to the executable (`startdir_exe`; libqb.cpp `main`). `scripts/conformance.sh` therefore builds each case into `run/NAME/bin/` and launches it from `run/NAME`; `scripts/sss-tests.sh` launches SSS tests from the SSS root, as SSS's runner does.
- Arrays start zeroed (empty strings); the default lower bound is 0. Every subscript is checked against its own dimension and raises error 9; float subscripts, bounds and LBOUND/UBOUND dimension arguments are rounded to even (`arr_bounds`, `arr_oob`, `arr_index`, `arr_bound_err`).
- DIM with constant bounds makes a static array, allocated once; any other DIM, and REDIM, makes a dynamic one. ERASE zeroes a static array and deallocates a dynamic one, after which LBOUND, UBOUND and subscripts raise error 9. REDIM of a static array and DIM of an allocated dynamic one raise error 10; REDIM resets the contents; an empty range raises error 5 (`arr_erase`, `arr_erase_error`, `arr_dup`, `arr_redim`, `arr_dynamic`).
- Arrays in a SUB or FUNCTION are local and fresh on each call. `name()` passes a whole array by reference, so REDIM and ERASE in the callee change the caller's array. Elements are passed by reference like variables; a STRING element is passed by reference even in parentheses (`arr_param`, `arr_param_more`, `arr_byref`, `arr_shared`).
- REDIM _PRESERVE keeps the first min(old, new) elements in memory order (first subscript fastest), so multi-dimensional arrays and changed lower bounds move elements; an erased array is just allocated, a static one raises error 10 (`arr_preserve`, `arr_preserve_multi`, `arr_preserve_str`, `arr_preserve_erased`). `DIM a()` and `REDIM a()` declare a plain variable, not an array (`arr_dim_nobounds`). A name used as `x(5)` with no DIM is an implicit array: SINGLE unless suffixed, bounds OPTION BASE to 10 per dimension, static at module level; in a SUB it is local and unallocated (error 9 on every subscript); OPTION _EXPLICIT rejects it (`arr_implicit`, `arr_implicit_sub`). OPTION BASE 1 applies from its source position to bounds without `TO`, except a bare `0`; `'$DYNAMIC` makes constant-bounds DIMs and implicit module arrays dynamic until `'$STATIC`; a constant-bounds DIM in a SUB is never static (`arr_option_base`, `arr_dynamic_meta`, `arr_implicit_dynamic`, `arr_sub_local`; ADR-1077).
- LBOUND and UBOUND are _INTEGER64 (`func_lbound`/`func_ubound`).
- A SUB or FUNCTION called while an error is pending returns at once without running its body (a FUNCTION gives 0 or an empty string), as each qb64pe procedure begins with `if (is_error_pending()) goto exit_subfunc;`; an argument that raised the error (array subscript, CVI of a short string) therefore skips the call (`err_pending_call`). A string assignment stores even with an error pending, as qb64pe's `qbs_set` has no guard: `e = s(5)` with a failing subscript copies element 0 (`str_elem_err`, #121); only a store whose own destination subscript failed is skipped. An integer literal stored into an array element wraps like one stored into a variable (`arr_store_wrap`).
- A literal with an `E` or `D` exponent cannot carry a type suffix (`1E+2#`, `1E+2!`, `1D+2#`, `1.5E+2%`): qb64pe rejects all of them (`errors/exp_suffix_*`). Reading a FUNCTION's own name on the right-hand side is a recursive call, so `F$ = F$ + "x"` is a compile error ("Incorrect number of arguments") unless the call has its arguments (`errors/func_own_name_read`).
- TYPE values start zeroed (empty strings), at module level, as locals (fresh on each call) and in arrays. Elements behave as variables of their type in expressions and stores. Assigning a whole TYPE copies it, strings included (`type_fields`, `type_unsigned`, `type_nested`, `type_array_of`, `type_shared`).
- Array elements of a TYPE have constant bounds; LBOUND/UBOUND give them without evaluating the TYPE value, with error 9 for a dimension it does not have (dimension rounded to even). An out-of-range subscript of an array element, or of an array of a TYPE in an element access or whole-value store, raises error 9 and reads or writes element 0: unlike a plain array element, the store is not skipped (`type_array_field`, `type_oob`).
- A TYPE variable, array element or element is passed by reference; one in parentheses is rejected by qb64pe. TYPE elements follow the variable rules: same type without parentheses by reference, otherwise a copy, and a STRING element by reference even in parentheses (`type_byref`, `type_args`).
- Operand order, observable when a FUNCTION changes what another operand reads, is what g++ makes of qb64pe's C++: binary operators left to right; `^`, string `+` and string comparisons right operand first; arguments of FUNCTIONs, SUBs and builtins right to left; AND with a call-free comparison on its right evaluates the comparison first; array subscripts left to right; an array element's subscripts before the stored value, a TYPE element's after it; a whole TYPE assignment with strings repeats both subscripts, source first, once per part (each string, each memory run between them). Some other g++ folds (`-a + b` as `b - a`) are not modelled (#137) (`eval_order_binary`, `eval_order_and`, `eval_order_args`, `eval_order_assign`, `type_assign_subscripts`; ADR-1129).
- STATIC variables and arrays in a SUB or FUNCTION keep their values across calls, one set per procedure; in `SUB ... STATIC` every local does, including implicit ones, `STRING * n` and REDIMmed arrays (`static_locals`, `static_sub`, `static_array`, `static_forms`, `static_fixstr`).

Graphics:

- At startup `_DEST`, `_SOURCE` and `_CONSOLE` are -10 and the display page is -2; `_NEWIMAGE` handles count down from -11 and reuse the most recently freed one first; freeing the current `_DEST`/`_SOURCE` moves it to -2 (`gfx_image`).
- `_RGB`, `_RGBA`, `_RGB32` and `_RGBA32` return _UNSIGNED LONG (`PRINT _RGB32(255, 0, 0)` is 4294901760, and it equals a LONG holding the same bits); `_RED32`, `_GREEN32`, `_BLUE32` and `_ALPHA32` return LONG (`gfx_rgb_unsigned`).
- `_RGB32`/`_RGBA32` clamp each component to 0-255; `_RGB`/`_RGBA` on a text destination return the nearest of the 16 palette entries (sum of channel differences, first on a tie) (`gfx_rgb`).
- Blending uses lookup tables rounded to even, with alpha 127/128 averaging the channels; `_DONTBLEND` writes the colour as is; PSET rounds coordinates to even and POINT returns -1 off the image (`gfx_pset`).
- LINE B draws four lines, so semi-transparent corners blend twice; the style pattern keeps its phase across clipped starts (`gfx_line`).
- CIRCLE rounds the centre half away from zero and takes the radius as `|(x + r) - x|`, so a negative radius draws; it computes one quarter and mirrors each point into the four quadrants, so the pixels on the axes are plotted twice (the single pixel of radius 0 several times) and blend that often with a translucent colour; a circle whose box lies outside the image draws nothing but still moves the graphics cursor to its centre; a text destination is error 5 (`gfx_circle`, `gfx_circle_forms`).
- `_PUTIMAGE` stretches by nearest pixel with corners pulled in by 0.499999; it copies unblended when either image is `_DONTBLEND` (`gfx_putimage`).
- With no window `_DEVICES` is 2 (`[KEYBOARD][BUTTON]`, `[MOUSE][BUTTON][AXIS][WHEEL]`), `_DEVICEINPUT` and `_KEYHIT` are 0, `_KEYDOWN(n)` is 0 for n > 0 and error 5 for n <= 0; `_BUTTON`, `_AXIS` and `_WHEEL` raise error 5 (no device selected); `_LASTBUTTON`/`_LASTAXIS`/`_LASTWHEEL` of device 1 are 512/0/0, of device 2 3/2/3; a device number outside 1 to 2 is error 5 (`input_devices`, `input_range`).
- `_CONSOLE ON` and `OFF` do not change what PRINT writes; PRINT while `_DEST` is a text page (`_DEST 0`) writes nothing (`console_state`).
- `_COPYIMAGE(h)` copies the pixels and the drawing state (size, `_BLEND`, `_FONT`, `_PRINTMODE`, colours, graphics cursor); the copy and the original change independently; the copy takes a handle as `_NEWIMAGE` does (most recently freed first); a copy of a SCREEN page is a text image that can be freed. A mode argument other than the image's own raises error 5 and returns -1; an invalid handle raises error 258 and returns 0 (`gfx_copyimage`).
- `_FONT` and `_PRINTMODE` read the destination's font and print mode (1 keep, 2 only, 3 fill background), or an image's when given one; a fresh 32-bit image and every text page answer 16 and 3, and `_NEWIMAGE` without a mode takes both from the destination. Text pages accept only `_FILLBACKGROUND` (error 5); `_FONT` on a 32-bit image takes 8, 14 and 16, raises error 5 for 9, 15 and 17 and 258 for any other number; an invalid handle is error 258 and reads 0 (`gfx_font_printmode`). `_FONT n` on a text page sets the font of every SCREEN page, on the console (or another text image) of that image only, without changing any size; 9, 15 and 17 are allowed there (`gfx_font_text`).
- `_DEFAULTCOLOR` and `_BACKGROUNDCOLOR` (`_UNSIGNED LONG`) read the destination's colours, or an image's when given a handle: a text page or the console answers 7 and 0, a fresh 32-bit image `&HFFFFFFFF` and `&HFF000000`, `COLOR` changes them, an invalid image handle is error 258 and reads 0, a page number past the last is created (`gfx_defaultcolor`).
- `_FILLBACKGROUND`, `_KEEPBACKGROUND` and `_ONLYBACKGROUND` exist only as the first argument of the `_PRINTMODE` statement; anywhere else a variable or array name that starts with one underscore is "not a valid variable name" (qb64pe: Invalid variable name or Invalid array name; two leading underscores or underscores inside a name are fine, `underscore_names`), and `_PRINTMODE` takes no number or expression there (`conformance/errors/gfx_background_*`, `gfx_printmode_*`).
- `_PRINTSTRING` draws 8-pixel cells at the SINGLE position plus the column, truncated, so fractional negative positions repeat a column; font 14 is rows 1-14 of the 8x16 font; an image argument draws with that image's colours and restores `_DEST` (`gfx_printstring`).
- A qb64pe program runs in its executable's directory, not the caller's: `scripts/bless.sh` builds each case into its own run directory, and cases that write files still use names of their own and remove what they recreate (`img_png_load`, `img_save`).
- `_LOADIMAGE` decodes PNG with stb_image: every colour type and bit depth, `tRNS`, Adam7; 16-bit samples keep their high byte; a wrong CRC is accepted. A missing or empty file, an empty name, a truncated PNG, one without IEND, non-image data, and PNG bytes without `"memory"` (or a file name with it) all give -1 with no error; mode 16 is error 5 and -1. Requirements are matched case-insensitively anywhere in the string; `\` in a path becomes `/`. Loaded images take handles as `_NEWIMAGE` does (`img_png_forms`, `img_png_load`, `img_png_sss`).
- `_SAVEIMAGE` writes PNG with stb_image_write at compression level 100, byte for byte the same file as qb64pe; alpha is kept, also the colour of alpha-0 pixels. A name whose last four characters are not a known extension (case-insensitive: `.png .qoi .bmp .tga .jpg .hdr .gif .ico`), or that has four characters or fewer, gets `.png` appended (`.png` becomes `.png.png`, `x.jpeg` becomes `x.jpeg.png`). An empty name is error 64, an invalid handle 258, a file that cannot be written 5 (`img_save`).

## Language surface SSS needs (from an earlier survey of SSS)

Used by audio_rate_test: DATA/READ (supported) and fixed-length strings (`String * 16` as a field of a TYPE, supported since ADR-1084). Not used: DEF FN, line numbers, PRINT USING, PAINT/DRAW. Rare: ON ERROR GOTO/RESUME (5), GOSUB (1), _MEM (5 SUBs), DECLARE LIBRARY (curl, 1), arrays inside TYPEs, about 59 local GOTOs. Common: OPTION _EXPLICIT everywhere, SINGLE as the main float type, STR$ (366 uses), INSTR, MID$, LTRIM$, `\`, MOD, _UNSIGNED, $IF/$LET, '$INCLUDE.

## QB64 notes that matter for translation

- `NOT` is bitwise: `NOT 1` = -2, which is truthy.
- `DIM` inside a SUB/FUNCTION is local; module-level `DIM` without SHARED is invisible to SUBs.
- Without OPTION _EXPLICIT an undefined name silently becomes a 0-valued variable (or an implicit array read). SSS uses OPTION _EXPLICIT everywhere.
- **ratchet**: `conformance/sss-passing.txt`, the SSS console tests that must pass; `scripts/sss-tests.sh` fails only if one of them does not. `sss.ref` pins the SSS commit.

## Differential testing

`scripts/difftest.sh` generates seeded random programs (`build/difftest gen`), runs each under qb64pe and qbooster, compares them probe by probe, and reduces each differing probe to a minimal program. It is not part of `make test`; each finding becomes a blessed conformance case (in `conformance/pending/` with its bug issue until fixed). Usage, areas and the feature mask: [tools/difftest/README.md](tools/difftest/README.md); design: ADR-0010.
