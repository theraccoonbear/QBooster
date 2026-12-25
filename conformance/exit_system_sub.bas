' SYSTEM with an exit code inside a SUB
$CONSOLE:ONLY
DECLARE SUB leave (n AS LONG)
PRINT "before"
leave 5
PRINT "not reached"
SYSTEM

SUB leave (n AS LONG)
    PRINT "in sub"
    SYSTEM n + 1
END SUB
