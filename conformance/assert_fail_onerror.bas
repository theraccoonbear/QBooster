' ON ERROR does not trap a failing _ASSERT: it is a critical error
' fatal: _ASSERT failed
$CONSOLE:ONLY
$ASSERTS
ON ERROR GOTO handler
PRINT "before"
_ASSERT 0
PRINT "not reached"
SYSTEM
handler:
PRINT "handler"; ERR
RESUME NEXT
