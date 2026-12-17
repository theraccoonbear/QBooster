' expect: conformance/errors/meta_else_twice.bas:7: error: $IF block already has $ELSE statement in it
$CONSOLE:ONLY
$IF WIN THEN
PRINT "a"
$ELSE
PRINT "b"
$ELSE
PRINT "c"
$END IF
SYSTEM
