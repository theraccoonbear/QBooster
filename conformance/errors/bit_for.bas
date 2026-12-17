' expect: conformance/errors/bit_for.bas:4: error: Unsupported variable used in FOR statement
$CONSOLE:ONLY
DIM b AS _BIT * 4
FOR b = 1 TO 3: NEXT
SYSTEM
