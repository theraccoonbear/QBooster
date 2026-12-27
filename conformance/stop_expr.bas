' STOP with an expression
$CONSOLE:ONLY
DIM n AS INTEGER
n = 4
PRINT "before"
STOP n * 3 + 1
PRINT "not reached"
SYSTEM
