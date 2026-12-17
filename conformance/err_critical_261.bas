' ERROR 261 is a critical error: it ends the program before the ON ERROR handler runs
' fatal: Runtime error: Sub/Function does not exist in dynamic library
$CONSOLE:ONLY
ON ERROR GOTO h
PRINT "before 261"
ERROR 261
PRINT "not reached"
SYSTEM

h:
PRINT "handler"; ERR
RESUME NEXT
