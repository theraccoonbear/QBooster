' STOP as the branch of a single-line IF ... ELSE
$CONSOLE:ONLY
DIM a AS INTEGER
a = 1
IF a = 0 THEN PRINT "zero" ELSE PRINT "nonzero"
IF a = 0 THEN PRINT "zero" ELSE STOP
PRINT "not reached"
SYSTEM
