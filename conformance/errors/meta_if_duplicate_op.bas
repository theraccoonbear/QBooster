' expect: conformance/errors/meta_if_duplicate_op.bas:3: error: Duplicate operator (>)
$CONSOLE:ONLY
$IF VERSION >> 4.0 THEN
PRINT "yes"
$END IF
SYSTEM
