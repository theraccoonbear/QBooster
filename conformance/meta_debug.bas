' A program with $DEBUG, outside the IDE: it runs as without it, errors and ON ERROR included
$CONSOLE:ONLY
$DEBUG
DIM i AS INTEGER
ON ERROR GOTO handler
FOR i = 1 TO 3
    PRINT i;
NEXT
PRINT
show "sub"
ERROR 5
PRINT "after the error"
PRINT twice(21)
SYSTEM
handler:
PRINT "handler"; ERR
RESUME NEXT

SUB show (t$)
    PRINT "in "; t$
END SUB

FUNCTION twice (n)
    twice = n * 2
END FUNCTION
