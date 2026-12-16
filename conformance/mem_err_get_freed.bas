' _MEMGET of a freed block: error 308, fatal
' fatal: Memory has been freed
$CONSOLE:ONLY
DIM m AS _MEM, n AS _MEM, u AS _MEM, l AS LONG
DIM a(1 TO 4) AS LONG, b(1 TO 4) AS LONG
l = 1
m = _MEM(a())
n = _MEM(b())
PRINT "before"
m = _MEMNEW(8): _MEMFREE m
l = _MEMGET(m, m.OFFSET, LONG)
PRINT "not reached"
SYSTEM
