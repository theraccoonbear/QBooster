' A critical error with no ON ERROR handler reports its own message, not the unhandled-error one
' fatal: Runtime error: Division by zero
$CONSOLE:ONLY
PRINT "before"
ERROR 11
PRINT "not reached"
SYSTEM
