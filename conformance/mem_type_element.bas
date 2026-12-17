' Probes _MEM of an element of a TYPE value whose packed layout needs no padding: the block of the variable or array holding it, from the element on (SIZE, TYPE, ELEMENTSIZE, OFFSET), for numbers, STRING * n, nested TYPEs, member array elements, array elements and SUB parameters
$CONSOLE:ONLY
TYPE Pt
    x AS LONG
    y AS LONG
END TYPE
TYPE Rec
    d AS DOUBLE
    p AS Pt
    l AS LONG
    i AS INTEGER
    s AS STRING * 2
    g(1 TO 3) AS SINGLE
    q(1 TO 2) AS Pt
    t AS LONG
END TYPE
DIM r AS Rec, ra(1 TO 3) AS Rec
DIM m AS _MEM
m = _MEM(r.d): PRINT "r.d"; m.SIZE; m.TYPE; m.ELEMENTSIZE; m.OFFSET - _OFFSET(r)
m = _MEM(r.p): PRINT "r.p"; m.SIZE; m.TYPE; m.ELEMENTSIZE; m.OFFSET - _OFFSET(r)
m = _MEM(r.p.y): PRINT "r.p.y"; m.SIZE; m.TYPE; m.ELEMENTSIZE; m.OFFSET - _OFFSET(r)
m = _MEM(r.l): PRINT "r.l"; m.SIZE; m.TYPE; m.ELEMENTSIZE; m.OFFSET - _OFFSET(r)
m = _MEM(r.s): PRINT "r.s"; m.SIZE; m.TYPE; m.ELEMENTSIZE; m.OFFSET - _OFFSET(r)
m = _MEM(r.g(2)): PRINT "r.g(2)"; m.SIZE; m.TYPE; m.ELEMENTSIZE; m.OFFSET - _OFFSET(r)
m = _MEM(r.q(2)): PRINT "r.q(2)"; m.SIZE; m.TYPE; m.ELEMENTSIZE; m.OFFSET - _OFFSET(r)
m = _MEM(r.q(2).y): PRINT "r.q(2).y"; m.SIZE; m.TYPE; m.ELEMENTSIZE; m.OFFSET - _OFFSET(r)
m = _MEM(ra(2).p): PRINT "ra(2).p"; m.SIZE; m.TYPE; m.ELEMENTSIZE; m.OFFSET - _OFFSET(ra(1))
m = _MEM(ra(3).i): PRINT "ra(3).i"; m.SIZE; m.TYPE; m.ELEMENTSIZE; m.OFFSET - _OFFSET(ra(1))
m = _MEM(ra(1).q(1)): PRINT "ra(1).q(1)"; m.SIZE; m.TYPE; m.ELEMENTSIZE; m.OFFSET - _OFFSET(ra(1))
r.p.y = 77: ra(2).p.x = -5
m = _MEM(r.p): PRINT _MEMGET(m, m.OFFSET + 4, LONG)
m = _MEM(ra(2).p): _MEMPUT m, m.OFFSET + 4, 99 AS LONG: PRINT _MEMGET(m, m.OFFSET, LONG); ra(2).p.y
Sb r
SYSTEM

SUB Sb (v AS Rec)
    DIM k AS _MEM
    k = _MEM(v.l): PRINT "v.l"; k.SIZE; k.TYPE; k.ELEMENTSIZE; k.OFFSET - _OFFSET(v)
    k = _MEM(v.p): PRINT _MEMGET(k, k.OFFSET + 4, LONG)
END SUB
