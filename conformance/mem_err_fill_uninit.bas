' _MEMFILL of a _MEM never assigned: error 309, fatal
' fatal: Memory not initialized
$CONSOLE:ONLY
DIM m AS _MEM, n AS _MEM, u AS _MEM, l AS LONG
DIM a(1 TO 4) AS LONG, b(1 TO 4) AS LONG
l = 1
m = _MEM(a())
n = _MEM(b())
PRINT "before"

_MEMFILL u, u.OFFSET, 1, 0 AS _BYTE
PRINT "not reached"
SYSTEM
