' expect: conformance/errors/meta_else_if_after_else.bas:7: error: $ELSE IF cannot follow $ELSE
$CONSOLE:ONLY
$IF WIN THEN
PRINT "a"
$ELSE
PRINT "b"
$ELSE IF LINUX THEN
PRINT "c"
$END IF
SYSTEM
