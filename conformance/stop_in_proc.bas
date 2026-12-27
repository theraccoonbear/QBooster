' STOP inside a SUB and a FUNCTION called in an expression
$CONSOLE:ONLY
DECLARE SUB leave ()
DECLARE FUNCTION f% (x AS INTEGER)
PRINT f%(1)
PRINT f%(2)
PRINT "not reached"
SYSTEM

SUB leave
    PRINT "leaving"
    STOP
END SUB

FUNCTION f% (x AS INTEGER)
    IF x = 2 THEN leave
    f% = x * 10
END FUNCTION
