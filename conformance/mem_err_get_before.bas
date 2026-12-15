' _MEMGET statement before the start of the block: error 300, fatal
' fatal: Memory region out of range
$CONSOLE:ONLY
DIM m AS _MEM, n AS _MEM, u AS _MEM, l AS LONG
DIM a(1 TO 4) AS LONG, b(1 TO 4) AS LONG
l = 1
m = _MEM(a())
n = _MEM(b())
PRINT "before"

_MEMGET m, m.OFFSET - 1, l
PRINT "not reached"
SYSTEM
