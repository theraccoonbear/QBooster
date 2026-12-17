' _UNSIGNED INTEGER MOD a zero _UNSIGNED INTEGER ends the program with the critical Division by zero; the ON ERROR handler does not run
' fatal: Runtime error: Division by zero
$CONSOLE:ONLY
DIM a AS _UNSIGNED INTEGER, b AS _UNSIGNED INTEGER, c AS _UNSIGNED INTEGER
a = 7
ON ERROR GOTO h
PRINT "before"
c = a MOD b
PRINT "not reached"; c
SYSTEM

h:
PRINT "handler"; ERR
RESUME NEXT
