' Probes LEN of a TYPE holding a nested TYPE: the outer value, the nested element, its elements, and nested arrays of a TYPE
$CONSOLE:ONLY
TYPE Inner
    x AS INTEGER
    y AS DOUBLE
    tag AS STRING * 3
END TYPE
TYPE Middle
    k AS _BYTE
    in AS Inner
    many(1 TO 2) AS Inner
END TYPE
TYPE Outer
    m AS Middle
    z AS LONG
END TYPE
DIM o AS Outer, arr(2) AS Outer
PRINT LEN(o); LEN(o.m); LEN(o.m.in); LEN(o.m.in.x); LEN(o.m.in.y); LEN(o.m.in.tag); LEN(o.z)
PRINT LEN(o.m.many(2)); LEN(o.m.many(1).y); LEN(o.m.k)
PRINT LEN(arr(1)); LEN(arr(2).m); LEN(arr(0).m.in); LEN(arr(1).m.many(2).tag)
SYSTEM
