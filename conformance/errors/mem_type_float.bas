' expect: conformance/errors/mem_type_float.bas:8: error: _MEM of TYPE T is not supported: element 'F' is a _FLOAT (32 bytes in qb64pe)
$CONSOLE:ONLY
TYPE T
    a AS _INTEGER64
    f AS _FLOAT
END TYPE
DIM ta(3) AS T, m AS _MEM
m = _MEM(ta())
SYSTEM
