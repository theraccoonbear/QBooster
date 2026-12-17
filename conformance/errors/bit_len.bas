' expect: conformance/errors/bit_len.bas:4: error: Variable/element cannot be _BIT aligned
$CONSOLE:ONLY
DIM b AS _BIT
PRINT LEN(b)
SYSTEM
