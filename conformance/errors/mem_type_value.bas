' expect: conformance/errors/mem_type_value.bas:8: error: _MEM of TYPE T is not supported: element 'B' starts at byte 2 of qb64pe's packed layout, not a multiple of 4, so the C layout differs
$CONSOLE:ONLY
TYPE T
 a AS INTEGER
 b AS LONG
END TYPE
DIM t AS T, m AS _MEM
m = _MEM(t)
