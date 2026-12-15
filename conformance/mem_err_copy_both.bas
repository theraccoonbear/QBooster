' _MEMCOPY past the end of both blocks: error 304, fatal
' fatal: Source and destination memory regions out of range
$CONSOLE:ONLY
DIM m AS _MEM, n AS _MEM, u AS _MEM, l AS LONG
DIM a(1 TO 4) AS LONG, b(1 TO 4) AS LONG
l = 1
m = _MEM(a())
n = _MEM(b())
PRINT "before"

_MEMCOPY m, m.OFFSET + 8, 9 TO n, n.OFFSET + 8
PRINT "not reached"
SYSTEM
