' expect: conformance/errors/swap_type_vs_element.bas:13: error: Expected SWAP with similar user defined type
$CONSOLE:ONLY
TYPE I
    x AS LONG
END TYPE
TYPE J
    x AS LONG
END TYPE
TYPE O
    a AS I
END TYPE
DIM o AS O, j AS J
SWAP j, o.a
SYSTEM
