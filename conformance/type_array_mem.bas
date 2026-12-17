' Probes _MEM of a whole array element of a TYPE, every numeric type: SIZE, ELEMENTSIZE, TYPE, OFFSET at the first value, reads through _MEMGET, _MEMCOPY between two, in a SUB, nested and with non-zero bounds
$CONSOLE:ONLY
TYPE Nums
    head AS LONG
    b(1 TO 3) AS _BYTE
    ub(1 TO 3) AS _UNSIGNED _BYTE
    i(1 TO 3) AS INTEGER
    ui(1 TO 3) AS _UNSIGNED INTEGER
    l(1 TO 3) AS LONG
    ul(1 TO 3) AS _UNSIGNED LONG
    q(1 TO 3) AS _INTEGER64
    uq(1 TO 3) AS _UNSIGNED _INTEGER64
    o(1 TO 3) AS _OFFSET
    uo(1 TO 3) AS _UNSIGNED _OFFSET
    s(1 TO 3) AS SINGLE
    d(1 TO 3) AS DOUBLE
    g(-3 TO -1, 2 TO 3) AS INTEGER
    tail AS LONG
END TYPE
TYPE Outer
    n(0 TO 1) AS Nums
END TYPE
DIM a AS Nums, c AS Nums
DIM w(2) AS Outer
DIM m AS _MEM, m2 AS _MEM
m = _MEM(a.b): PRINT "b"; m.SIZE; m.ELEMENTSIZE; m.TYPE: _MEMFREE m
m = _MEM(a.ub): PRINT "ub"; m.SIZE; m.ELEMENTSIZE; m.TYPE: _MEMFREE m
m = _MEM(a.i): PRINT "i"; m.SIZE; m.ELEMENTSIZE; m.TYPE: _MEMFREE m
m = _MEM(a.ui): PRINT "ui"; m.SIZE; m.ELEMENTSIZE; m.TYPE: _MEMFREE m
m = _MEM(a.l): PRINT "l"; m.SIZE; m.ELEMENTSIZE; m.TYPE: _MEMFREE m
m = _MEM(a.ul): PRINT "ul"; m.SIZE; m.ELEMENTSIZE; m.TYPE: _MEMFREE m
m = _MEM(a.q): PRINT "q"; m.SIZE; m.ELEMENTSIZE; m.TYPE: _MEMFREE m
m = _MEM(a.uq): PRINT "uq"; m.SIZE; m.ELEMENTSIZE; m.TYPE: _MEMFREE m
m = _MEM(a.o): PRINT "o"; m.SIZE; m.ELEMENTSIZE; m.TYPE: _MEMFREE m
m = _MEM(a.uo): PRINT "uo"; m.SIZE; m.ELEMENTSIZE; m.TYPE: _MEMFREE m
m = _MEM(a.s): PRINT "s"; m.SIZE; m.ELEMENTSIZE; m.TYPE: _MEMFREE m
m = _MEM(a.d): PRINT "d"; m.SIZE; m.ELEMENTSIZE; m.TYPE: _MEMFREE m
m = _MEM(a.g): PRINT "g"; m.SIZE; m.ELEMENTSIZE; m.TYPE
PRINT m.OFFSET = _OFFSET(a.g(-3, 2)); _MEMEXISTS(m)
a.g(-3, 2) = 11: a.g(-2, 2) = 22: a.g(-1, 3) = 66
PRINT _MEMGET(m, m.OFFSET, INTEGER); _MEMGET(m, m.OFFSET + 2, INTEGER); _MEMGET(m, m.OFFSET + 10, INTEGER)
_MEMFREE m
a.d(1) = 1.5: a.d(3) = -2.25
m = _MEM(a.d): m2 = _MEM(c.d)
_MEMCOPY m, m.OFFSET, m.SIZE TO m2, m2.OFFSET
PRINT c.d(1); c.d(2); c.d(3); c.head; c.tail
_MEMFREE m: _MEMFREE m2
w(1).n(1).l(2) = 1234
m = _MEM(w(1).n(1).l)
PRINT m.SIZE; _MEMGET(m, m.OFFSET + 4, LONG)
_MEMFREE m
InSub w(2).n(0)
SYSTEM

SUB InSub (v AS Nums)
    DIM k AS _MEM
    v.q(3) = -77
    k = _MEM(v.q)
    PRINT "sub"; k.SIZE; k.ELEMENTSIZE; _MEMGET(k, k.OFFSET + 16, _INTEGER64)
    _MEMFREE k
END SUB
