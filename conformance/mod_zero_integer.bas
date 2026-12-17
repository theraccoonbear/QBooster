' INTEGER MOD a zero INTEGER ends the program with the critical Division by zero; the ON ERROR handler does not run
' fatal: Runtime error: Division by zero
$CONSOLE:ONLY
DIM a AS INTEGER, b AS INTEGER, c AS INTEGER
a = 7
ON ERROR GOTO h
PRINT "before"
c = a MOD b
PRINT "not reached"; c
SYSTEM

h:
PRINT "handler"; ERR
RESUME NEXT
