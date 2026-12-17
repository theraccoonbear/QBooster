' Probes the _OFFSET function of numeric variables, array elements, TYPE elements and whole array elements of TYPEs: relations between addresses only
$CONSOLE:ONLY
TYPE Mixed
    prefix AS LONG
    a(0 TO 2) AS INTEGER
    middle AS DOUBLE
    b(0 TO 1, 0 TO 1) AS LONG
    tail AS _UNSIGNED _BYTE
END TYPE
DIM x(1) AS Mixed, y AS Mixed
DIM v AS LONG, d AS DOUBLE, arr(5) AS INTEGER, q(1 TO 3) AS _INTEGER64
DIM m AS _MEM
PRINT _OFFSET(v) > 0; _OFFSET(v) <> _OFFSET(d)
PRINT _OFFSET(arr(3)) - _OFFSET(arr(1)); _OFFSET(q(3)) - _OFFSET(q(2))
PRINT _OFFSET(y.a) = _OFFSET(y.a(0)); _OFFSET(y.a(2)) - _OFFSET(y.a(0))
PRINT _OFFSET(x(1).b) = _OFFSET(x(1).b(0, 0)); _OFFSET(x(1).b(1, 0)) - _OFFSET(x(1).b); _OFFSET(x(1).b(0, 1)) - _OFFSET(x(1).b)
PRINT _OFFSET(x(0).a) > _OFFSET(x(0).prefix); _OFFSET(x(0).middle) > _OFFSET(x(0).a)
PRINT _OFFSET(x(0).b) > _OFFSET(x(0).middle); _OFFSET(x(0).tail) > _OFFSET(x(0).b)
PRINT _OFFSET(x(1).prefix) > _OFFSET(x(0).tail)
m = _MEM(v): PRINT m.OFFSET = _OFFSET(v): _MEMFREE m
m = _MEM(arr(2)): PRINT m.OFFSET = _OFFSET(arr(2)): _MEMFREE m
m = _MEM(y.b): PRINT m.OFFSET = _OFFSET(y.b): _MEMFREE m
PRINT LEN(STR$(_OFFSET(arr(1)) - _OFFSET(arr(0)))); _OFFSET(arr(0)) - _OFFSET(arr(1)) > 0
Show v
SYSTEM

SUB Show (p AS LONG)
    SHARED v AS LONG
    PRINT _OFFSET(p) = _OFFSET(v)
END SUB
