' expect: conformance/errors/define_bit_array_64.bas:4: error: Cannot create a _BIT array of size > 63 bits
$CONSOLE:ONLY
_DEFINE B AS _BIT * 64
DIM bb(2)
SYSTEM
