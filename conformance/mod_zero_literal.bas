' LONG MOD a literal 0 ends the program with the critical Division by zero; the ON ERROR handler does not run
' fatal: Runtime error: Division by zero
$CONSOLE:ONLY
DIM a AS LONG, c AS LONG
a = 7
ON ERROR GOTO h
PRINT "before"
c = a MOD 0
PRINT "not reached"; c
SYSTEM

h:
PRINT "handler"; ERR
RESUME NEXT
