' expect: conformance/errors/mem_string.bas:4: error: _MEM cannot reference variable-length strings
$CONSOLE:ONLY
DIM s AS STRING, m AS _MEM
m = _MEM(s)
