' _TITLE and _TITLE$: before any _TITLE, literals, concatenation, variables, function results, parentheses, an empty string, long strings, a NUL byte, bytes above 127, in a SUB and a FUNCTION, in a single-line IF
$CONSOLE:ONLY
DIM s AS STRING, f AS STRING * 6, n AS LONG
TYPE rec
    nm AS STRING
END TYPE
DIM r AS rec, a(2) AS STRING

FUNCTION Cur$
    Cur$ = _TITLE$
END FUNCTION

FUNCTION SetGet$ (t AS STRING)
    _TITLE t
    SetGet$ = _TITLE$
END FUNCTION

SUB Show (tag AS STRING)
    PRINT tag; "["; _TITLE$; "]"; LEN(_TITLE$)
END SUB

Show "initial"
PRINT "["; _TITLE$; "]"; LEN(_TITLE$)
s = _TITLE$
PRINT LEN(s)
_TITLE "Hello"
Show "literal"
_TITLE ("Paren")
Show "parenthesised"
s = "From a variable"
_TITLE s
Show "variable"
_TITLE "left " + "and " + "right"
Show "concatenation"
_TITLE LEFT$("abcdef", 3) + UCASE$("xyz") + STR$(42) + CHR$(65)
Show "functions"
f = "fixed"
_TITLE f
Show "fixed-length"
r.nm = "in a type"
_TITLE r.nm
Show "udt member"
a(1) = "in an array"
_TITLE a(1)
Show "array element"
_TITLE _TITLE$ + "!"
Show "self"
PRINT SetGet$("via function")
PRINT Cur$
_TITLE ""
Show "empty"
_TITLE "x"
_TITLE ""
PRINT LEN(_TITLE$)
s = STRING$(1000, "L")
_TITLE s
PRINT LEN(_TITLE$); _TITLE$ = s
s = STRING$(100000, "M")
_TITLE s
PRINT LEN(_TITLE$); _TITLE$ = s
_TITLE "ab" + CHR$(0) + "cd"
Show "nul"
_TITLE CHR$(0) + "tail"
Show "leading nul"
_TITLE "caf" + CHR$(195) + CHR$(169) + CHR$(255) + CHR$(1) + CHR$(10) + "x"
n = LEN(_TITLE$)
PRINT n; ASC(_TITLE$, 4); ASC(_TITLE$, 5); ASC(_TITLE$, 6); ASC(_TITLE$, 7); ASC(_TITLE$, 8)
_TITLE "  spaces  "
Show "spaces"
IF _TITLE$ = "  spaces  " THEN PRINT "equal" ELSE PRINT "different"
IF LEN(_TITLE$) > 0 THEN _TITLE "one-line IF" ELSE _TITLE "else"
Show "if"
s = _TITLE$
_TITLE "changed"
PRINT s; "/"; _TITLE$
SYSTEM
