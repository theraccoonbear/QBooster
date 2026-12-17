' expect: conformance/errors/bit_array_64.bas:3: error: Cannot create a _BIT array of size > 63 bits
$CONSOLE:ONLY
DIM a(3) AS _BIT * 64
SYSTEM
