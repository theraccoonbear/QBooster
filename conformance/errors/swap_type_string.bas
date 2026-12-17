' expect: conformance/errors/swap_type_string.bas:7: error: Expected SWAP with similar user defined type
$CONSOLE:ONLY
TYPE A
    x AS LONG
END TYPE
DIM p AS A, s AS STRING
SWAP p, s
SYSTEM
