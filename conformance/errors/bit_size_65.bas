' expect: conformance/errors/bit_size_65.bas:3: error: Cannot create a _BIT variable of size > 64 bits
$CONSOLE:ONLY
DIM b AS _BIT * 65
SYSTEM
