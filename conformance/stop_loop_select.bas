' STOP in a loop and in a SELECT CASE
$CONSOLE:ONLY
DIM i AS INTEGER
FOR i = 1 TO 5
    SELECT CASE i
        CASE 3
            PRINT "stop at"; i
            STOP
        CASE ELSE
            PRINT i
    END SELECT
NEXT
PRINT "not reached"
SYSTEM
