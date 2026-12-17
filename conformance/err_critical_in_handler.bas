' A critical error raised inside an ON ERROR handler ends the program at once
' fatal: Runtime error: Out of memory
$CONSOLE:ONLY
ON ERROR GOTO h
PRINT "before"
ERROR 5
PRINT "not reached"
SYSTEM

h:
PRINT "handler"; ERR
ERROR 257
PRINT "not reached in handler"
RESUME NEXT
