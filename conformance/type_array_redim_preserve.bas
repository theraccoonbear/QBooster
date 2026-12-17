' Probes REDIM _PRESERVE of an array element of a TYPE with its own bounds: every value kept, numbers, strings and nested TYPEs, through a variable, array elements and a SUB
$CONSOLE:ONLY
TYPE Leaf
    x AS LONG
    s AS STRING
END TYPE
TYPE Box
    b(1 TO 2) AS _BYTE
    uq(1 TO 2) AS _UNSIGNED _INTEGER64
    sg(1 TO 2) AS SINGLE
    fl(1 TO 2) AS _FLOAT
    fs(1 TO 2) AS STRING * 3
    vs(1 TO 2) AS STRING
    lf(1 TO 2) AS Leaf
    m(0 TO 1, 0 TO 2) AS INTEGER
END TYPE
DIM a AS Box
DIM arr(2) AS Box
a.b(1) = -5: a.uq(2) = 10000000000000000000: a.sg(1) = 1.5: a.fl(2) = -6.5
a.fs(1) = "abc": a.vs(2) = "two": a.lf(1).x = 3: a.lf(2).s = "leaf": a.m(1, 2) = 12
REDIM _PRESERVE a.b(1 TO 2), a.uq(1 TO 2), a.sg(1 TO 2), a.fl(1 TO 2)
REDIM _PRESERVE a.fs(1 TO 2)
REDIM _PRESERVE a.vs(1 TO 2), a.lf(1 TO 2)
REDIM _PRESERVE a.m(0 TO 1, 0 TO 2)
PRINT a.b(1); a.uq(2); a.sg(1); a.fl(2); a.fs(1); a.vs(2); a.lf(1).x; a.lf(2).s; a.m(1, 2)
arr(1).vs(1) = "kept": arr(1).m(0, 0) = 4
REDIM _PRESERVE arr(1).vs(1 TO 2), arr(1).m(0 TO 1, 0 TO 2)
PRINT arr(1).vs(1); arr(1).m(0, 0)
Keep arr(1)
PRINT arr(1).m(0, 0)
SYSTEM

SUB Keep (v AS Box)
    REDIM _PRESERVE v.m(0 TO 1, 0 TO 2)
    PRINT "sub"; v.m(0, 0); v.vs(1)
END SUB
