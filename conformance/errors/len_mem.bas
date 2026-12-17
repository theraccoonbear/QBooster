' expect: conformance/errors/len_mem.bas:4: error: LEN of a _MEM value is not supported
$CONSOLE:ONLY
DIM m AS _MEM
PRINT LEN(m)
SYSTEM
