' _MEMFREE of a freed block: error 307, fatal
' fatal: Memory already freed
$CONSOLE:ONLY
DIM m AS _MEM, n AS _MEM, u AS _MEM, l AS LONG
DIM a(1 TO 4) AS LONG, b(1 TO 4) AS LONG
l = 1
m = _MEM(a())
n = _MEM(b())
PRINT "before"
m = _MEMNEW(8): _MEMFREE m
_MEMFREE m
PRINT "not reached"
SYSTEM
