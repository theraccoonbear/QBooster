' expect: conformance/errors/swap_type_element_other.bas:14: error: Expected SWAP with similar user defined type
$CONSOLE:ONLY
TYPE I
    x AS LONG
END TYPE
TYPE J
    x AS LONG
END TYPE
TYPE O
    a AS I
    b AS J
END TYPE
DIM o AS O
SWAP o.a, o.b
SYSTEM
