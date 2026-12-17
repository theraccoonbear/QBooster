' ERROR 502 is a critical error: it ends the program before the ON ERROR handler runs
' fatal: Runtime error: Out of memory
$CONSOLE:ONLY
ON ERROR GOTO h
PRINT "before 502"
ERROR 502
PRINT "not reached"
SYSTEM

h:
PRINT "handler"; ERR
RESUME NEXT
