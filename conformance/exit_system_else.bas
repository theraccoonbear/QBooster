' SYSTEM with an exit code after ELSE, in a single-line IF and in a block IF
$CONSOLE:ONLY
DIM a AS INTEGER
a = 1
IF a = 0 THEN PRINT "zero" ELSE PRINT "nonzero"
IF a = 1 THEN
    PRINT "one"
ELSE
    SYSTEM 9
END IF
IF a = 0 THEN PRINT "zero" ELSE SYSTEM 6
PRINT "not reached"
SYSTEM
