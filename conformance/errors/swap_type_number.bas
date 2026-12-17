' expect: conformance/errors/swap_type_number.bas:7: error: Expected SWAP with similar user defined type
$CONSOLE:ONLY
TYPE A
    x AS LONG
END TYPE
DIM p AS A, n AS LONG
SWAP p, n
SYSTEM
