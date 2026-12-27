# ADR-1534: `STRING * n` in SUB and FUNCTION parameters

- **Status:** Accepted
- **Date:** 2026-12-26
- **Related:** #534, #551; ADR-0013

## Context

qb64pe 4.5.0 accepts `AS STRING * n` in a parameter list (`SUB s (a AS STRING * 3)`, `a() AS STRING * 3`, `AS STRING * CONSTNAME`); its own `source/ide/ide_methods.bas` has `SUB sort (arr() AS STRING * 998)`. qbooster stopped at it with "STRING * n is not allowed here", and ADR-0013 recorded that qb64pe rejects the form, which was wrong. What qb64pe does, from cases blessed with it (`fixstr_param*`):

- A scalar parameter is a by-reference string of the caller's own length: a literal, a variable-length string, an expression and a `STRING * m` variable are all accepted, and the parameter holds the whole string. Only LEN reports n. A fixed-string argument takes back its first m bytes after the call, as for any SUB.
- An array parameter is an array of n-byte elements, and an argument array must have the same n: any other string array is "Incorrect array type passed to sub".
- `DECLARE SUB` may disagree with the definition; the definition's n counts.
- A CONST length of a float value rounds to even (2.5 gives 2, 3.5 gives 4); an expression of CONSTs works.
- `a$` names the same parameter as `a`.
- FUNCTION has no `AS` result type (`FUNCTION f (x) AS STRING * 3` is "Expected )"); a result typed by `_DEFINE ... AS STRING * n` is ADR-0013's.
- `DECLARE LIBRARY` rejects it: "Cannot convert type ($5) to symbol", or "(STRING * N)" for a CONST.
- The length's errors depend on where it is written: DIM and REDIM say "Cannot create a fixed string of length 0" and "Number/Constant expected after *"; a parameter or TYPE element says "Invalid number after STRING * type" and "Invalid number/constant after STRING * type"; a CONST of 0 or below is "STRING * out-of-range constant" and a string CONST "Expected STRING * numeric-constant" everywhere.

## Decision

A parameter declared `AS STRING * n` is a `_DEFINE ... AS STRING * n` parameter (`Param.deffix`), so the existing machinery for those does the rest: by-reference string storage, LEN n, write-back to a fixed-string argument. The one difference is the lookup key: an AS-declared name is the STRING one, so `a` and `a$` match it. A CONST length is resolved when first needed (`param_fix`). The error texts above are qb64pe's.

## Consequences

- `_MEMGET`'s type position still rejects `STRING * n`; qb64pe's behaviour there is untested.
- `BYVAL a AS STRING * n` is rejected as for any BYVAL outside DECLARE LIBRARY.

## Evidence

`conformance/fixstr_param.bas`, `fixstr_param_array`, `fixstr_param_const`, `fixstr_param_func`, `fixstr_param_ops`, `fixstr_param_sort`, `fixstr_decl_forms`, `fixstr_mkcv`; `conformance/errors/fixstr_*`.
