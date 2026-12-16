' Probes an ELSEIF whose condition raises error 9 inside SUBs and a FUNCTION that keep an element address (ADR-1220), true and false, with a handler that fixes the failing subscript and changes the kept element's subscript or REDIMs its array, then RESUME (retry), followed by reads of the kept element
$CONSOLE:ONLY
DIM SHARED g(1 TO 5) AS LONG
DIM SHARED gi AS INTEGER, bad AS INTEGER, fixup AS INTEGER
DIM r AS LONG
REDIM SHARED d(1 TO 5) AS LONG
ON ERROR GOTO h
ResetAll: fixup = 1: KeptTrue
ResetAll: fixup = 1: KeptFalse
ResetAll: fixup = 1: KeptSecond
ResetAll: fixup = 2: RedimTrue
ResetAll: fixup = 2: RedimFalse
ResetAll: fixup = 1: r = KeptFn&: PRINT "KeptFn"; r
ResetAll: fixup = 0: bad = 3: KeptTrue
SYSTEM

h:
PRINT "err"; ERR; "line"; _ERRORLINE
bad = 3
IF fixup = 1 THEN gi = 2
IF fixup = 2 THEN REDIM d(1 TO 2) AS LONG: d(1) = 77: d(2) = 88
fixup = 0
RESUME

SUB ResetAll
    DIM k AS INTEGER
    REDIM d(1 TO 5) AS LONG
    FOR k = 1 TO 5
        g(k) = k * 10
        d(k) = k * 100
    NEXT k
    gi = 1
    bad = 9
END SUB

SUB KeptTrue
    DIM x AS LONG, y AS LONG
    x = g(gi) + 1
    y = g(gi) + 2
    IF g(gi) = -5 THEN
        y = 0
    ELSEIF g(bad) > 0 THEN
        x = g(gi) + 3
        y = g(gi) * 2
    END IF
    PRINT "KeptTrue"; x; y
    x = g(gi) + 4
    y = g(gi) + 5
    PRINT x; y
END SUB

SUB KeptFalse
    DIM x AS LONG, y AS LONG
    x = g(gi) + 1
    y = g(gi) + 2
    IF g(gi) = -5 THEN
        y = 0
    ELSEIF g(bad) < 0 THEN
        y = 1
    ELSE
        x = g(gi) + 3
        y = g(gi) * 2
    END IF
    x = x + g(gi)
    y = y + g(gi)
    PRINT "KeptFalse"; x; y
END SUB

SUB KeptSecond
    DIM x AS LONG, y AS LONG
    x = g(gi) + 1
    y = g(gi) + 2
    IF g(gi) = -5 THEN
        y = 0
    ELSEIF g(bad) < 0 THEN
        y = 1
    ELSEIF x > 0 THEN
        x = g(gi) + 3
        y = g(gi) * 2
    END IF
    x = x + g(gi)
    y = y + g(gi)
    PRINT "KeptSecond"; x; y
END SUB

SUB RedimTrue
    DIM x AS LONG, y AS LONG
    x = d(1) + 1
    y = d(1) + 2
    IF d(1) = -5 THEN
        y = 0
    ELSEIF g(bad) > 0 THEN
        x = d(1) + 3
        y = d(1) * 2
    END IF
    PRINT "RedimTrue"; x; y
    x = d(1) + 4
    y = d(1) + 5
    PRINT x; y
END SUB

SUB RedimFalse
    DIM x AS LONG, y AS LONG
    x = d(1) + 1
    y = d(1) + 2
    IF d(1) = -5 THEN
        y = 0
    ELSEIF g(bad) < 0 THEN
        y = 1
    ELSE
        x = d(1) + 3
        y = d(1) * 2
    END IF
    x = x + d(1)
    y = y + d(1)
    PRINT "RedimFalse"; x; y
END SUB

FUNCTION KeptFn&
    DIM x AS LONG, y AS LONG
    x = g(gi) + 1
    y = g(gi) + 2
    IF g(gi) = -5 THEN
        y = 0
    ELSEIF g(bad) > 0 THEN
        x = g(gi) + 3
        y = g(gi) * 2
    END IF
    KeptFn& = x * 1000 + y
END FUNCTION
