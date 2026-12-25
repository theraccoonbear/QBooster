' SYSTEM with an expression as the exit code
$CONSOLE:ONLY
PRINT "before"
SYSTEM 2 * 3 + 1
PRINT "not reached"
SYSTEM
