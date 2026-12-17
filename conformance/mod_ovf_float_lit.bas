' _INTEGER64 -9223372036854775808 MOD -1! ends the program with the critical Division by zero: a float divisor is rounded at run time, not folded
' fatal: Runtime error: Division by zero
$CONSOLE:ONLY
DIM a AS _INTEGER64, c AS _INTEGER64
a = -9223372036854775807 - 1
ON ERROR GOTO h
PRINT "before"
c = a MOD -1!
PRINT "not reached"; c
SYSTEM

h:
PRINT "handler"; ERR
RESUME NEXT
