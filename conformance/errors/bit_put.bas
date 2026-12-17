' expect: conformance/errors/bit_put.bas:5: error: Variable/element cannot be _BIT aligned
$CONSOLE:ONLY
DIM b AS _BIT
OPEN "x" FOR BINARY AS #1
PUT #1, , b
SYSTEM
