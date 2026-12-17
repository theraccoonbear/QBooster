' expect: conformance/errors/meta_else_if_no_then.bas:5: error: $ELSE IF without THEN
$CONSOLE:ONLY
$IF WIN THEN
PRINT "a"
$ELSE IF LINUX
PRINT "b"
$END IF
SYSTEM
