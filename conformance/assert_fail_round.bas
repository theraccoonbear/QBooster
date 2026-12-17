' _ASSERT's condition is rounded to an integer: 0.4 fails
' fatal: _ASSERT failed
$CONSOLE:ONLY
$ASSERTS
DIM d AS DOUBLE
d = 0.4
PRINT "before"
_ASSERT d
PRINT "not reached"
SYSTEM
