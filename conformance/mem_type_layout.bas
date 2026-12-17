' Probes _MEM of TYPE values, arrays of a TYPE and their elements whose packed layout needs no padding: SIZE, TYPE, ELEMENTSIZE, the values at their packed offsets, _MEMPUT, _MEMCOPY, nested TYPEs, STRING * n, in a SUB
$CONSOLE:ONLY
TYPE Pt
    x AS LONG
    y AS LONG
END TYPE
TYPE Rec
    d AS DOUBLE
    q AS _INTEGER64
    k AS _OFFSET
    p AS Pt
    l AS LONG
    i AS INTEGER
    b AS _BYTE
    u AS _UNSIGNED _BYTE
    s AS STRING * 4
    g(1 TO 2) AS SINGLE
    t AS LONG
END TYPE
TYPE Parent
    a(1 TO 50) AS LONG
END TYPE
DIM r AS Rec, r2 AS Rec, ra(1 TO 3) AS Rec, pr(1) AS Parent
DIM m AS _MEM, m2 AS _MEM
m = _MEM(r): PRINT "rec"; m.SIZE; m.TYPE; m.ELEMENTSIZE: _MEMFREE m
m = _MEM(ra()): PRINT "ra()"; m.SIZE; m.TYPE; m.ELEMENTSIZE: _MEMFREE m
m = _MEM(ra(2)): PRINT "ra(2)"; m.SIZE; m.TYPE; m.ELEMENTSIZE: _MEMFREE m
m = _MEM(pr()): PRINT "pr()"; m.SIZE; m.ELEMENTSIZE
m2 = _MEM(pr(1).a): PRINT "pr(1).a"; m2.SIZE; m2.ELEMENTSIZE; m2.OFFSET - m.OFFSET
_MEMFREE m: _MEMFREE m2
r.d = 2.5: r.q = -9: r.k = 99: r.p.x = 7: r.p.y = 8: r.l = 70000: r.i = -3: r.b = -2: r.u = 250: r.s = "wxyz"
r.g(1) = 1.5: r.g(2) = -0.25: r.t = 5
m = _MEM(r)
PRINT _MEMGET(m, m.OFFSET, DOUBLE); _MEMGET(m, m.OFFSET + 8, _INTEGER64); _MEMGET(m, m.OFFSET + 16, _OFFSET); _MEMGET(m, m.OFFSET + 24, LONG); _MEMGET(m, m.OFFSET + 28, LONG)
PRINT _MEMGET(m, m.OFFSET + 32, LONG); _MEMGET(m, m.OFFSET + 36, INTEGER); _MEMGET(m, m.OFFSET + 38, _BYTE); _MEMGET(m, m.OFFSET + 39, _UNSIGNED _BYTE)
PRINT _MEMGET(m, m.OFFSET + 40, _UNSIGNED _BYTE); _MEMGET(m, m.OFFSET + 43, _UNSIGNED _BYTE); _MEMGET(m, m.OFFSET + 44, SINGLE); _MEMGET(m, m.OFFSET + 48, SINGLE); _MEMGET(m, m.OFFSET + 52, LONG)
_MEMPUT m, m.OFFSET + 28, 123 AS LONG
_MEMPUT m, m.OFFSET + 36, 500 AS INTEGER
PRINT r.p.y; r.i
m2 = _MEM(r2)
_MEMCOPY m, m.OFFSET, m.SIZE TO m2, m2.OFFSET
PRINT r2.d; r2.p.x; r2.p.y; r2.s; r2.g(2); r2.k; r2.t
_MEMFREE m: _MEMFREE m2
ra(3).l = 33
m = _MEM(ra(2))
PRINT _MEMGET(m, m.OFFSET + 56 + 32, LONG)
_MEMFREE m
Look ra(3)
SYSTEM

SUB Look (v AS Rec)
    DIM k AS _MEM
    k = _MEM(v)
    PRINT "sub"; k.SIZE; _MEMGET(k, k.OFFSET + 32, LONG)
    _MEMFREE k
END SUB
