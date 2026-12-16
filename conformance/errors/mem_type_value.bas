' expect: conformance/errors/mem_type_value.bas:7: error: _MEM of a TYPE value is not supported (the layout of TYPEs differs from qb64pe's)
$CONSOLE:ONLY
TYPE T
 a AS LONG
END TYPE
DIM t AS T, m AS _MEM
m = _MEM(t)
