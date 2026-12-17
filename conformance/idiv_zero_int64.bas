' _INTEGER64 \ a zero _INTEGER64 ends the program with the critical Division by zero; the ON ERROR handler does not run
' fatal: Runtime error: Division by zero
$CONSOLE:ONLY
DIM a AS _INTEGER64, b AS _INTEGER64, c AS _INTEGER64
a = 7
ON ERROR GOTO h
PRINT "before"
c = a \ b
PRINT "not reached"; c
SYSTEM

h:
PRINT "handler"; ERR
RESUME NEXT
