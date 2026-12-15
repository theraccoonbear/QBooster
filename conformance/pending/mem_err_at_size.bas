' _MEM(offset, size) with a negative size: error 301, fatal
' fatal: Invalid size
$CONSOLE:ONLY
DIM m AS _MEM, n AS _MEM, u AS _MEM, l AS LONG
DIM a(1 TO 4) AS LONG, b(1 TO 4) AS LONG
l = 1
m = _MEM(a())
n = _MEM(b())
PRINT "before"

m = _MEM(_OFFSET(l), -1)
PRINT "not reached"
SYSTEM
