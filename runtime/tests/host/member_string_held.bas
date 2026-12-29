' host handshake: a string element of a TYPE that is passed to a SUB stays readable there when SWAP moves it into a record that is freed (ADR-0008; the check is the run with --sanitize address,undefined)
$CONSOLE:ONLY
TYPE t
    n AS LONG
    s AS STRING
END TYPE
DIM SHARED u(5) AS t, v AS t
REDIM SHARED r(5) AS t
u(3).s = STRING$(100, "u")
PRINT "array allocated once, local record: ";
CALL w(u(3).s, 1)
u(3).s = STRING$(100, "u")
PRINT "array allocated once, array resized: ";
CALL w(u(3).s, 2)
v.s = STRING$(100, "u")
PRINT "plain record, local record: ";
CALL w(v.s, 3)
v.s = STRING$(100, "u")
PRINT "record parameter, array resized: ";
CALL inner(v)
SYSTEM
SUB inner (p AS t)
    CALL w(p.s, 4)
END SUB
SUB w (s$, how)
    CALL x(how)
    CALL fill
    IF s$ = STRING$(100, "u") THEN PRINT "kept" ELSE PRINT "lost"
END SUB
SUB x (how)
    DIM lcl AS t
    IF how = 1 THEN SWAP u(3), lcl
    IF how = 2 THEN SWAP u(3), r(2): REDIM r(5) AS t
    IF how = 3 THEN SWAP v, lcl
    IF how = 4 THEN SWAP v, r(2): REDIM r(5) AS t
END SUB
SUB fill
    DIM a(20) AS STRING
    FOR i = 0 TO 20
        a(i) = STRING$(100, "x")
    NEXT
END SUB
