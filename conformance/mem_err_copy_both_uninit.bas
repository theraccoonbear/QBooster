' _MEMCOPY between two unassigned _MEMs: error 312, fatal
' fatal: Source and destination memory not initialized
$CONSOLE:ONLY
DIM m AS _MEM, n AS _MEM, u AS _MEM, l AS LONG
DIM a(1 TO 4) AS LONG, b(1 TO 4) AS LONG
l = 1
m = _MEM(a())
n = _MEM(b())
PRINT "before"

_MEMCOPY u, u.OFFSET, 4 TO u, u.OFFSET
PRINT "not reached"
SYSTEM
