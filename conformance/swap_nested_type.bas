' SWAP of TYPE elements that are themselves TYPE values
$CONSOLE:ONLY
TYPE Inner
    x AS INTEGER
    y AS INTEGER
END TYPE
TYPE Outer
    a AS Inner
    b AS Inner
END TYPE
DIM o AS Outer, i AS Inner
o.a.x = 1: o.a.y = 2: o.b.x = 3: o.b.y = 4
SWAP o.a, o.b
PRINT o.a.x; o.a.y; o.b.x; o.b.y
i.x = 9: i.y = 8
SWAP i, o.a
PRINT i.x; i.y; o.a.x; o.a.y
SYSTEM
