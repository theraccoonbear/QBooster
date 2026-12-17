' ERROR 271 is a critical error: it ends the program before the ON ERROR handler runs
' fatal: Runtime error: END/SYSTEM called within SUB _GL's scope
$CONSOLE:ONLY
ON ERROR GOTO h
PRINT "before 271"
ERROR 271
PRINT "not reached"
SYSTEM

h:
PRINT "handler"; ERR
RESUME NEXT
