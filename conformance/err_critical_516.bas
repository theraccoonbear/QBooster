' ERROR 516 is a critical error: it ends the program before the ON ERROR handler runs
' fatal: Runtime error: Out of memory
$CONSOLE:ONLY
ON ERROR GOTO h
PRINT "before 516"
ERROR 516
PRINT "not reached"
SYSTEM

h:
PRINT "handler"; ERR
RESUME NEXT
