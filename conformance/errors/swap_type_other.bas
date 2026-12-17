' expect: conformance/errors/swap_type_other.bas:10: error: Expected SWAP with similar user defined type
$CONSOLE:ONLY
TYPE A
    x AS LONG
END TYPE
TYPE B
    x AS LONG
END TYPE
DIM p AS A, q AS B
SWAP p, q
SYSTEM
