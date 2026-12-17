' ERROR 11 is a critical error: it ends the program before the ON ERROR handler runs
' fatal: Runtime error: Division by zero
$CONSOLE:ONLY
ON ERROR GOTO h
PRINT "before 11"
ERROR 11
PRINT "not reached"
SYSTEM

h:
PRINT "handler"; ERR
RESUME NEXT
