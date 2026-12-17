' expect: conformance/errors/meta_if_inactive.bas:4: error: Invalid Resolution of $IF; check statements
$CONSOLE:ONLY
$IF WIN THEN
$IF A B THEN
PRINT "yes"
$END IF
$END IF
SYSTEM
