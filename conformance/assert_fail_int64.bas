' _ASSERT's condition is a 32-bit integer: an _INTEGER64 of 4294967296 converts to 0 and fails
' fatal: _ASSERT failed
$CONSOLE:ONLY
$ASSERTS
DIM q AS _INTEGER64
q = 4294967296
PRINT "before"
_ASSERT q
PRINT "not reached"
SYSTEM
