' expect: conformance/errors/meta_else_if_no_if.bas:4: error: $ELSE IF without $IF
$CONSOLE:ONLY
PRINT "a"
$ELSE IF LINUX THEN
PRINT "b"
$END IF
SYSTEM
