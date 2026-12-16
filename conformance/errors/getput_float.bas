' expect: conformance/errors/getput_float.bas:5: error: PUT of _FLOAT is not supported (qb64pe's _FLOAT is 32 bytes wide)
$CONSOLE:ONLY
DIM f AS _FLOAT
OPEN "x" FOR BINARY AS #1
PUT #1, , f
