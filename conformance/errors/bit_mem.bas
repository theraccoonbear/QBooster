' expect: conformance/errors/bit_mem.bas:4: error: Variable/element cannot be _BIT aligned
$CONSOLE:ONLY
DIM b AS _BIT
DIM m AS _MEM: m = _MEM(b)
SYSTEM
