' expect: conformance/errors/swap_number_type.bas:7: error: Type mismatch
$CONSOLE:ONLY
TYPE A
    x AS LONG
END TYPE
DIM p AS A, n AS LONG
SWAP n, p
SYSTEM
