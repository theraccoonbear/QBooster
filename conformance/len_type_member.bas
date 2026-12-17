' Probes LEN of a TYPE element of each numeric type, of an element of an array element, and of an element of a TYPE array element
$CONSOLE:ONLY
TYPE All
    b AS _BYTE
    ub AS _UNSIGNED _BYTE
    i AS INTEGER
    ui AS _UNSIGNED INTEGER
    l AS LONG
    ul AS _UNSIGNED LONG
    q AS _INTEGER64
    uq AS _UNSIGNED _INTEGER64
    s AS SINGLE
    d AS DOUBLE
    f AS _FLOAT
    o AS _OFFSET
    uo AS _UNSIGNED _OFFSET
    arr(1 TO 4) AS LONG
    darr(2) AS DOUBLE
END TYPE
DIM v AS All, w(3) AS All
PRINT LEN(v.b); LEN(v.ub); LEN(v.i); LEN(v.ui); LEN(v.l); LEN(v.ul); LEN(v.q)
PRINT LEN(v.uq); LEN(v.s); LEN(v.d); LEN(v.f); LEN(v.o); LEN(v.uo)
PRINT LEN(v.arr(1)); LEN(v.arr(4)); LEN(v.darr(0))
PRINT LEN(w(2).b); LEN(w(3).f); LEN(w(1).arr(2)); LEN(w(0).darr(1))
PRINT LEN(v)
SYSTEM
