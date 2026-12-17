' 7 MOD 0 of two literals ends the program with the critical Division by zero; the ON ERROR handler does not run
' fatal: Runtime error: Division by zero
$CONSOLE:ONLY
ON ERROR GOTO h
PRINT "before"
PRINT 7 MOD 0
PRINT "not reached"
SYSTEM

h:
PRINT "handler"; ERR
RESUME NEXT
