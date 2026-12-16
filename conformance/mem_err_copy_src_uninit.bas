' _MEMCOPY from a _MEM never assigned: error 310, fatal
' fatal: Source memory not initialized
$CONSOLE:ONLY
DIM m AS _MEM, n AS _MEM, u AS _MEM, l AS LONG
DIM a(1 TO 4) AS LONG, b(1 TO 4) AS LONG
l = 1
m = _MEM(a())
n = _MEM(b())
PRINT "before"

_MEMCOPY u, u.OFFSET, 4 TO n, n.OFFSET
PRINT "not reached"
SYSTEM
