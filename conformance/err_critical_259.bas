' ERROR 259 is a critical error: it ends the program before the ON ERROR handler runs
' fatal: Runtime error: Cannot find dynamic library file
$CONSOLE:ONLY
ON ERROR GOTO h
PRINT "before 259"
ERROR 259
PRINT "not reached"
SYSTEM

h:
PRINT "handler"; ERR
RESUME NEXT
