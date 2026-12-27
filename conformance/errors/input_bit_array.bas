' expect: conformance/errors/input_bit_array.bas:4: error: INPUT cannot handle _BIT array elements
$CONSOLE:ONLY
DIM b(2) AS _BIT
INPUT b(1)
