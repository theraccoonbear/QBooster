' LONG MOD a SINGLE that rounds to 0 ends the program with the critical Division by zero; the ON ERROR handler does not run
' fatal: Runtime error: Division by zero
$CONSOLE:ONLY
DIM a AS LONG, b AS SINGLE, c AS LONG
a = 7
b = 0.4
ON ERROR GOTO h
PRINT "before"
c = a MOD b
PRINT "not reached"; c
SYSTEM

h:
PRINT "handler"; ERR
RESUME NEXT
