' Probes REDIM of an array element of a TYPE with its own bounds: every element type zeroed or emptied, through a variable, array elements, nested elements, a SUB, bounds without TO, mixed with a plain array
$CONSOLE:ONLY
TYPE Leaf
    x AS LONG
    s AS STRING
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
    sg(1 TO 2) AS SINGLE
    db(1 TO 2) AS DOUBLE
    fl(1 TO 2) AS _FLOAT
    fs(1 TO 2) AS STRING * 4
    vs(1 TO 2) AS STRING
    lf(1 TO 2) AS Leaf
    m(-1 TO 1, 2 TO 3) AS LONG
    z(3) AS INTEGER
    tail AS INTEGER
END TYPE
TYPE Holder
    a(0 TO 1) AS All
END TYPE
CONST HI = 3
DIM a AS All
DIM h(1 TO 2) AS Holder
REDIM dyn(5) AS LONG
a.head = 77: a.tail = 88
a.b(1) = -5: a.ub(2) = 200: a.i(1) = -300: a.ui(2) = 60000: a.l(1) = -70000: a.ul(2) = 4000000000
a.q(1) = -5000000000: a.uq(2) = 10000000000000000000: a.sg(1) = 1.5: a.db(2) = -4.5: a.fl(1) = 5.75
a.fs(2) = "wxyz": a.vs(1) = "one": a.lf(2).x = 9: a.lf(2).s = "leaf": a.m(-1, 2) = 1: a.m(1, 3) = 6: a.z(3) = 33
REDIM a.b(1 TO 2), a.ub(1 TO 2)
REDIM a.i(1 TO 2)
REDIM a.ui(1 TO 2)
PRINT a.b(1); a.ub(2); a.i(1); a.ui(2); a.l(1); a.head
REDIM a.l(1 TO 2), a.ul(1 TO 2), a.q(1 TO 2), a.uq(1 TO 2)
PRINT a.l(1); a.ul(2); a.q(1); a.uq(2); a.sg(1)
REDIM a.sg(1 TO 2)
REDIM a.db(1 TO 2)
REDIM a.fl(1 TO 2)
PRINT a.sg(1); a.db(2); a.fl(1); "["; a.vs(1); "]"
REDIM a.fs(1 TO 2)
PRINT LEN(a.fs(2)); ASC(a.fs(2), 1); ASC(a.fs(2), 4)
REDIM a.vs(1 TO 2)
PRINT "["; a.vs(1); "]"; a.lf(2).x; a.lf(2).s
REDIM a.lf(1 TO 2)
PRINT a.lf(2).x; "["; a.lf(2).s; "]"
REDIM a.m(-1 TO 1, 2 TO HI), a.z(HI)
PRINT a.m(-1, 2); a.m(1, 3); a.z(3); a.head; a.tail
a.lf(1).s = "again": a.vs(2) = "more"
PRINT a.lf(1).s; a.vs(2)
h(2).a(1).l(2) = 5: h(2).a(0).l(2) = 6: h(1).a(1).l(2) = 7
REDIM h(2).a(1).l(1 TO 2), dyn(2)
PRINT h(2).a(1).l(2); h(2).a(0).l(2); h(1).a(1).l(2); UBOUND(dyn)
h(1).a(0).vs(1) = "x": h(1).a(0).head = 1
REDIM h(1).a(0 TO 1)
PRINT "["; h(1).a(0).vs(1); "]"; h(1).a(0).head; h(1).a(1).l(2)
ClearL h(2).a(0)
PRINT h(2).a(0).l(2)
SYSTEM

SUB ClearL (v AS All)
    v.l(1) = 1
    REDIM v.l(1 TO 2)
    PRINT "sub"; v.l(1); v.l(2)
END SUB
