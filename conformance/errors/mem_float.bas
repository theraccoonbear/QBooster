' expect: conformance/errors/mem_float.bas:4: error: _MEM of a _FLOAT is not supported (qb64pe's _FLOAT is 32 bytes wide)
$CONSOLE:ONLY
DIM f AS _FLOAT, m AS _MEM
m = _MEM(f)
