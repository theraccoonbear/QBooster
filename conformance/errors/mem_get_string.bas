' expect: conformance/errors/mem_get_string.bas:5: error: _MEMGET needs a numeric type
$CONSOLE:ONLY
DIM m AS _MEM, l AS LONG
m = _MEMNEW(8)
l = _MEMGET(m, m.OFFSET, STRING)
