' expect: conformance/errors/mem_put_float.bas:5: error: _MEMPUT with _FLOAT is not supported (qb64pe's _FLOAT is 32 bytes wide)
$CONSOLE:ONLY
DIM m AS _MEM
m = _MEMNEW(64)
_MEMPUT m, m.OFFSET, 1 AS _FLOAT
