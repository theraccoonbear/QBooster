' expect: conformance/errors/meta_elseif_no_if.bas:4: error: $ELSE IF without $IF
$CONSOLE:ONLY
PRINT "a"
$ELSEIF LINUX THEN
PRINT "b"
$END IF
SYSTEM
