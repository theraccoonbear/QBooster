' Probes how often _MEM and _OFFSET of an element of a TYPE value call FUNCTIONs in the subscripts of the array holding it and of its own array elements (qb64pe writes the element's offset twice in _MEM), and the block each gives; also _MEM of an array element with a FUNCTION subscript assigned to a _MEM
$CONSOLE:ONLY
TYPE Pt
    x AS LONG
    y AS LONG
END TYPE
TYPE Rec
    d AS DOUBLE
    p AS Pt
    q(1 TO 3) AS Pt
END TYPE
DIM SHARED calls AS LONG
DIM ra(1 TO 4) AS Rec, r AS Rec
DIM m AS _MEM
m = _MEM(ra(Pick(2)).p): PRINT calls; m.SIZE; m.ELEMENTSIZE; m.OFFSET - _OFFSET(ra(1))
calls = 0
m = _MEM(ra(Pick(3)).q(Pick(2)).y): PRINT calls; m.SIZE; m.ELEMENTSIZE; m.OFFSET - _OFFSET(ra(1))
calls = 0
m = _MEM(r.q(Pick(3))): PRINT calls; m.SIZE; m.ELEMENTSIZE; m.OFFSET - _OFFSET(r)
calls = 0
m = _MEM(ra(Pick(1)).d): PRINT calls; m.SIZE; m.ELEMENTSIZE
calls = 0
PRINT _OFFSET(ra(Pick(4)).q(Pick(1))) - _OFFSET(ra(1)); calls
calls = 0
DIM n(1 TO 5) AS LONG
m = _MEM(ra(Pick(3))): PRINT calls; m.SIZE; m.ELEMENTSIZE
m = _MEM(n(Pick(4))): PRINT calls; m.SIZE; m.ELEMENTSIZE
SYSTEM

FUNCTION Pick& (n AS LONG)
    calls = calls + 1
    Pick& = n
END FUNCTION
