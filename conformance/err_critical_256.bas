' ERROR 256 is a critical error: it ends the program before the ON ERROR handler runs
' fatal: Runtime error: Out of stack space
$CONSOLE:ONLY
ON ERROR GOTO h
PRINT "before 256"
ERROR 256
PRINT "not reached"
SYSTEM

h:
PRINT "handler"; ERR
RESUME NEXT
