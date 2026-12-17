' expect: conformance/errors/swap_type_element_type.bas:10: error: Expected SWAP with similar user defined type
$CONSOLE:ONLY
TYPE I
    x AS LONG
END TYPE
TYPE O
    a AS I
END TYPE
DIM o AS O, n AS LONG
SWAP o.a, n
SYSTEM
