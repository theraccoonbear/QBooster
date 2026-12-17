' $ASSERTS holds for the whole program: an _ASSERT above the $ASSERTS line fails too
' fatal: _ASSERT failed
$CONSOLE:ONLY
PRINT "before"
_ASSERT 0
PRINT "not reached"
$ASSERTS
SYSTEM
