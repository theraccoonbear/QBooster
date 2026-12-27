' END with a variable as the exit code
$CONSOLE:ONLY
DIM code AS INTEGER
code = 42
PRINT "before"
END code
PRINT "not reached"
SYSTEM
