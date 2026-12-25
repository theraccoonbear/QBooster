' _TRUE, _FALSE and the relation constants _LESS, _EQUAL, _GREATER: values, types, use in CONST, SELECT CASE, array bounds and as SGN and _STRCMP results
$CONSOLE:ONLY
PRINT _TRUE; _FALSE; _LESS; _EQUAL; _GREATER
PRINT _true; _False; _less; _Equal; _Greater
PRINT _TRUE * 100000000000; _FALSE * 100000000000; _LESS * 100000000000; _GREATER * 100000000000
PRINT _TRUE / 2; _GREATER / 2; _TRUE AND 255; NOT _FALSE
PRINT _TRUE = -1; _FALSE = 0; _TRUE <> _FALSE; _LESS = _TRUE; _EQUAL = _FALSE
CONST t = _TRUE, f = _FALSE, lt = _LESS, eq = _EQUAL, gt = _GREATER
CONST both = _TRUE - _GREATER, n_t% = _TRUE, u_t~% = _TRUE
PRINT t; f; lt; eq; gt; both; n_t%; u_t~%
DIM a(_FALSE TO _GREATER + 2) AS INTEGER
PRINT LBOUND(a); UBOUND(a)
DIM ok AS INTEGER, v AS DOUBLE
ok = _TRUE
IF ok = _TRUE THEN PRINT "ok true"
ok = _FALSE
IF ok = _FALSE THEN PRINT "ok false"
IF NOT ok THEN PRINT "not ok"
IF ok THEN PRINT "wrong" ELSE PRINT "right"
v = _TRUE
PRINT v
FOR i = 1 TO 3
    PRINT Cmp(i, 2); SGN(i - 2); _STRCMP("a" + STR$(i), "a 2"); _STRICMP("A" + STR$(i), "a 2")
    SELECT CASE i - 2
        CASE _LESS
            PRINT "less"
        CASE _EQUAL
            PRINT "equal"
        CASE _GREATER
            PRINT "greater"
    END SELECT
NEXT
SELECT CASE Cmp(5, 5)
    CASE _TRUE, _GREATER
        PRINT "true or greater"
    CASE _FALSE
        PRINT "false"
END SELECT
PRINT Flag(0); Flag(1); Flag(_TRUE); Flag(_FALSE)
PRINT Local%
SYSTEM

FUNCTION Cmp% (a%, b%)
    IF a% < b% THEN
        Cmp% = _LESS
    ELSEIF a% = b% THEN
        Cmp% = _EQUAL
    ELSE
        Cmp% = _GREATER
    END IF
END FUNCTION

FUNCTION Flag% (x%)
    Flag% = x% = _FALSE
END FUNCTION

FUNCTION Local%
    CONST inner = _TRUE
    Local% = inner * 2 + _FALSE
END FUNCTION
