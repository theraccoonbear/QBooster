' expect: conformance/errors/mem_type_end.bas:8: error: _MEM of TYPE T is not supported: it is 5 bytes in qb64pe's packed layout, not a multiple of 4, so the C layout differs
$CONSOLE:ONLY
TYPE T
    a AS LONG
    b AS _BYTE
END TYPE
DIM ta(3) AS T, m AS _MEM
m = _MEM(ta(1))
SYSTEM
