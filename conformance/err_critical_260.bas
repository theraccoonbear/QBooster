' ERROR 260 is a critical error: it ends the program before the ON ERROR handler runs
' fatal: Runtime error: Sub/Function does not exist in dynamic library
$CONSOLE:ONLY
ON ERROR GOTO h
PRINT "before 260"
ERROR 260
PRINT "not reached"
SYSTEM

h:
PRINT "handler"; ERR
RESUME NEXT
