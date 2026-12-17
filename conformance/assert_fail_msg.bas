' A failing _ASSERT with a message in a console program: the message on the console, then critical error 315
' fatal: _ASSERT failed (check console for description)
$CONSOLE:ONLY
$ASSERTS
DIM n AS INTEGER
n = 3
PRINT "before";
_ASSERT n > 5, "n is" + STR$(n)
PRINT "not reached"
SYSTEM
