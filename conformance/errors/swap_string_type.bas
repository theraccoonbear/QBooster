' expect: conformance/errors/swap_string_type.bas:7: error: Type mismatch
$CONSOLE:ONLY
TYPE A
    x AS LONG
END TYPE
DIM p AS A, s AS STRING
SWAP s, p
SYSTEM
