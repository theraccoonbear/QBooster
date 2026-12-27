' SYSTEM with a variable as the exit code
$CONSOLE:ONLY
DIM code AS INTEGER
code = 42
PRINT "before"
SYSTEM code
PRINT "not reached"
SYSTEM
