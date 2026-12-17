' expect: conformance/errors/meta_if_and_spaces.bas:3: error: Invalid Resolution of $IF; check statements
$CONSOLE:ONLY
$IF LINUX AND  WIN THEN
PRINT "yes"
$END IF
SYSTEM
