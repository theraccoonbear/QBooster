' _UNSIGNED _OFFSET MOD a zero _UNSIGNED _OFFSET ends the program with the critical Division by zero; the ON ERROR handler does not run
' fatal: Runtime error: Division by zero
$CONSOLE:ONLY
DIM a AS _UNSIGNED _OFFSET, b AS _UNSIGNED _OFFSET, c AS _UNSIGNED _OFFSET
a = 7
ON ERROR GOTO h
PRINT "before"
c = a MOD b
PRINT "not reached"; c
SYSTEM

h:
PRINT "handler"; ERR
RESUME NEXT
