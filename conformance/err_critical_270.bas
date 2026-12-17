' ERROR 270 is a critical error: it ends the program before the ON ERROR handler runs
' fatal: Runtime error: _GL command called outside of SUB _GL's scope
$CONSOLE:ONLY
ON ERROR GOTO h
PRINT "before 270"
ERROR 270
PRINT "not reached"
SYSTEM

h:
PRINT "handler"; ERR
RESUME NEXT
