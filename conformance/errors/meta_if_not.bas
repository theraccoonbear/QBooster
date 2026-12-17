' expect: conformance/errors/meta_if_not.bas:3: error: Invalid Resolution of $IF; check statements
$CONSOLE:ONLY
$IF NOT LINUX THEN
PRINT "yes"
$END IF
SYSTEM
