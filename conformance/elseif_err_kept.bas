' Probes an ELSEIF whose condition raises error 9 inside a SUB and a FUNCTION that keep an element address (ADR-1220), true and false, with a handler that changes the subscript variable or REDIMs the array, then RESUME NEXT or RESUME label, followed by reads of the kept element
$CONSOLE:ONLY
DIM SHARED g(1 TO 5) AS LONG
DIM SHARED gi AS INTEGER
DIM SHARED fixup AS INTEGER
DIM r AS LONG
REDIM SHARED d(1 TO 5) AS LONG
ON ERROR GOTO h
ResetAll: fixup = 1: KeptTrue 9
ResetAll: fixup = 1: KeptFalse 9
ResetAll: fixup = 1: KeptSecond 9
ResetAll: fixup = 2: RedimTrue 9
ResetAll: fixup = 2: RedimFalse 9
ResetAll: fixup = 2: RedimSecond 9
ResetAll: fixup = 1: r = KeptFn&(9): PRINT "KeptFn"; r
ResetAll: fixup = 2: r = RedimFn&(9): PRINT "RedimFn"; r
ResetAll: fixup = 0: KeptTrue 2
ResetAll: fixup = 0: KeptFalse 2
ResetAll: fixup = 3: KeptTrue 9
PRINT "not reached 3"
after3:
PRINT "after3 gi"; gi
KeptTrue 3
ResetAll: fixup = 4: RedimTrue 9
PRINT "not reached 4"
after4:
PRINT "after4"; UBOUND(d)
RedimTrue 1
ResetAll: fixup = 5: KeptFalse 9
PRINT "not reached 5"
after5:
PRINT "after5 gi"; gi
KeptFalse 9
SYSTEM

h:
PRINT "err"; ERR; "line"; _ERRORLINE
IF fixup = 1 THEN gi = 2: fixup = 0
IF fixup = 2 THEN REDIM d(1 TO 2) AS LONG: d(1) = 77: d(2) = 88: fixup = 0
IF fixup = 3 THEN gi = 2: fixup = 0: RESUME after3
IF fixup = 4 THEN REDIM d(1 TO 2) AS LONG: d(1) = 66: d(2) = 55: fixup = 0: RESUME after4
IF fixup = 5 THEN gi = 2: fixup = 0: RESUME after5
RESUME NEXT

SUB ResetAll
    DIM k AS INTEGER
    REDIM d(1 TO 5) AS LONG
    FOR k = 1 TO 5
        g(k) = k * 10
        d(k) = k * 100
    NEXT k
    gi = 1
END SUB

SUB KeptTrue (j AS INTEGER)
    DIM k AS INTEGER, x AS LONG, y AS LONG
    k = j
    x = g(gi) + 1
    y = g(gi) + 2
    IF g(gi) = -5 THEN
        y = 0
    ELSEIF g(k) > 0 THEN
        x = g(gi) + 3
        y = g(gi) * 2
    END IF
    PRINT "KeptTrue"; x; y
    x = g(gi) + 4
    y = g(gi) + 5
    PRINT x; y
END SUB

SUB KeptFalse (j AS INTEGER)
    DIM k AS INTEGER, x AS LONG, y AS LONG
    k = j
    x = g(gi) + 1
    y = g(gi) + 2
    IF g(gi) = -5 THEN
        y = 0
    ELSEIF g(k) < 0 THEN
        y = 1
    ELSE
        x = g(gi) + 3
        y = g(gi) * 2
    END IF
    x = x + g(gi)
    y = y + g(gi)
    PRINT "KeptFalse"; x; y
END SUB

SUB KeptSecond (j AS INTEGER)
    DIM k AS INTEGER, x AS LONG, y AS LONG
    k = j
    x = g(gi) + 1
    y = g(gi) + 2
    IF g(gi) = -5 THEN
        y = 0
    ELSEIF g(k) < 0 THEN
        y = 1
    ELSEIF x > 0 THEN
        x = g(gi) + 3
        y = g(gi) * 2
    END IF
    x = x + g(gi)
    y = y + g(gi)
    PRINT "KeptSecond"; x; y
END SUB

SUB RedimTrue (j AS INTEGER)
    DIM k AS INTEGER, x AS LONG, y AS LONG
    k = j
    x = d(1) + 1
    y = d(1) + 2
    IF d(1) = -5 THEN
        y = 0
    ELSEIF g(k) > 0 THEN
        x = d(1) + 3
        y = d(1) * 2
    END IF
    PRINT "RedimTrue"; x; y
    x = d(1) + 4
    y = d(1) + 5
    PRINT x; y
END SUB

SUB RedimFalse (j AS INTEGER)
    DIM k AS INTEGER, x AS LONG, y AS LONG
    k = j
    x = d(1) + 1
    y = d(1) + 2
    IF d(1) = -5 THEN
        y = 0
    ELSEIF g(k) < 0 THEN
        y = 1
    ELSE
        x = d(1) + 3
        y = d(1) * 2
    END IF
    x = x + d(1)
    y = y + d(1)
    PRINT "RedimFalse"; x; y
END SUB

SUB RedimSecond (j AS INTEGER)
    DIM k AS INTEGER, x AS LONG, y AS LONG
    k = j
    x = d(1) + 1
    y = d(1) + 2
    IF d(1) = -5 THEN
        y = 0
    ELSEIF g(k) < 0 THEN
        y = 1
    ELSEIF x > 0 THEN
        x = d(1) + 3
        y = d(1) * 2
    END IF
    x = x + d(1)
    y = y + d(1)
    PRINT "RedimSecond"; x; y
END SUB

FUNCTION KeptFn& (j AS INTEGER)
    DIM k AS INTEGER, x AS LONG, y AS LONG
    k = j
    x = g(gi) + 1
    y = g(gi) + 2
    IF g(gi) = -5 THEN
        y = 0
    ELSEIF g(k) > 0 THEN
        x = g(gi) + 3
        y = g(gi) * 2
    END IF
    KeptFn& = x * 1000 + y
END FUNCTION

FUNCTION RedimFn& (j AS INTEGER)
    DIM k AS INTEGER, x AS LONG, y AS LONG
    k = j
    x = d(1) + 1
    y = d(1) + 2
    IF d(1) = -5 THEN
        y = 0
    ELSEIF g(k) > 0 THEN
        x = d(1) + 3
        y = d(1) * 2
    END IF
    RedimFn& = x * 1000 + y
END FUNCTION
