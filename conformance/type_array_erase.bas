' Probes ERASE of an array element of a TYPE for every element type: values zeroed or emptied, the other elements kept
$CONSOLE:ONLY
TYPE Leaf
    x AS LONG
    y AS DOUBLE
END TYPE
TYPE SLeaf
    k AS INTEGER
    s AS STRING
    f AS STRING * 3
END TYPE
TYPE All
    head AS LONG
    b(1 TO 2) AS _BYTE
    ub(1 TO 2) AS _UNSIGNED _BYTE
    i(1 TO 2) AS INTEGER
    ui(1 TO 2) AS _UNSIGNED INTEGER
    l(1 TO 2) AS LONG
    ul(1 TO 2) AS _UNSIGNED LONG
    q(1 TO 2) AS _INTEGER64
    uq(1 TO 2) AS _UNSIGNED _INTEGER64
    o(1 TO 2) AS _OFFSET
    sg(1 TO 2) AS SINGLE
    db(1 TO 2) AS DOUBLE
    fl(1 TO 2) AS _FLOAT
    fs(1 TO 2) AS STRING * 4
    vs(1 TO 2) AS STRING
    lf(1 TO 2) AS Leaf
    sl(1 TO 2) AS SLeaf
    tail AS INTEGER
END TYPE
DIM a AS All
a.head = 77: a.tail = 88
a.b(1) = -5: a.b(2) = 7
a.ub(1) = 200: a.ub(2) = 9
a.i(1) = -300: a.i(2) = 301
a.ui(1) = 60000: a.ui(2) = 3
a.l(1) = -70000: a.l(2) = 70001
a.ul(1) = 4000000000: a.ul(2) = 4
a.q(1) = -5000000000: a.q(2) = 5000000001
a.uq(1) = 10000000000000000000: a.uq(2) = 5
a.o(1) = 123: a.o(2) = 456
a.sg(1) = 1.5: a.sg(2) = -2.25
a.db(1) = 3.125: a.db(2) = -4.5
a.fl(1) = 5.75: a.fl(2) = -6.5
a.fs(1) = "ab": a.fs(2) = "wxyz"
a.vs(1) = "one": a.vs(2) = "two"
a.lf(1).x = 10: a.lf(2).y = 20.5
a.sl(1).k = 30: a.sl(1).s = "inner": a.sl(2).f = "fix"
PRINT a.b(1); a.ub(1); a.i(1); a.ui(1); a.l(1); a.ul(1); a.q(1); a.uq(1); a.o(1)
PRINT a.sg(1); a.db(1); a.fl(1); "["; a.fs(1); "]"; a.vs(2); a.lf(2).y; a.sl(1).s; a.sl(2).f
ERASE a.b
PRINT "b"; a.b(1); a.b(2); a.ub(1); a.head
ERASE a.ub, a.i
PRINT "ub i"; a.ub(1); a.ub(2); a.i(1); a.i(2); a.ui(1)
ERASE a.ui
ERASE a.l
ERASE a.ul
PRINT "ui l ul"; a.ui(1); a.ui(2); a.l(1); a.l(2); a.ul(1); a.ul(2); a.q(1)
ERASE a.q, a.uq, a.o
PRINT "q uq o"; a.q(1); a.q(2); a.uq(1); a.uq(2); a.o(1); a.o(2); a.sg(1)
ERASE a.sg
ERASE a.db
ERASE a.fl
PRINT "sg db fl"; a.sg(1); a.sg(2); a.db(1); a.db(2); a.fl(1); a.fl(2)
PRINT "fs before"; LEN(a.fs(1)); ASC(a.fs(1), 1); ASC(a.fs(1), 3)
ERASE a.fs
PRINT "fs"; LEN(a.fs(1)); ASC(a.fs(1), 1); ASC(a.fs(2), 4); "["; a.vs(1); "]"
ERASE a.vs
PRINT "vs ["; a.vs(1); "]["; a.vs(2); "]"; LEN(a.vs(2))
a.vs(2) = "again"
PRINT a.vs(2)
ERASE a.lf
PRINT "lf"; a.lf(1).x; a.lf(2).y; a.sl(1).k
ERASE a.sl
PRINT "sl"; a.sl(1).k; "["; a.sl(1).s; "]"; ASC(a.sl(2).f, 1); LEN(a.sl(2).f)
a.sl(1).s = "back"
PRINT a.sl(1).s; a.head; a.tail
SYSTEM
