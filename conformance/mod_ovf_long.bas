' LONG -2147483648 MOD a LONG variable holding -1 ends the program with the critical Division by zero; the ON ERROR handler does not run
' fatal: Runtime error: Division by zero
$CONSOLE:ONLY
DIM a AS LONG, b AS LONG, c AS _INTEGER64
a = -2147483647 - 1
b = -1
ON ERROR GOTO h
PRINT "before"
c = a MOD b
PRINT "not reached"; c
SYSTEM

h:
PRINT "handler"; ERR
RESUME NEXT
