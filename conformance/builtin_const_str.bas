' _STR_EMPTY, _STR_CRLF, _STR_LF and string constants in CONST, STRING * n, concatenation and comparison; suffixed spellings of builtin constants
$CONSOLE:ONLY
OPTION _EXPLICIT
DIM s AS STRING * _ASC_SPACE, t AS STRING * 3, u AS STRING
PRINT LEN(s); "["; _STR_EMPTY; "]"; LEN(_STR_EMPTY); LEN(_STR_CRLF); LEN(_STR_LF)
PRINT ASC(_STR_CRLF, 1); ASC(_STR_CRLF, 2); ASC(_STR_LF); _STR_CRLF = CHR$(13) + CHR$(10); _STR_LF = CHR$(10)
CONST q = _CHR_QUOTE + "x" + _CHR_QUOTE, k$ = _STR_CRLF, e$ = _STR_EMPTY, lines$ = "a" + _STR_LF + "b"
PRINT q; LEN(q); LEN(k$); LEN(e$); LEN(lines$); ASC(lines$, 2)
t = _CHR_TILDE
PRINT t; "|"; LEN(t)
u = "one" + _STR_CRLF + "two"
PRINT LEN(u); INSTR(u, _STR_CRLF); INSTR(u, _CHR_LF)
IF u > _STR_EMPTY THEN PRINT "nonempty"
IF _STR_EMPTY = "" THEN PRINT "empty"
IF e$ = _STR_EMPTY THEN PRINT "same"
PRINT _TRUE%; _TRUE&; _TRUE!; _TRUE#; _TRUE&&; _TRUE~%; _TRUE~&; _TRUE~&&; _TRUE%%; _TRUE~%%
PRINT _FALSE%; _FALSE!; _GREATER&; _LESS%
PRINT _KEY_F1%; _KEY_UP%; _KEY_LSHIFT%; _KEY_LSHIFT&; _KEY_LSHIFT~%; _KEY_LSHIFT!; _KEY_LSHIFT#
PRINT _ASC_LF&; _ASC_TILDE%; _ASC_DEL%%; _ASC_QUOTE!
PRINT _CHR_LF$; _CHR_QUOTE$; _STR_EMPTY$; LEN(_STR_CRLF$)
PRINT _KEY_F1% * 100000; _KEY_F1& * 100000
SYSTEM
