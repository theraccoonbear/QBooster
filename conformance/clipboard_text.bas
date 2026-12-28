' _CLIPBOARD$: empty at the start, set and read, what a NUL byte does, bytes above 127, line ends, long text
' clipboard
$CONSOLE:ONLY
PRINT "start: "; LEN(_CLIPBOARD$)
_CLIPBOARD$ = "plain"
PRINT "["; _CLIPBOARD$; "]"
PRINT "again ["; _CLIPBOARD$; "]"
_CLIPBOARD$ = "one" + CHR$(13) + CHR$(10) + "two" + CHR$(10) + "three" + CHR$(9) + "tab"
show _CLIPBOARD$
_CLIPBOARD$ = "before" + CHR$(0) + "after"
show _CLIPBOARD$
_CLIPBOARD$ = CHR$(0) + "x"
show _CLIPBOARD$
all$ = ""
FOR i = 1 TO 255
    all$ = all$ + CHR$(i)
NEXT
_CLIPBOARD$ = all$
PRINT "bytes 1 to 255:"; LEN(_CLIPBOARD$); (_CLIPBOARD$ = all$)
_CLIPBOARD$ = "caf" + CHR$(195) + CHR$(169)
show _CLIPBOARD$
_CLIPBOARD$ = ""
PRINT "empty: ["; _CLIPBOARD$; "]"
big$ = STRING$(300000, "b") + "end"
_CLIPBOARD$ = big$
PRINT "long:"; LEN(_CLIPBOARD$); (_CLIPBOARD$ = big$); " "; RIGHT$(_CLIPBOARD$, 5)
DIM f AS STRING * 6
f = "fix"
_CLIPBOARD$ = f
show _CLIPBOARD$
f = _CLIPBOARD$
PRINT "["; f; "]"
n = 12
_CLIPBOARD$ = "n is" + STR$(n)
PRINT UCASE$(_CLIPBOARD$) + "!"; LEN(_CLIPBOARD$)
_CLIPBOARD$ = _CLIPBOARD$ + _CLIPBOARD$
PRINT _CLIPBOARD$
a$ = "copy"
_CLIPBOARD$ = a$
a$ = "changed"
PRINT _CLIPBOARD$
SYSTEM

SUB show (s$)
    PRINT LEN(s$);
    FOR i = 1 TO LEN(s$)
        PRINT ASC(s$, i);
    NEXT
    PRINT
END SUB
