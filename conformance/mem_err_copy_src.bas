' _MEMCOPY past the end of the source: error 302, fatal
' fatal: Source memory region out of range
$CONSOLE:ONLY
DIM m AS _MEM, n AS _MEM, u AS _MEM, l AS LONG
DIM a(1 TO 4) AS LONG, b(1 TO 4) AS LONG
l = 1
m = _MEM(a())
n = _MEM(b())
PRINT "before"

_MEMCOPY m, m.OFFSET + 8, 9 TO n, n.OFFSET
PRINT "not reached"
SYSTEM
