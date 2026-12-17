' A failing _ASSERT without a message under $ASSERTS: critical error 314
' fatal: _ASSERT failed
$CONSOLE:ONLY
$ASSERTS
PRINT "before"
_ASSERT 0
PRINT "not reached"
SYSTEM
