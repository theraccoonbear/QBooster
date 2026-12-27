' SYSTEM with an exit code in the ELSE branch of a block IF
$CONSOLE:ONLY
DIM a AS INTEGER
a = 0
IF a = 1 THEN
    PRINT "one"
ELSE
    PRINT "else"
    SYSTEM 9
END IF
PRINT "not reached"
SYSTEM
