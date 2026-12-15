' _MEMFREE through a copy after the original was freed: error 307, fatal
' fatal: Memory already freed
$CONSOLE:ONLY
DIM m AS _MEM, n AS _MEM, u AS _MEM, l AS LONG
DIM a(1 TO 4) AS LONG, b(1 TO 4) AS LONG
l = 1
m = _MEM(a())
n = _MEM(b())
PRINT "before"
m = _MEMNEW(8): n = m: _MEMFREE m
_MEMFREE n
PRINT "not reached"
SYSTEM
