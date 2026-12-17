' A critical error raised in a SUB ends the program; the module's ON ERROR handler does not run
' fatal: Runtime error: Division by zero
$CONSOLE:ONLY
ON ERROR GOTO h
PRINT "before"
fail
PRINT "not reached"
SYSTEM

h:
PRINT "handler"; ERR
RESUME NEXT

SUB fail
    PRINT "in sub"
    ERROR 11
    PRINT "not reached in sub"
END SUB
